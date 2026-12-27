# Pronto local API

This Rust service supplies a local, provider independent API for the iOS recreation. Its catalog follows the service IDs and visible duration prices in `ProntoCloneApp.swift`. The schedule uses the app's example afternoon slots. These are fixtures, not live availability or binding prices.

## Run

Install Rust 1.93 or newer, then run from this directory.

```sh
cargo run --locked
```

The server listens on `127.0.0.1:8080` by default. Set `PRONTO_BIND` to change the socket address.

The Debug iOS app can opt into catalog prices and schedule availability from
this API. Without `PRONTO_API_BASE_URL` it uses its bundled reference data.
The client validates service IDs and names and checks the date, duration and
time zone of availability responses. The opt-in local booking test is described below.

### Local checkout in the regular cart

For the iOS simulator, start the server and launch the Debug app with both
environment variables set.

```sh
SIMCTL_CHILD_PRONTO_API_BASE_URL=http://127.0.0.1:8080 \
SIMCTL_CHILD_PRONTO_CART_BACKEND=1 \
  xcrun simctl launch --terminate-running-process <simulator-udid> com.example.ProntoClone
```

Choose a scheduled time, save an address, and continue through checkout.
The cart loads available starts for the selected date and the total booked
duration, including quantities. It disables confirmation while availability
loads and offers a retry if the request fails.
The local service receives the address, selected services and start time when
you tap **Save local booking**. It creates pending development records only.
Each recurring visit is saved and cancelled independently. The local service
supports two to seven visits per series, within its seven-day sample window.
Instant bookings, passes, upgrades, tips and slot surcharges are unavailable
in this mode. The app keeps a retry key for the same submission and checks
the original request ID before cancelling a server record.

Run `tests/run-cart-backend-ui.sh` to verify checkout and cancellation with
an isolated server and fictional address. The ordinary app remains device-local
unless the development option is explicitly enabled. No payment, dispatch,
SMS or hosted service is connected by this option.

For the iOS simulator, start the server, then launch with the environment
variable below. Obtain the simulator identifier from
`xcrun simctl list devices booted`.

```sh
SIMCTL_CHILD_PRONTO_API_BASE_URL=http://127.0.0.1:8080 \
  xcrun simctl launch <simulator-udid> com.example.ProntoClone
```

The Debug client also accepts a trusted HTTPS endpoint. A physical iPhone's
loopback address refers to the phone itself. Keep this unauthenticated service
on a trusted development network.

By default bookings exist only until the process exits. To persist them locally, set a file path.

```sh
PRONTO_BOOKINGS_FILE=./data/bookings.json cargo run --locked
```

The file contains booking addresses in plain JSON. Keep it on a private development machine. The server writes an atomic replacement before acknowledging a booking. Use one server process per file. A malformed existing snapshot stops startup so it cannot be overwritten silently.

### Opt-in Postgres persistence

Set `PRONTO_STORAGE=postgres` to use a server-side Postgres connection. The iOS client keeps the same loopback API contract and never receives the database URL or credentials. File mode remains the default. In Postgres mode `PRONTO_BOOKINGS_FILE` is ignored.

```sh
PRONTO_STORAGE=postgres \
PRONTO_DATABASE_URL='postgresql://postgres:local-password@127.0.0.1:54322/postgres' \
PRONTO_DATABASE_SSL_MODE=disable \
cargo run --locked
```

`PRONTO_DATABASE_URL` is required and must be held only by the backend process. `PRONTO_DATABASE_SSL_MODE` supports `verify-full`, `require`, or `disable`; the default is `verify-full`. Use `verify-full` with the Supabase server CA certificate configured for SQLx. `disable` is an explicit local development override for a loopback database only. Never use it for a hosted project. The migration creates `pronto_private`, which is excluded from the local Data API schema list and has no `PUBLIC` schema grants. Use a database role limited to this schema in deployed environments.

The migration source is `supabase/migrations/`. SQLx embeds and applies these migrations at backend startup using `pronto_private._sqlx_migrations`; this backend is the migration runner for this mode. Use the Supabase CLI to create migration files and lint a local project when its Docker services are available. Do not also run `supabase db reset` against the same database used by this backend, because that command has its own migration ledger. Supabase CLI local development uses the minimal `supabase/config.toml`; seed loading is disabled, so no seed file is needed. No hosted project is configured here.

Each create or cancellation transaction takes a Postgres advisory transaction lock before checking active slots or request keys. That preserves atomic series writes and idempotency between multiple backend processes. Request fingerprints and booking rows are committed in the same transaction. History and cancellation survive backend restarts. Cancelled bookings remain in history, release their slot, and an identical retry returns the stored cancelled visit. The catalog and availability windows remain local fixtures, not live provider data.

## HTTP contract

All request and response bodies use JSON. Prices are integer INR values. Timestamps are RFC 3339 with an explicit offset. Dates use `YYYY-MM-DD` in India time.

| Method and path | Response |
| --- | --- |
| `GET /health` | `{"status":"ok","mode":"local_demo"}` |
| `GET /v1/services` | Catalog in iOS display order. Each service includes `id`, `name`, `is_new`, `rating` and `durations`. |
| `GET /v1/services/{id}` | One catalog service, or 404. Duration entries contain `minutes`, `price_inr` and nullable `original_price_inr`. |
| `GET /v1/availability?date=YYYY-MM-DD&duration_minutes=60` | `date`, `duration_minutes`, `timezone` and available `starts` timestamps. |
| `POST /v1/bookings` | Validates and creates a local pending booking. Returns `{"booking": ..., "created": true}` with 201. |
| `POST /v1/booking-series` | Saves 2 to 7 visits together. Returns `{"bookings": [...], "created": true}` with 201. |
| `GET /v1/bookings` | Local booking history, newest first. |
| `GET /v1/bookings/{id}` | The saved booking, or 404. |
| `POST /v1/bookings/{id}/cancel` | Returns the cancelled booking, or 404 if it does not exist. |

