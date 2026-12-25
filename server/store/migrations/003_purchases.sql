-- what was bought with money (id = our own number; the token itself is only kept until Google has been told)
CREATE TABLE purchases (id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL,
	player bigint GENERATED ALWAYS AS ((data->>'p')::bigint) STORED,
	PRIMARY KEY (id, sub));
CREATE INDEX purchases_player ON purchases (player);
