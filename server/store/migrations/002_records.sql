-- how each Age ended (id = season)
CREATE TABLE records (id bigint NOT NULL, sub text NOT NULL DEFAULT '', data jsonb NOT NULL, PRIMARY KEY (id, sub));
