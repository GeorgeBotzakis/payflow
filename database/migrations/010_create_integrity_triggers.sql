BEGIN;

CREATE OR REPLACE FUNCTION prevent_financial_record_mutation()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
BEGIN
	RAISE EXCEPTION
		'Records in tables % are append-only; % is not permitted',
		tg_table_name,
		tg_op;
END;
$$;

CREATE TRIGGER journal_entries_immutable
	BEFORE UPDATE OR DELETE
	ON journal_entries
	FOR EACH ROW
EXECUTE FUNCTION prevent_financial_record_mutation();

CREATE TRIGGER journal_postings_immutable
	BEFORE UPDATE OR DELETE
	ON journal_postings
	FOR EACH ROW
EXECUTE FUNCTION prevent_financial_record_mutation();

CREATE TRIGGER transaction_status_history_immutable
	BEFORE UPDATE OR DELETE
	ON transaction_status_history
	FOR EACH ROW
EXECUTE FUNCTION prevent_financial_record_mutation();


COMMIT;