-- Mesma estrutura que o repositório original cria ao conectar no PostgreSQL.
-- A inicializacao antecipada evita disputa entre dois backends no primeiro boot.
CREATE TABLE IF NOT EXISTS game (
    game_id TEXT PRIMARY KEY,
    password TEXT,
    attempts INTEGER
);
