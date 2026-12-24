BEGIN;

CREATE TABLE transaction_status_history
(
	id              UUID PRIMARY KEY            DEFAULT gen_random_uuid(),
	transaction_id  UUID               NOT NULL REFERENCES transactions (id)
		ON DELETE RESTRICT,
	previous_status TRANSACTION_STATUS NOT NULL,
	new_status      TRANSACTION_STATUS NOT NULL,
	reason_code     VARCHAR(50),
	reason_message  TEXT,
	created_at      TIMESTAMPTZ        NOT NULL DEFAULT NOW(),

	CONSTRAINT transaction_status_history_transition_valid
		CHECK ( previous_status IS NULL OR previous_status <> new_status )
);

CREATE INDEX transaction_status_history_transaction_created_idx
	ON transaction_status_history (transaction_id, created_at);

COMMIT;