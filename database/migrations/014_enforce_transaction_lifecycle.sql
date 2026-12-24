BEGIN;

-- Store the reason associated with the latest status transition.
ALTER TABLE transactions
	ADD COLUMN status_reason_code    VARCHAR(50),
	ADD COLUMN status_reason_message TEXT;

-- Validate status transitions and maintain completion timestamps.
CREATE OR REPLACE FUNCTION validate_transaction_status_transition()
	RETURNS TRIGGER
	LANGUAGE Plpgsql
AS
$$
BEGIN
	IF TG_OP = 'INSERT' THEN
		IF NEW.status <> 'PENDING' THEN
			RAISE EXCEPTION
				'Transactions must initially have PENDING status';
		END IF;

		NEW.completed_at := NULL;
		NEW.updated_at := NOW();

		RETURN NEW;
	END IF;

	IF NEW.status = OLD.status THEN
		RETURN NEW;
	END IF;

	IF OLD.status = 'PENDING'
		AND NEW.status NOT IN ('APPROVED', 'REJECTED') THEN
		RAISE EXCEPTION
			'Invalidation transaction status transition: % -> %',
			OLD.status,
			NEW.status;
	END IF;
	IF OLD.STATUS NOT IN ('PENDING', 'APPROVED') THEN
		RAISE EXCEPTION
			'Transaction status % is terminal',
			OLD.status;
	END IF;
	IF NEW.status = 'COMPLETED' THEN
		NEW.completed_at := NOW();
	END IF;
	NEW.updated_at := NOW();

	RETURN NEW;
END;
$$;

CREATE TRIGGER transactions_status_transition_check
	BEFORE INSERT OR UPDATE OF status
	ON transactions
	FOR EACH ROW
EXECUTE FUNCTION validate_transaction_status_transition();

-- Automatically record initial status and every subsequent transition.
CREATE OR REPLACE FUNCTION record_transaction_status_history()
	RETURNS TRIGGER
	LANGUAGE plpgsql
AS
$$
BEGIN
	IF TG_OP = 'INSERT' THEN
		INSERT INTO transaction_status_history (transaction_id, previous_status, new_status, reason_code,
												reason_message)
		VALUES (NEW.id,
				NULL,
				NEW.status,
				NEW.status_reason_code,
				NEW.status_reason_message);
	ELSIF NEW.status IS DISTINCT FROM OLD.status THEN
		INSERT INTO transaction_status_history (transaction_id,
												previous_status,
												new_status,
												reason_code,
												reason_message)
		VALUES (NEW.id,
				OLD.status,
				NEW.status,
				NEW.status_reason_code,
				NEW.status_reason_message);
	END IF;

	RETURN NULL;

END;
$$;


CREATE TRIGGER transactions_status_history_record
	AFTER INSERT OR UPDATE OF status
	ON transactions
	FOR EACH ROW
EXECUTE FUNCTION record_transaction_status_history();

COMMIT;