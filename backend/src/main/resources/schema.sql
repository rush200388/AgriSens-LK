CREATE TABLE IF NOT EXISTS detection (
 id BIGSERIAL PRIMARY KEY,
 crop VARCHAR(80) NOT NULL,
 label VARCHAR(200) NOT NULL,
 confidence DOUBLE PRECISION NOT NULL CHECK (confidence >= 0 AND confidence <= 1),
 created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Account upgrade: original detections are preserved; legacy rows remain unassigned.
CREATE TABLE IF NOT EXISTS agri_account (
 id BIGSERIAL PRIMARY KEY,
 username VARCHAR(40) NOT NULL UNIQUE,
 display_name VARCHAR(80) NOT NULL,
 password_salt VARCHAR(64) NOT NULL,
 password_hash VARCHAR(128) NOT NULL,
 role VARCHAR(10) NOT NULL CHECK(role IN ('FARMER','OFFICER')),
 created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS agri_session (
 token_hash VARCHAR(64) PRIMARY KEY,
 account_id BIGINT NOT NULL REFERENCES agri_account(id) ON DELETE CASCADE,
 expires_at TIMESTAMPTZ NOT NULL
);
ALTER TABLE detection ADD COLUMN IF NOT EXISTS account_id BIGINT REFERENCES agri_account(id);
CREATE INDEX IF NOT EXISTS detection_account_idx ON detection(account_id,created_at DESC);
CREATE TABLE IF NOT EXISTS agri_guidance (
 id INTEGER PRIMARY KEY CHECK(id=1),
 guidance_en VARCHAR(2000) NOT NULL,
 guidance_si VARCHAR(2000) NOT NULL
);
INSERT INTO agri_guidance(id,guidance_en,guidance_si)
VALUES (1,'Keep a record of visible symptoms and consult your local agriculture officer for confirmation.','පත්‍රයේ ලක්ෂණ සටහන් කර තහවුරු කිරීම සඳහා කෘෂිකර්ම නිලධාරියෙකුගෙන් උපදෙස් ලබා ගන්න.')
ON CONFLICT(id) DO NOTHING;

-- FARM_DATABASE_SYNC_V1
-- One authenticated farmer's crop profiles, calendar and saved history per row.
-- Model prediction logs continue to use the existing detection table.
CREATE TABLE IF NOT EXISTS agri_farm_state (
    account_id BIGINT PRIMARY KEY REFERENCES agri_account(id) ON DELETE CASCADE,
    revision BIGINT NOT NULL CHECK (revision > 0),
    state_json JSONB NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT agri_farm_state_shape CHECK (
        CASE WHEN (
            jsonb_typeof(state_json)='object'
            AND jsonb_typeof(state_json->'crops')='array'
            AND jsonb_typeof(state_json->'tasks')='array'
            AND jsonb_typeof(state_json->'records')='array'
        ) IS TRUE THEN
            (state_json - 'crops' - 'tasks' - 'records')='{}'::jsonb
            AND jsonb_array_length(state_json->'crops') <= 1000
            AND jsonb_array_length(state_json->'tasks') <= 1000
            AND jsonb_array_length(state_json->'records') <= 1000
            AND NOT jsonb_path_exists(state_json, '$.crops[*] ? (@.type() != "object")')
            AND NOT jsonb_path_exists(state_json, '$.tasks[*] ? (@.type() != "object")')
            AND NOT jsonb_path_exists(state_json, '$.records[*] ? (@.type() != "object")')
            AND octet_length(state_json::text) <= 1000000
        ELSE FALSE END
    )
);
