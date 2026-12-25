-- Every table has the same shape: the thing itself as JSON (exactly what the world service holds in memory) and a few
-- columns PostgreSQL works out of it, for support, statistics and the deletion of personal data.
CREATE TABLE accounts (
	id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL,
	key text GENERATED ALWAYS AS (data->>'key') STORED,
	PRIMARY KEY (id, sub));
CREATE UNIQUE INDEX accounts_key ON accounts (key);

CREATE TABLE players (
	id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL,
	name text GENERATED ALWAYS AS (data->>'name') STORED,
	alliance bigint GENERATED ALWAYS AS ((data->>'ally')::bigint) STORED,
	PRIMARY KEY (id, sub));
CREATE UNIQUE INDEX players_name ON players (name);

CREATE TABLE marches (
	id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL,
	owner bigint GENERATED ALWAYS AS ((data->>'o')::bigint) STORED,
	PRIMARY KEY (id, sub));
CREATE INDEX marches_owner ON marches (owner);

CREATE TABLE sites (id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL, PRIMARY KEY (id, sub));

CREATE TABLE alliances (
	id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL,
	tag text GENERATED ALWAYS AS (data->>'tag') STORED,
	PRIMARY KEY (id, sub));

CREATE TABLE mails (
	id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL,
	owner bigint GENERATED ALWAYS AS ((data->>'o')::bigint) STORED,
	PRIMARY KEY (id, sub));
CREATE INDEX mails_owner ON mails (owner);

CREATE TABLE chats (
	id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL,
	author bigint GENERATED ALWAYS AS ((data->>'f')::bigint) STORED,
	PRIMARY KEY (id, sub));
CREATE INDEX chats_author ON chats (author);

CREATE TABLE reports (
	id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL,
	PRIMARY KEY (id, sub));

-- answers already given to commands with a key (id = player, sub = key)
CREATE TABLE idem (id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL, PRIMARY KEY (id, sub));

-- id 1: the world's clock, season and counters; id 2: its land
CREATE TABLE world (id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL, PRIMARY KEY (id, sub));

-- how far the journal has been written here, and which process may write
CREATE TABLE journal_state (one int PRIMARY KEY CHECK (one = 1), seq bigint NOT NULL, instance text NOT NULL);
INSERT INTO journal_state VALUES (1, 0, '');
