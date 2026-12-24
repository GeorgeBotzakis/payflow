BEGIN;

-- Remove the fixed two-decimal scale
ALTER TABLE transactions
	ALTER COLUMN amount TYPE NUMERIC;

ALTER TABLE exchange_rates
	ALTER COLUMN rate TYPE NUMERIC;

ALTER TABLE exchange_details
	ALTER COLUMN applied_rate TYPE NUMERIC,
	ALTER COLUMN source_amount TYPE NUMERIC,
	ALTER COLUMN destination_amount TYPE NUMERIC,
	ALTER COLUMN fee_amount TYPE NUMERIC;

ALTER TABLE journal_postings
	ALTER COLUMN amount TYPE NUMERIC;

-- Exchange rates retain the previously agreed two-decimal limit
ALTER TABLE exchange_rates
	ADD CONSTRAINT exchange_rates_rate_precision
		CHECK (rate = ROUND(rate, 2));
ALTER TABLE exchange_details
	ADD CONSTRAINT exchange_details_rate_precision
		CHECK (applied_rate = ROUND(applied_rate, 2));

CREATE OR REPLACE FUNCTION validate_transaction_amount_precision()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
DECLARE
	currency_scale SMALLINT;
BEGIN
	IF NEW.amount IS NULL THEN
		RETURN NEW;
	END IF;

	SELECT c.scale
	INTO currency_scale
	FROM accounts a
			 JOIN currencies c ON c.id = a.currency_id
	WHERE a.id = NEW.source_account_id;

	IF NOT FOUND THEN
		RAISE EXCEPTION
			'Source account % does not exist',
			NEW.source_account_id;
	END IF;

	IF NEW.amount <> ROUND(NEW.amount, currency_scale) THEN
		RAISE EXCEPTION
			'Transaction amount % exceeds currency scale of %',
			NEW.amount,
			currency_scale;
	END IF;

	RETURN NEW;
END;
$$;

CREATE TRIGGER transactions_amount_precision_check
	BEFORE INSERT OR UPDATE OF amount, source_account_id
	ON transactions
	FOR EACH ROW
EXECUTE FUNCTION validate_transaction_amount_precision();

-- Validate every journal posting against its account currency.
CREATE OR REPLACE FUNCTION validate_journal_posting_precision()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
DECLARE
	currency_scale SMALLINT;
BEGIN
	SELECT c.scale
	INTO currency_scale
	FROM accounts a
			 JOIN currencies c ON c.id = a.currency_id
	WHERE a.id = NEW.account_id;

	IF NOT FOUND THEN
		RAISE EXCEPTION
			'Account % does not exist',
			NEW.account_id;
	END IF;

	IF NEW.amount <> ROUND(NEW.amount, currency_scale) THEN
		RAISE EXCEPTION
			'Posting amount % exceeds currency scale of %',
			NEW.amount,
			currency_scale;
	END IF;
	RETURN NEW;
END;
$$;

CREATE TRIGGER journal_postings_amount_precision_check
	BEFORE INSERT
	ON journal_postings
	FOR EACH ROW
EXECUTE FUNCTION validate_journal_posting_precision();

-- Validate exchange amounts against their respective account currencies
CREATE OR REPLACE FUNCTION validate_exchange_amount_precision()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
DECLARE
	source_scale      SMALLINT;
	destination_scale SMALLINT;
BEGIN
	SELECT source_currency.scale, destination_currency.scale
	INTO source_scale, destination_scale
	FROM transactions t
			 JOIN accounts source_account
				  ON source_account.id = t.source_account_id
			 JOIN currencies source_currency ON source_currency.id = source_account.currency_id
			 JOIN accounts destination_account ON destination_account.id = t.destination_account_id
			 JOIN currencies destination_currency ON destination_currency.id = destination_account.currency_id
	WHERE t.id = NEW.transaction_id
	  AND t.type = 'EXCHANGE';

	IF NOT FOUND THEN
		RAISE EXCEPTION
			'Exchange details must reference an exchange transaction.';
	END IF;

	IF NEW.source_amount <> ROUND(NEW.source_amount, source_scale) THEN
		RAISE EXCEPTION
			'Source amount exceeds currency scale of %',
			source_scale;
	END IF;

	IF NEW.fee_amount <> ROUND(NEW.fee_amount, source_scale) THEN
		RAISE EXCEPTION
			'Fee amount exceeds source currency scale of %',
			source_scale;
	END IF;
	IF NEW.destination_amount <> ROUND(NEW.destination_amount, destination_scale) THEN
		RAISE EXCEPTION
			'Destination amount exceeds currency scale of %',
			destination_scale;
	END IF;

	RETURN NEW;
END;
$$;

CREATE TRIGGER exchange_details_amount_precision_check
	BEFORE INSERT OR UPDATE ON exchange_details
	FOR EACH ROW
EXECUTE FUNCTION validate_exchange_amount_precision();

COMMIT;