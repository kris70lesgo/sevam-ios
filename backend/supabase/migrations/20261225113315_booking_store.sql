CREATE SCHEMA IF NOT EXISTS pronto_private;
REVOKE ALL ON SCHEMA pronto_private FROM PUBLIC;

CREATE TABLE pronto_private.booking_submissions (
    client_request_id text PRIMARY KEY CHECK (length(client_request_id) BETWEEN 1 AND 128),
    request_fingerprint jsonb NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE pronto_private.bookings (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_request_id text NOT NULL REFERENCES pronto_private.booking_submissions(client_request_id),
    visit_order smallint NOT NULL CHECK (visit_order BETWEEN 0 AND 6),
    start_at timestamptz NOT NULL,
    ends_at timestamptz NOT NULL,
    status text NOT NULL CHECK (status IN ('local_pending', 'cancelled')),
    payload jsonb NOT NULL,
    UNIQUE (client_request_id, visit_order),
    CHECK (ends_at > start_at)
);

CREATE INDEX bookings_active_slot_idx
    ON pronto_private.bookings (start_at, ends_at)
    WHERE status = 'local_pending';
