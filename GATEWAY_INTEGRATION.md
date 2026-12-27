# Sevam iOS shared gateway integration

The iOS app uses one HTTPS gateway. Service pricing, capacity, bookings,
payment creation, payment confirmation, dispatch, and provider credentials
belong to that shared backend. The routes below describe the client contract.
If the existing gateway has different paths or response fields, map them at
the gateway boundary.

## Build settings

Copy `Config/Sevam.local.example.xcconfig` to
`Config/Sevam.local.xcconfig`, set the gateway URL, then rebuild or set the
same public values in CI. Both Xcode configurations load
`Config/Sevam.xcconfig`. Debug runs also accept the same process environment
keys. Public settings are bundled in the Info.plist and should never contain
credentials.

| Setting | Meaning |
| --- | --- |
| `SEVAM_GATEWAY_URL` | HTTPS gateway base URL, optionally with a path prefix. The app appends `/v1`. |
| `SEVAM_GATEWAY_REQUIRED` | Set `YES` in a connected distribution build. A blank URL then produces a configuration error. A nonempty malformed URL always produces a configuration error. |
| `SEVAM_CHECKOUT_ENVIRONMENT` | `disabled` by default. `test` accepts Razorpay’s `rzp.io` link host by default. `live` requires an explicit Razorpay checkout host. |
| `SEVAM_CHECKOUT_HOSTS` | Comma-separated exact HTTPS hostnames for a hosted checkout, without wildcard names. This overrides the environment's default. |

With a blank gateway URL and `SEVAM_GATEWAY_REQUIRED=NO`, Sevam runs in demo
mode. Keep the existing `PRONTO_API_BASE_URL` loopback integration for Debug
fixtures. For a real gateway build, use the Sevam settings.

## Gateway wire contract

Use UTF-8 JSON, RFC 3339 timestamps with an offset, ISO dates
`YYYY-MM-DD` for service availability in `Asia/Kolkata`, and integer
paise for totals, fees and tips. Catalog `price_inr` and its optional
`original_price_inr` represent whole INR for compatibility with the iOS
catalog. Account-scoped requests use `Authorization: Bearer <access_token>`.
For user-facing failures return a meaningful HTTP status. The app presents a
local error message.

| Route | Auth | Request and response |
| --- | --- | --- |
| `GET /v1/services` | Public | Array of `{id,name,durations:[{minutes,price_inr,original_price_inr?}]}` using the app's current service IDs. Omitted services are unavailable. |
| `GET /v1/availability?date=YYYY-MM-DD&duration_minutes=30` | Public | `{date,duration_minutes,timezone,starts:[RFC3339]}`. Bookable capacity is revalidated by checkout. |
| `POST /v1/auth/otp` | Public | `{phone}` using E.164. Return a generic 2xx for accepted delivery. Apply rate limits and abuse controls. |
| `POST /v1/auth/verify` | Public | `{phone,code}` to `{access_token,refresh_token,expires_at}`. The tokens identify and scope the customer. |
| `POST /v1/auth/refresh` | Refresh token | `{refresh_token}` to a new session with the same response shape. Return 400 or 401 for expired or rejected refresh tokens. |
| `POST /v1/checkouts` | Account | Checkout payload shown below. Honor `Idempotency-Key` and `client_request_id` per account. Return the same checkout for the same key and payload, and 409 for reuse with a different payload. |
| `GET /v1/checkouts/{id}` | Owner | Return the current checkout with the same ID and the server-confirmed booking records once paid. |
| `GET /v1/bookings` | Account | Return an array of booking records for the signed-in customer. |
| `POST /v1/bookings/{id}/cancel` | Owner | Apply server eligibility and refund rules. Return the booking with `status: "cancelled"`. Repeat cancellation requests should return the same cancelled record. |
| `GET /v1/places/search?q=...` | Public | Return `[{id,title,subtitle,coordinate:{latitude,longitude}}]`. Include any provider attribution the deployment requires in the consuming experience. |
| `GET /v1/bookings/{id}/tracking` | Owner | Return `{status,updated_at,professional_location?,route,eta_seconds?}`. Locations and route points each use `{latitude,longitude}`. Use an empty route for no route. |

Checkout creation payload:

