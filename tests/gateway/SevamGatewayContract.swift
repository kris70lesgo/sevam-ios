import Foundation

private final class StubGateway: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, url.host?.hasSuffix(".gateway.invalid") == true else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        let now = ISO8601DateFormatter().string(from: Date().addingTimeInterval(1200))
        let booking = """
        {"id":"booking_1","start_at":"2030-01-21T09:30:00+05:30","address":"Example address",
        "items":[{"service_id":1,"name":"Hourly Service","minutes":30,"quantity":1}],
        "total_paise":5900,"status":"confirmed"}
        """
        func respond(_ status: Int, _ json: String = "") {
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            if !json.isEmpty { client?.urlProtocol(self, didLoad: Data(json.utf8)) }
            client?.urlProtocolDidFinishLoading(self)
        }

        let protected = url.path.contains("/bookings") || url.path.contains("/checkouts")
        if protected && request.value(forHTTPHeaderField: "Authorization") != "Bearer fixture-access-token" {
            respond(401)
            return
        }
        switch (request.httpMethod ?? "GET", url.path) {
        case ("GET", "/edge/v1/services"):
            respond(200, #"[{"id":1,"name":"Hourly Service","durations":[{"minutes":30,"price_inr":59}]}]"#)
        case ("GET", "/edge/v1/availability"):
            guard URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(.init(name: "duration_minutes", value: "30")) == true else {
                respond(400)
                return
            }
            respond(200, #"{"date":"2030-01-21","duration_minutes":30,"timezone":"Asia/Kolkata","starts":["2030-01-21T09:30:00+05:30"]}"#)
        case ("GET", "/edge/v1/places/search"):
            guard URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "Example Street & Park" else {
                respond(400)
                return
            }
            respond(200, #"[{"id":"place_1","title":"Example Street","subtitle":"Gurugram","coordinate":{"latitude":28.45,"longitude":77.02}}]"#)
        case ("POST", "/edge/v1/auth/otp"):
            respond(204)
        case ("POST", "/edge/v1/auth/verify"):
            respond(200, """
            {"access_token":"fixture-access-token","refresh_token":"fixture-refresh-token","expires_at":"\(now)"}
            """)
        case ("POST", "/edge/v1/checkouts"):
            switch request.value(forHTTPHeaderField: "Idempotency-Key") {
            case "test-request":
                respond(201, #"{"id":"checkout_1","status":"awaiting_payment","checkout_url":"https://rzp.io/i/fixture","total_paise":5900}"#)
            case "unsafe-host":
                respond(201, #"{"id":"checkout_2","status":"awaiting_payment","checkout_url":"https://rzp.io.gateway.invalid/i/fixture","total_paise":5900}"#)
            default: respond(400)
            }
        case ("GET", "/edge/v1/checkouts/checkout_1"):
            respond(200, """
            {"id":"checkout_1","status":"confirmed","total_paise":5900,"bookings":[\(booking)]}
            """)
        case ("GET", "/edge/v1/bookings"):
            respond(200, "[\(booking)]")
        case ("POST", "/edge/v1/bookings/booking_1/cancel"):
            respond(200, booking.replacingOccurrences(of: "\"confirmed\"", with: "\"cancelled\""))
        case ("GET", "/edge/v1/bookings/booking_1/tracking"):
            respond(200, """
            {"status":"en_route","updated_at":"\(now)","professional_location":{"latitude":28.45,"longitude":77.02},
            "route":[{"latitude":28.45,"longitude":77.02}],"eta_seconds":300}
            """)
        default:
            respond(404)
        }
    }

    override func stopLoading() {}
}

@main
struct GatewayContractTest {
    static func main() async throws {
        func require(_ value: Bool, _ explanation: String) throws {
            if !value { throw NSError(domain: explanation, code: 1) }
        }
        if case .demo = SevamGatewayConfiguration.resolve(environment: [:], info: [:]) {} else {
            throw NSError(domain: "Empty configuration must be demo", code: 1)
        }
        for invalid: [String: String] in [
            ["SEVAM_GATEWAY_REQUIRED":"YES"],
            ["SEVAM_GATEWAY_URL":"http://gateway.invalid"],
            ["SEVAM_GATEWAY_URL":"https://gateway.invalid#fragment"],
            ["SEVAM_GATEWAY_URL":"https://gateway.invalid","SEVAM_CHECKOUT_HOSTS":"*.gateway.invalid"],
            ["SEVAM_GATEWAY_URL":"https://gateway.invalid","SEVAM_CHECKOUT_ENVIRONMENT":"staging"],
            ["SEVAM_GATEWAY_URL":"https://gateway.invalid","SEVAM_CHECKOUT_ENVIRONMENT":"live"]
        ] {
            if case .invalid = SevamGatewayConfiguration.resolve(environment: [:], info: invalid) {} else {
                throw NSError(domain: "Invalid gateway configuration must fail closed", code: 1)
            }
        }

        if case let .live(configured) = SevamGatewayConfiguration.resolve(environment: [:], info: [
            "SEVAM_GATEWAY_URL": "https://gateway.invalid",
            "SEVAM_CHECKOUT_ENVIRONMENT": "live",
            "SEVAM_CHECKOUT_HOSTS": "rzp.io",
        ]) {
            try require(configured.paymentsEnabled, "Explicit Razorpay live host should enable checkout")
        } else {
            throw NSError(domain: "Razorpay configuration was not accepted", code: 1)
        }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubGateway.self]
        let gateway = SevamGateway(baseURL: URL(string: "https://\(UUID().uuidString.lowercased()).gateway.invalid/edge")!,
                                   paymentEnvironment: .test, sessionConfiguration: config)
        let baseURL = URL(string: "https://disabled.gateway.invalid/edge")!
        let readOnly = SevamGateway(baseURL: baseURL, paymentEnvironment: .disabled, sessionConfiguration: config)
        try require(!readOnly.paymentsEnabled && gateway.paymentsEnabled, "Payment opt-in was not enforced")
        let places = try await gateway.searchPlaces(query: "Example Street & Park")
        try require(places.first?.coordinate.latitude == 28.45, "Places mapping failed")
        let services = try await gateway.catalog()
        try require(services.first?.durations.first?.price == 59, "Catalog failed")
        let availability = try await gateway.availability(date: "2030-01-21", durationMinutes: 30)
        try require(availability.starts.count == 1 &&
                    ProntoScheduleCalendar.slotLabel("2030-01-21T09:30:00.123+05:30")?.label == "9:30 am",
                    "Availability timestamp failed")
        do {
            _ = try await gateway.bookings()
            throw NSError(domain: "Signed-out user bypassed auth", code: 1)
        } catch SevamGateway.Failure.signInRequired {}
        try await gateway.requestPhoneCode(phone: "+919876543210")
        try await gateway.verifyPhoneCode(phone: "+919876543210", code: "123456")
        defer { Task { await gateway.signOut() } }
        try require(gateway.hasSession, "Verified session was not stored")
        let request = SevamGateway.CheckoutRequest(clientRequestID: "test-request", mode: .scheduled,
            startsAt: ["2030-01-21T09:30:00+05:30"], address: "Example address",
            items: [.init(serviceID: 1, minutes: 30, quantity: 1)], passRequested: false,
            verifiedRequested: false, tipPaise: 0)
        do {
            _ = try await readOnly.createCheckout(request)
            throw NSError(domain: "Disabled payments accepted checkout", code: 1)
        } catch SevamGateway.Failure.paymentsUnavailable {}
        let instant = SevamGateway.CheckoutRequest(clientRequestID: request.clientRequestID, mode: .instant,
            startsAt: [], address: request.address, items: request.items,
            passRequested: false, verifiedRequested: false, tipPaise: 0)
        let instantCheckout = try await gateway.createCheckout(instant)
        try require(instantCheckout.status == .awaitingPayment, "Instant checkout failed")
        let checkout = try await gateway.createCheckout(request)
        try require(checkout.status == .awaitingPayment && checkout.checkoutURL?.host == "rzp.io",
                    "Unexpected checkout result")
        let unsafe = SevamGateway.CheckoutRequest(clientRequestID: "unsafe-host", mode: .scheduled,
            startsAt: request.startsAt, address: request.address, items: request.items,
            passRequested: false, verifiedRequested: false, tipPaise: 0)
        do {
            _ = try await gateway.createCheckout(unsafe)
            throw NSError(domain: "Unexpected checkout host was accepted", code: 1)
        } catch SevamGateway.Failure.invalidResponse {}
        let confirmed = try await gateway.checkoutStatus(id: checkout.id)
        try require(confirmed.status == .confirmed && confirmed.bookings?.first?.id == "booking_1",
                    "Server confirmation failed")
        let bookings = try await gateway.bookings()
        try require(bookings.count == 1 && bookings.first?.status == .confirmed, "Booking history failed")
        let track = try await gateway.tracking(bookingID: "booking_1")
        try require(track.etaSeconds == 300 && track.route.count == 1, "Tracking contract failed")
        let cancelled = try await gateway.cancelBooking(id: "booking_1")
        try require(cancelled.status == .cancelled, "Cancellation failed")
        await gateway.signOut()
        try require(!gateway.hasSession, "Sign-out did not clear the session")
        print("Gateway configuration and mocked catalog, availability, places, OTP, hosted checkout, verified confirmation, bookings, tracking, and cancellation passed.")
    }
}
