BEGIN;

CREATE TABLE journal_entries
(
	id             UUID PRIMARY KEY     DEFAULT gen_random_uuid(),
	transaction_id UUID        NOT NULL REFERENCES transactions (id)
		ON DELETE RESTRICT,
	description    TEXT,
	created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX journal_entries_transaction_id_idx ON journal_entries (transaction_id);

CREATE TABLE journal_postings
(
	id               UUID PRIMARY KEY           DEFAULT gen_random_uuid(),
	journal_entry_id UUID              NOT NULL REFERENCES journal_postings (id)
		ON DELETE RESTRICT,
	account_id       UUID              NOT NULL REFERENCES accounts (id)
		ON DELETE RESTRICT,
	direction        POSTING_DIRECTION NOT NULL,
	amount           NUMERIC(20, 2)    NOT NULL
		CHECK ( amount > 0 ),
	created_at       TIMESTAMPTZ       NOT NULL DEFAULT NOW(),
	description      TEXT
);

CREATE INDEX journal_postings_journal_entry_id_idx ON journal_postings (journal_entry_id);
CREATE INDEX journal_account_created_at_idx ON journal_postings (account_id, created_at DESC);

COMMIT;