BEGIN;

CREATE TABLE exchange_rates
(
	id                UUID PRIMARY KEY      DEFAULT gen_random_uuid(),
	base_currency_id  UUID         NOT NULL REFERENCES currencies (id)
		ON DELETE RESTRICT,
	quote_currency_id UUID         NOT NULL REFERENCES currencies (id)
		ON DELETE RESTRICT,
	rate              NUMERIC      NOT NULL
		CHECK (rate > 0),
	source            VARCHAR(100) NOT NULL,
	valid_from        TIMESTAMPTZ  NOT NULL,
	valid_until       TIMESTAMPTZ,
	created_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),

	CONSTRAINT exchange_rates_validity_period
		CHECK ( valid_until IS NULL
			OR valid_until > valid_from ),

	CONSTRAINT exchange_rates_currency_different_currencies
		CHECK ( base_currency_id <> quote_currency_id )
);

CREATE INDEX exchange_rates_lookup_idx ON exchange_rates (base_currency_id, quote_currency_id, valid_from DESC);

CREATE TABLE exchange_details
(
	transaction_id     UUID PRIMARY KEY REFERENCES transactions (id)
		ON DELETE RESTRICT,
	exchange_rate_id   UUID           NOT NULL REFERENCES exchange_rates (id)
		ON DELETE RESTRICT,
	applied_rate       NUMERIC(20, 2) NOT NULL
		CHECK (applied_rate > 0),
	source_amount      NUMERIC(20, 2) NOT NULL
		CHECK (source_amount > 0),
	destination_amount NUMERIC(20, 2) NOT NULL
		CHECK (destination_amount > 0),
	fee_amount         NUMERIC(20, 2) NOT NULL DEFAULT 0
		CHECK ( fee_amount >= 0 ),
	created_at         TIMESTAMPTZ    NOT NULL DEFAULT NOW()

);

COMMIT;
