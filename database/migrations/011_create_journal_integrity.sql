BEGIN;

CREATE OR REPLACE FUNCTION validate_journal_entry(
	p_journal_entry_id UUID
)
	RETURNS VOID
	LANGUAGE plpgsql
AS
$$
BEGIN
	IF NOT EXISTS(SELECT 1
				  FROM journal_postings
				  WHERE journal_entry_id = p_journal_entry_id) THEN
		RAISE EXCEPTION
			'Journal entry % must contain at least one posting',
			p_journal_entry_id;
	END IF;

	IF EXISTS(SELECT a.currency_id
			  FROM journal_postings jp
					   JOIN accounts a ON a.id = jp.account_id
			  WHERE jp.journal_entry_id = p_journal_entry_id
			  GROUP BY a.currency_id
			  HAVING SUM(jp.amount)
					 FILTER ( WHERE jp.direction = 'DEBIT' ) IS DISTINCT FROM SUM(jp.amount)
																			  FILTER ( WHERE jp.direction = 'CREDIT')) THEN
		RAISE EXCEPTION 'Journal entry % is not balanced for every currency', p_journal_entry_id;
	END IF;
END;
$$;

CREATE OR REPLACE FUNCTION check_journal_entry_integrity()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
DECLARE
	entry_id UUID;
BEGIN
	IF tg_table_name = 'journal_entries' THEN
		entry_id := NEW.id;
	ELSE
		entry_id := NEW.journal_entry_id;
	END IF;

	PERFORM validate_journal_entry(entry_id);
	RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER journal_entries_balance_check
	AFTER INSERT
	ON journal_entries
	DEFERRABLE INITIALLY DEFERRED
	FOR EACH ROW
EXECUTE FUNCTION check_journal_entry_integrity();


CREATE CONSTRAINT TRIGGER journal_postings_balance_check
	AFTER INSERT
	ON journal_postings
	DEFERRABLE INITIALLY DEFERRED
	FOR EACH ROW
EXECUTE FUNCTION check_journal_entry_integrity();

-- A completed transaction must have at least one journal entry.
-- A transaction in any other status must have none.
CREATE OR REPLACE FUNCTION validate_transaction_journal_relationship(
	p_transaction_id UUID)
	RETURNS VOID
	LANGUAGE plpgsql
AS
$$
DECLARE
	current_status TRANSACTION_STATUS;
	entry_count    BIGINT;
BEGIN
	SELECT status INTO current_status FROM transactions WHERE id = p_transaction_id;
	IF NOT FOUND THEN
		RETURN;
	END IF;
	SELECT COUNT(*)
	INTO entry_count
	FROM journal_entries
	WHERE transaction_id = p_transaction_id;

	IF current_status = 'COMPLETED' AND entry_count = 0 THEN
		RAISE EXCEPTION
			'Complete transaction % must have at least one journal entry',
			p_transaction_id;
	END IF;
	IF current_status <> 'COMPLETED' AND entry_count > 0 THEN
		RAISE EXCEPTION
			'Non-completed transaction % cannot have journal entries',
			p_transaction_id;
	END IF;
END;
$$;

CREATE OR REPLACE FUNCTION check_transaction_journal_relationship()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
DECLARE
	transaction_id_to_check UUID;
BEGIN
	IF tg_table_name = 'transactions' THEN
		transaction_id_to_check := NEW.id;
	ELSE -- table is journal?
		transaction_id_to_check := NEW.transaction_id;
	END IF;

	PERFORM validate_transaction_journal_relationship(transaction_id_to_check);

	RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER transactions_journal_relationship_check
	AFTER INSERT OR UPDATE OF status
	ON transactions
	DEFERRABLE INITIALLY DEFERRED
	FOR EACH ROW
EXECUTE FUNCTION check_transaction_journal_relationship();


CREATE CONSTRAINT TRIGGER journal_entries_transaction_relationship_check
	AFTER INSERT
	ON journal_entries
	DEFERRABLE INITIALLY DEFERRED
	FOR EACH ROW
EXECUTE FUNCTION check_transaction_journal_relationship();

COMMIT;