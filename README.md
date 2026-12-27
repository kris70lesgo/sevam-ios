# Sevam for iOS

Sevam is a native SwiftUI home-services demo based on the observed Pronto iOS workflows.

## Screenshots

| Home and catalog | Deep Clean Bathroom | Schedule for later |
| :---: | :---: | :---: |
| [![Sevam Home showing service shortcuts and catalog](docs/screenshots/home.png)](docs/screenshots/home.png) | [![Deep Clean Bathroom duration and pricing options](docs/screenshots/bathroom.png)](docs/screenshots/bathroom.png) | [![Schedule a visit by day and time](docs/screenshots/schedule.png)](docs/screenshots/schedule.png) |

Captured on the iPhone 18 Pro simulator using demo data. Select a screenshot to view it at full resolution.

## Included screens

- Home hero, a 21 service catalog, empty initial cart, and 90 minute Shaadi Shine Bundle duration controls
- Service detail, duration, date and time selection, and availability messaging
- Cart with scheduled service card, duration control, coupon, tip, contact, service scope, and fixed checkout action
- Recurring visit date range, count, per-visit assignment note, and total
- Bookings and the embedded Sevam Support chat, Sevam Money top-up and balance help, profile, Help & Support topics and FAQ accordions, saved address, coupon, service scope, and Sevam Pass screens
- Device-local demo checkout after saving an address, with persistent booking details and cancellation. This flow takes no payment and dispatches no professional.

## Run

The Debug simulator can test the Rust API using fictional bookings. Run
`tests/run-local-backend-ui.sh` to exercise booking history, daily visits and
individual cancellation against a temporary loopback server. Run
`tests/run-cart-backend-ui.sh` to verify the regular scheduled checkout and
cancellation against Rust. Both scripts check the final server state. The
regular cart can opt into local checkout with `PRONTO_CART_BACKEND=1` and a
loopback `PRONTO_API_BASE_URL`. See [local backend setup](backend/README.md).

Open `ProntoClone.xcodeproj` in Xcode and run the `ProntoClone` scheme on an iOS 17 or newer simulator. The app bundle identifier is `com.example.ProntoClone`.

For a physical iPhone, select your own team under Signing & Capabilities,
choose a unique bundle identifier for your development account, and run
from Xcode. Development builds need a valid provisioning profile. When it
expires, rebuild and install an update using the same team and identifier
to retain local app data.

The app uses local sample data. An opt-in Debug workflow connects to the local
Rust API for catalog, availability and fictional booking tests. See
[backend setup](backend/README.md). Sevam uses a wordmark app icon and blue
variants of selected brand artwork. Private reference captures are excluded from this repository. Run `scripts/rebrand-sevam-assets.py` with Pillow, NumPy, OpenCV and FFmpeg
to regenerate those variants. Three-hour scheduling is supported. Some offscreen
duration prices still need confirmation against the original.

## Shared gateway

Set the public gateway URL and checkout settings in
`Config/Sevam.local.xcconfig` or in the build settings. See the
[shared gateway contract](GATEWAY_INTEGRATION.md) for endpoint schemas, provider
boundaries, and the command that runs the client contract tests. The demo
remains available without a gateway URL.

## Phone verification

If phone sign-in is added, Supabase Auth with Twilio Verify is one option
for SMS delivery. The provider choice and hosted setup are still undecided. Keep Twilio credentials in Supabase Auth, and use a fixed test
number and code in development so simulator runs send no SMS. A live test
requires this app's Supabase project and a configured Twilio Verify service.
[Supabase phone sign-in](https://supabase.com/docs/guides/auth/phone-login?showSmsProvider=Twilio)
[Supabase Auth testing](https://supabase.com/docs/guides/auth/testing-auth-flows)