```json
{
  "client_request_id": "a-unique-retry-key",
  "mode": "scheduled",
  "starts_at": ["2030-01-21T09:30:00+05:30"],
  "address": "Example service address",
  "items": [{"service_id": 1, "minutes": 30, "quantity": 1}],
  "pass_requested": false,
  "verified_requested": false,
  "tip_paise": 0,
  "coupon_code": "OPTIONAL"
}
```

`mode` can be `instant`, `scheduled`, or `recurring`. Send an empty
`starts_at` for instant requests, one timestamp for scheduled requests, and
one or more for a recurring request. The gateway computes all amounts, validates service
eligibility and owns slot expiration. There is no client-supplied order total.

Checkout response:

```json
{
  "id": "checkout_1",
  "status": "awaiting_payment",
  "checkout_url": "https://rzp.io/i/sample",
  "total_paise": 5900
}
```

Statuses are `awaiting_payment`, `processing`, `confirmed`, `failed`, `expired`,
and `cancelled`. Supply an HTTPS checkout URL in `awaiting_payment`. A
`confirmed` response includes a non-empty `bookings` array. Each booking
record carries `id`, `start_at`, `address`, `items`, `total_paise`, and `status`.
Items add a `name` to `service_id`, `minutes`, and `quantity`. Booking
statuses are `confirmed`, `completed`, and `cancelled`.

## Provider boundaries

- Use Supabase for the shared data and phone account layer. Let the shared
  gateway start and verify an OTP with Supabase Auth and Twilio, and forward
  a normalized session to the app. The app stores tokens in the device
  Keychain and scopes them to the configured gateway. Validate issuer,
  audience, expiry, account identity, and ownership on every private route.
  [Supabase phone login](https://supabase.com/docs/guides/auth/phone-login?showSmsProvider=Twilio)
- Razorpay hosts checkout. The shared gateway creates a Standard Payment Link
  with `POST /v1/payment_links`, sets the quoted amount in paise and currency
  to INR, sets `accept_partial` to false, and links the Razorpay payment-link
  ID and unique reference to the gateway checkout. Return Razorpay’s
  `short_url` as `checkout_url`. Use Razorpay test credentials on staging and
  a separate live merchant configuration. Keep the key secret and webhook
  secret on the gateway. Before returning `confirmed`, verify Razorpay’s
  webhook, deduplicate the event, and reconcile the link, payment capture,
  amount, and currency against the checkout. A browser redirect only
  triggers a status refresh. [Create a Standard Payment Link](https://razorpay.com/docs/api/payments/payment-links/create-standard) · [Payment Link webhook events](https://razorpay.com/docs/webhooks/payment-links)
- SendGrid can send receipts and Twilio can send reminders from gateway events.
  Keep the credentials and template IDs server-side and deduplicate events.
  [Twilio SendGrid transactional email](https://www.twilio.com/docs/sendgrid/for-developers/sending-email/getting-started-with-transactional-emails)
- Keep address search, routing, and ETA provider selection behind the gateway.
  Start with Google Places and Google Routes or use Mapbox Directions. HERE,
  OSRM, and Valhalla can return the same route shape if the gateway gains
  adapters. Professional coordinates must come from actual, consented updates
  by the provider or worker app and be scoped to an active booking. An ETA
  service alone cannot provide tracking. [Google Places](https://developers.google.com/maps/documentation/places/web-service/text-search) · [Google Routes](https://developers.google.com/maps/documentation/routes/quick-reference) · [Mapbox Directions](https://docs.mapbox.com/api/navigation/directions/)

The current in-app map is MapKit. Return only place and route data that can be
shown on that renderer and supply any required attribution. Google Places and
Google Routes have map and attribution requirements. Use a matching Google
renderer before sending Google map results to the app. Wallet top-ups, gift
redemption, account deletion and live support chat still need gateway
contracts before they can be enabled. Use the booking checkout contract for
payment testing.

## Verification and handoff

Run `tests/run-gateway-contract.sh` on macOS. It exercises the Swift client
with a URLProtocol fixture and temporary Keychain credentials. It makes no
network calls to a shared backend or payment provider.

For a production release, supply a staging gateway that implements the
contract. Verify SMS and token refresh, address search, an approved checkout,
server-side confirmation, account isolation, booking history, cancellation
and refund handling, and a real tracking update before enabling those live
services.
