BEGIN;

CREATE TABLE transactions
(
	id                     UUID PRIMARY KEY            DEFAULT gen_random_uuid(),
	type                   TRANSACTION_TYPE   NOT NULL,
	status                 TRANSACTION_STATUS NOT NULL,
	source_account_id      UUID               NOT NULL REFERENCES accounts (id)
		ON DELETE RESTRICT,
	destination_account_id UUID               NOT NULL REFERENCES accounts (id)
		ON DELETE RESTRICT,
	-- Initial precision of monetary amounts. subject to change.
	amount                 NUMERIC(20,2),
	reverses_transaction_id    UUID REFERENCES accounts (id)
		ON DELETE RESTRICT,
	created_at             TIMESTAMPTZ        NOT NULL DEFAULT NOW(),
	updated_at             TIMESTAMPTZ        NOT NULL DEFAULT NOW(),
	completed_at           TIMESTAMPTZ,
	reference              TEXT

	CONSTRAINT transactions_distinct_accounts
		CHECK (source_account_id <> destination_account_id),

	CONSTRAINT transactions_positive_amount
		CHECK (amount IS NULL OR amount > 0),

	CONSTRAINT transactions_type_amount_rules
		CHECK (
			(
				type IN ('DEPOSIT', 'WITHDRAWAL', 'TRANSFER')
					AND amount IS NOT NULL
				)
				OR
			(
				type IN ('EXCHANGE', 'REVERSAL')
					AND amount IS NULL
				)
			),

	CONSTRAINT transactions_reversal_rules
		CHECK ( (type = 'REVERSAL' AND reverses_transaction_id IS NOT NULL)
		            OR (type <> 'REVERSAL' AND reverses_transaction_id IS NULL)
			),

	CONSTRAINT transactions_completion_timestamp
		CHECK (
			(status = 'COMPLETED' AND completed_at IS NOT NULL)
				OR
			(status <> 'COMPLETED' AND completed_at IS NULL)
			)
);

-- A transaction can be fully reversed only once.
CREATE UNIQUE INDEX transactions_one_reversal_per_transaction
	ON transactions (reverses_transaction_id)
	WHERE reverses_transaction_id IS NOT NULL;

CREATE INDEX source_account_id_created_at_idx ON transactions(source_account_id, created_at DESC);
CREATE INDEX destination_account_id_created_at_idx ON transactions(destination_account_id, created_at DESC);
-- Useful for retrieving transactions by lifecycle status.
CREATE INDEX transactions_status_created_idx
	ON transactions (status, created_at);

COMMIT;