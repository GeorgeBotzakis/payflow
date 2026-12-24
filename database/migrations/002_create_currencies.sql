BEGIN;

CREATE TABLE currencies
(
	id         UUID PRIMARY KEY      DEFAULT gen_random_uuid(),
	code       CHAR(3)      NOT NULL UNIQUE,
	name       VARCHAR(100) NOT NULL UNIQUE,
	scale      SMALLINT     NOT NULL
		CHECK ( scale >= 0 ),
	created_at TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
	CONSTRAINT currencies_code_format
		CHECK ( code ~ '^[A-Z]{3}$' )
);

COMMIT;