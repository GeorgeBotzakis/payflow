BEGIN;

CREATE TABLE accounts
(
	id          UUID PRIMARY KEY        DEFAULT gen_random_uuid(),
	type        ACCOUNT_TYPE   NOT NULL,
	currency_id UUID REFERENCES currencies (id)
		ON DELETE RESTRICT,
	user_id     UUID REFERENCES users (id)
		ON DELETE RESTRICT,
	purpose     ACCOUNT_PURPOSE,
	status      ACCOUNT_STATUS NOT NULL DEFAULT 'OPEN',
	created_at  TIMESTAMPTZ    NOT NULL DEFAULT NOW(),
	closed_at   TIMESTAMPTZ,

	CONSTRAINT accounts_ownership_rules
		CHECK (
			(type = 'CUSTOMER'
				AND user_id IS NOT NULL
				AND purpose IS NULL)
				OR
			(type = 'SYSTEM'
				AND user_id IS NULL
				AND purpose IS NOT NULL)
			),
	CONSTRAINT accounts_closure_rules
		CHECK ( (status = 'OPEN' AND closed_at IS NULL)
			OR
				(status = 'CLOSED' AND closed_at IS NOT NULL)
			)


);

-- A user can have only one open account per currency.
CREATE UNIQUE INDEX accounts_one_open_customer_account
	ON accounts (user_id, currency_id)
	WHERE type = 'CUSTOMER' AND status = 'OPEN';

CREATE INDEX accounts_user_id_idx ON accounts (user_id)
	WHERE user_id IS NOT NULL;

CREATE INDEX accounts_currency_id_idx
	ON accounts (currency_id);


COMMIT;