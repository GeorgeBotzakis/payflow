BEGIN;

-- Transaction identity fields cannot be changed after creation.
CREATE OR REPLACE FUNCTION prevent_transaction_identity_change()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS $$
BEGIN
	RAISE EXCEPTION
		'Transaction financial identity cannot be modified';
END;
$$;

CREATE TRIGGER transactions_identity_immutable
	BEFORE UPDATE OF
		type,
		source_account_id,
		destination_account_id,
		amount,
		reverses_transaction_id
	ON transactions
	FOR EACH ROW
EXECUTE FUNCTION prevent_transaction_identity_change();

-- Applied exchange details are immutable.
CREATE TRIGGER exchange_details_immutable
	BEFORE UPDATE OR DELETE ON exchange_details
	FOR EACH ROW
EXECUTE FUNCTION prevent_financial_record_mutation();


COMMIT;