Example booking body, using a future date within the next seven India calendar days:

```json
{
  "client_request_id": "unique-client-generated-key",
  "start_at": "2026-12-25T12:00:00+05:30",
  "address": "Example address, Gurugram",
  "items": [
    {"service_id": 0, "minutes": 90, "quantity": 1},
    {"service_id": 2, "minutes": 60, "quantity": 1}
  ]
}
```

The response booking contains `id`, `status` (currently `local_pending`), `request`, priced `items`, `total_inr` and `duration_minutes`. Each priced item adds `unit_price_inr` and `line_total_inr`. Client prices are rejected. Repeating the same request with the same key returns 200 and `created: false`. Reusing the key for a different request returns 409.

Cancellation changes the status to `cancelled` and releases the simulated
resource. Repeating cancellation returns the same booking. Replaying its
creation request preserves the cancelled status. History and cancellation
are available only in this unauthenticated local development service.

### Repeat visits

Use a single request key and provide an ordered list of times for the same
address and services. For example, adjust these dates to fall inside the sample
window before posting to `/v1/booking-series`.

```json
{
  "client_request_id": "two-afternoons",
  "starts_at": ["2026-12-26T12:00:00+05:30", "2026-12-28T12:00:00+05:30"],
  "address": "Example address, Gurugram",
  "items": [{"service_id": 1, "minutes": 60, "quantity": 1}]
}
```

The server validates and prices all visits before committing them in one
snapshot. An invalid count, address, key or item returns 422. Unavailable
starts, duplicate times and overlapping visits return 409. If any visit
fails, the entire submission leaves history and availability untouched.

Each returned entry has its own booking ID, per-visit price and `request.start_at`
in input order. The visits share the original `client_request_id`. Retry with
the same key, ordered times, address and items to get 200 and `created: false`,
including each visit’s current status. The same key with a changed order,
payload or single-booking submission returns 409. Cancel an individual visit
at `POST /v1/bookings/{id}/cancel` using its booking ID.

The service allows sample starts every 30 minutes from 12:00 through 16:00, for today through six days ahead. Past starts are removed. A local pending booking occupies one simulated resource for the sum of item minutes multiplied by quantities. Overlapping bookings return 409. Availability is a development fixture and makes no promise about actual professional capacity.

Errors use `{"code":"...","message":"..."}` for invalid requests handled by the API. Common statuses are 400 for malformed input, 404 for missing records, 409 for conflicts, 422 for invalid booking values and 500 for storage failures.

## Verification

```sh
cargo fmt --check
cargo test --locked
```

Tests exercise the HTTP router without external services, including catalog order and prices, booking validation, retries, overlap, local calendar boundaries, atomic series creation, storage errors and file restart behavior. The Postgres integration test runs when `PRONTO_TEST_DATABASE_URL` points to a disposable local database; it applies the embedded migration and checks series creation, replay conflicts, history, cancellation and slot release. Set `PRONTO_TEST_DATABASE_SSL_MODE=disable` only for local loopback Postgres.

The optional iOS history and cancellation UI test starts an isolated loopback
server, seeds a fictional booking, and checks the resulting server status.
Run it from the repository root with `tests/run-local-backend-ui.sh`. Set
`SIMULATOR_ID` to select a different bootable iOS simulator.

The Swift catalog and availability decoders can also be checked against the running local API
from the repository root.

```sh
swiftc Pronto/ProntoLocalAPI.swift tests/ProntoLocalAPISmoke.swift -o /tmp/pronto-api-smoke
PRONTO_API_BASE_URL=http://127.0.0.1:8080 /tmp/pronto-api-smoke
```

## Integration boundary

The Debug iOS app maps service IDs and duration choices to the catalog and requests availability for the selected duration. The local booking test submits a booking using a fresh request key and retains that key when retrying the identical submission. It displays the server total.

The optional Postgres store is compatible with a dedicated Supabase database
and was verified on local Postgres. A hosted project and Twilio Verify setup
are pending. The API is for development on loopback and uses sample pricing and
capacity. User authentication, payments and professional assignment require
provider integration before deployment.

## Local booking test

Start the server on loopback, then launch the Debug simulator build with

```sh
SIMCTL_CHILD_PRONTO_API_BASE_URL=http://127.0.0.1:8080 \
SIMCTL_CHILD_PRONTO_LOCAL_BOOKING_TEST=1 \
  xcrun simctl launch --terminate-running-process <simulator-udid> com.example.ProntoClone
```

The cart shows **Local booking test** for ordinary service items. Set Daily
visits to one for a single booking or choose up to seven consecutive visits
within the current availability window. The time picker shows slots available
on every selected day. Use a fictional address. The receipt lists individual
visits and the pending total. Select a visit to cancel it independently.
Identical retries reuse the request key. Passes and upgrades are excluded.
Booking requests are restricted to loopback HTTP and redirects are rejected.
Use an iOS simulator to reach the Mac's loopback address.

To verify the Swift booking client against an isolated development server, set
`PRONTO_TEST_BOOKING=1` alongside `PRONTO_API_BASE_URL` when running the smoke
test. This creates a fictional single booking and a two-visit series, checks
replay and history, and cancels all three visits.
