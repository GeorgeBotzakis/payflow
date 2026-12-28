BEGIN;

CREATE OR REPLACE FUNCTION validate_transaction_accounts()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
DECLARE
	source_type          ACCOUNT_TYPE;
	destination_type     ACCOUNT_TYPE;
	source_currency      UUID;
	destination_currency UUID;
	source_account_id          UUID;
	destination_account_id     UUID;
	source_account_user_id UUID;
	destination_account_user_id UUID;
	type                 TRANSACTION_TYPE;
	source_status        TRANSACTION_STATUS;
	destination_status   TRANSACTION_STATUS;

BEGIN
	SELECT type, currency_id, user_id
	INTO source_type, source_currency, source_account_user_id
	FROM accounts
	WHERE id = NEW.source_account_id;

	IF NOT FOUND THEN
		RAISE EXCEPTION
			'Source account with id % does not exist',
			NEW.source_account_id;
	END IF;

	SELECT type, currency_id, status, user_id
	INTO destination_type, destination_currency, destination_status, destination_account_user_id
	FROM accounts
	WHERE id = NEW.destination_account_id;

	IF NOT FOUND THEN
		RAISE EXCEPTION
			'Destination account with id % does not exist',
			NEW.destination_account_id;
	END IF;

	IF destination_status <> 'OPEN' OR source_status <> 'OPEN' THEN
		RAISE EXCEPTION 'Both source and destination accounts should be OPEN';
	END IF;

	IF source_type = 'CUSTOMER' AND NOT EXISTS (
		SELECT 1
		FROM users
		WHERE id = source_account_user_id
		  AND status = 'ACTIVE'
	) THEN
		RAISE EXCEPTION
			'Source account owner is not active';
	END IF;

	IF destination_type = 'CUSTOMER' AND NOT EXISTS (
		SELECT 1
		FROM users
		WHERE id = destination_account_user_id
		  AND status = 'ACTIVE'
	) THEN
		RAISE EXCEPTION
			'Destination account owner is not active';
	END IF;

	CASE NEW.type

		WHEN 'DEPOSIT' THEN IF source_type <> 'SYSTEM'
			OR destination_type <> 'CUSTOMER'
			OR source_currency <> destination_currency
		THEN
			RAISE EXCEPTION
				'Deposit requires a system source and a customer destination in the same currency';
		END IF;
		WHEN 'WITHDRAWAL'
			THEN IF source_type <> 'CUSTOMER' OR destination_type <> 'SYSTEM' OR source_currency <> destination_currency
			THEN
				RAISE EXCEPTION
					'Withdrawal requires a customer source and a system destination in the same currency';
			END IF;
		WHEN 'TRANSFER' THEN IF source_type <> 'CUSTOMER' OR destination_type <> 'CUSTOMER' OR
								source_currency <> destination_currency THEN
			RAISE EXCEPTION
				'Transfer requires a customer source and a customer destination in the same currency';
		END IF;
		WHEN 'EXCHANGE' THEN IF source_type <> 'CUSTOMER'
			OR destination_type <> 'CUSTOMER'
			OR source_currency = destination_currency THEN
			RAISE EXCEPTION
				'Exchange requires two customer accounts in different currencies';
		END IF;
		WHEN 'REVERSAL' THEN SELECT type, status, source_account_id, destination_account_id
							 INTO source_type, source_status, source_account_id, destination_account_id
							 FROM transactions
							 WHERE id = NEW.reverses_transaction_id;

							 IF NOT FOUND THEN
								 RAISE EXCEPTION
									 'Original transaction does not exist';
							 END IF;
							 IF type = 'REVERSAL' OR source_status <> 'COMPLETED' THEN
								 RAISE EXCEPTION
									 'Only completed non-reversal transactions can be reversed';
							 END IF;
							 IF NEW.source_account_id <> destination_account_id
								 OR NEW.destination_account_id <> source_account_id THEN
								 RAISE EXCEPTION
									 'Reversal account must be the reverse of the original transaction accounts';
							 END IF;
		END CASE;

	RETURN NEW;
END;
$$;

CREATE TRIGGER transactions_account_rules_check
	BEFORE INSERT OR UPDATE OF
		type,
		source_account_id,
		destination_account_id,
		reverses_transaction_id
	ON transactions
	FOR EACH ROW
EXECUTE FUNCTION validate_transaction_accounts();

-- Enforce exactly one exchange_details row for an EXCHANGE transaction,
-- and none for other transaction types.
CREATE OR REPLACE FUNCTION validate_exchange_details_relationship(
	p_transaction_id UUID
)
	RETURNS VOID
	LANGUAGE plpgsql
AS
$$
DECLARE
	current_type  TRANSACTION_TYPE;
	details_count BIGINT;
BEGIN
	SELECT type
	INTO current_type
	FROM transactions
	WHERE id = p_transaction_id;

	IF NOT FOUND
	THEN
		RETURN;
	END IF;

	SELECT COUNT(*)
	INTO details_count
	FROM exchange_details
	WHERE exchange_details.transaction_id = p_transaction_id;

	IF current_type = 'EXCHANGE' AND details_count <> 1 THEN
		RAISE EXCEPTION
			'Exchange transaction % must have exactly one exchange_details row',
			p_transaction_id;
	END IF;

	IF current_type <> 'EXCHANGE' AND details_count <> 0 THEN
		RAISE EXCEPTION
			'Non-exchange transaction % cannot have exchange details',
			p_transaction_id;
	END IF;
END;
$$;

CREATE OR REPLACE FUNCTION check_exchange_details_relationship()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
BEGIN
	PERFORM validate_exchange_details_relationship(
		NEW.transaction_id
			);

	RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION check_exchange_details_relationship_transaction()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
BEGIN

	PERFORM validate_exchange_details_relationship(
		NEW.id
			);

	RETURN NULL;
END;
$$;


CREATE CONSTRAINT TRIGGER exchange_details_transaction_check
	AFTER INSERT
	ON exchange_details
	DEFERRABLE INITIALLY DEFERRED
	FOR EACH ROW
EXECUTE FUNCTION check_exchange_details_relationship();

CREATE CONSTRAINT TRIGGER transactions_exchange_details_check
	AFTER INSERT OR UPDATE OF type
	ON transactions
	DEFERRABLE INITIALLY DEFERRED
	FOR EACH ROW
EXECUTE FUNCTION check_exchange_details_relationship_transaction();


COMMIT;