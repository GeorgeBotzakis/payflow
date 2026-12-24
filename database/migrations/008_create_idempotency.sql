BEGIN;

CREATE TABLE idempotency_records
(
	id             UUID PRIMARY KEY      DEFAULT gen_random_uuid(),
	key            VARCHAR(255) NOT NULL UNIQUE,
	transaction_id UUID         NOT NULL UNIQUE REFERENCES transactions (id)
		ON DELETE RESTRICT,
	request_hash   VARCHAR(64)  NOT NULL,
	created_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
	expires_at     TIMESTAMPTZ  NOT NULL

		CONSTRAINT idempotency_expiry_after_creation
			CHECK ( expires_at > created_at )

		CONSTRAINT idempotency_key_not_empty
			CHECK ( LENGTH(BTRIM(key)) > 0 )

		CONSTRAINT request_hash_not_empty
			CHECK ( LENGTH(BTRIM(request_hash)) > 0 )
);

CREATE INDEX idempotency_records_expires_at_idx
	ON idempotency_records (expires_at);

COMMIT;