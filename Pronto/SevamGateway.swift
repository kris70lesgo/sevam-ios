import Foundation
import Security

/// A malformed gateway setting must never enable mock bookings.
enum SevamGatewayConfiguration {
    case demo
    case live(SevamGateway)
    case invalid

    private static let configured = resolve(environment: ProcessInfo.processInfo.environment,
                                            info: Bundle.main.infoDictionary ?? [:])

    static func current() -> Self { configured }

    static func resolve(environment: [String: String], info: [String: Any]) -> Self {
        func setting(_ name: String) -> String {
            #if DEBUG
            if let value = environment[name] {
                return value.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            #endif
            return (info[name] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let rawURL = setting("SEVAM_GATEWAY_URL")
        let required = setting("SEVAM_GATEWAY_REQUIRED").uppercased() == "YES"
        guard !rawURL.isEmpty else { return required ? .invalid : .demo }
        let checkoutEnvironment = setting("SEVAM_CHECKOUT_ENVIRONMENT")
        let configuredHosts = setting("SEVAM_CHECKOUT_HOSTS")
        let hosts = configuredHosts.split(separator: ",").map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        guard let url = SevamGateway.httpsURL(rawURL, permitsQuery: false),
              let paymentEnvironment = SevamGateway.PaymentEnvironment(rawValue:
                checkoutEnvironment.isEmpty ? "disabled" : checkoutEnvironment),
              configuredHosts.isEmpty || !hosts.isEmpty,
              paymentEnvironment != .live || !hosts.isEmpty,
              hosts.allSatisfy(SevamGateway.validCheckoutHost) else { return .invalid }
        return .live(SevamGateway(baseURL: url, paymentEnvironment: paymentEnvironment,
                                  checkoutHosts: Set(hosts)))
    }
}

actor SevamGateway {
    enum PaymentEnvironment: String {
        case disabled, test, live
    }

    enum Failure: LocalizedError, Equatable {
        case invalidRequest
        case paymentsUnavailable
        case signInRequired
        case rejected(Int)
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .invalidRequest: "Check the details and try again."
            case .paymentsUnavailable: "Payment is unavailable for this build."
            case .signInRequired: "Sign in with your mobile number to continue."
            case .rejected(429): "Too many attempts. Please wait and try again."
            case .rejected(409): "This request conflicts with an existing booking or availability change."
            case .rejected(422): "These details could not be accepted. Please check them and try again."
            case .rejected: "Sevam couldn't complete this request. Please try again."
            case .invalidResponse: "Sevam received an unexpected response. Please try again."
            }
        }
    }

    struct CheckoutRequest: Encodable {
        enum Mode: String, Encodable { case instant, scheduled, recurring }

        let clientRequestID: String
        let mode: Mode
        let startsAt: [String]
        let address: String
        let items: [ProntoLocalAPI.BookingItem]
        let passRequested: Bool
        let verifiedRequested: Bool
        let tipPaise: Int
        let couponCode: String?

        init(clientRequestID: String, mode: Mode, startsAt: [String], address: String,
             items: [ProntoLocalAPI.BookingItem], passRequested: Bool, verifiedRequested: Bool,
             tipPaise: Int, couponCode: String? = nil) {
            self.clientRequestID = clientRequestID
            self.mode = mode
            self.startsAt = startsAt
            self.address = address
            self.items = items
            self.passRequested = passRequested
            self.verifiedRequested = verifiedRequested
            self.tipPaise = tipPaise
            self.couponCode = couponCode
        }

        enum CodingKeys: String, CodingKey {
            case clientRequestID = "client_request_id"
            case mode, address, items
            case startsAt = "starts_at"
            case passRequested = "pass_requested"
            case verifiedRequested = "verified_requested"
            case tipPaise = "tip_paise"
            case couponCode = "coupon_code"
        }
    }

    struct Booking: Decodable, Identifiable {
        enum Status: String, Decodable { case confirmed, cancelled, completed }

        struct Item: Decodable {
            let serviceID: Int
            let name: String
            let minutes: Int
            let quantity: Int

            enum CodingKeys: String, CodingKey {
                case serviceID = "service_id"
                case name, minutes, quantity
            }
        }

        let id: String
        let startAt: Date
        let address: String
        let items: [Item]
        let totalPaise: Int
        let status: Status

        enum CodingKeys: String, CodingKey {
            case id, address, items, status
            case startAt = "start_at"
            case totalPaise = "total_paise"
        }
    }

    struct Checkout: Decodable, Identifiable {
        enum Status: String, Decodable {
            case awaitingPayment = "awaiting_payment"
            case processing, confirmed, failed, expired, cancelled
        }

        let id: String
        let status: Status
        let checkoutURL: URL?
        let totalPaise: Int
        let bookings: [Booking]?

        enum CodingKeys: String, CodingKey {
            case id, status, bookings
            case checkoutURL = "checkout_url"
            case totalPaise = "total_paise"
        }
    }

    struct Coordinate: Codable, Equatable {
        let latitude: Double
        let longitude: Double

        fileprivate var isValid: Bool {
            latitude.isFinite && longitude.isFinite &&
                (-90...90).contains(latitude) && (-180...180).contains(longitude)
        }
    }

    struct Place: Decodable, Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let coordinate: Coordinate
    }

    struct Tracking: Decodable {
        let status: String
        let updatedAt: Date
        let professionalLocation: Coordinate?
        let route: [Coordinate]
        let etaSeconds: Int?

        enum CodingKeys: String, CodingKey {
            case status, route
            case updatedAt = "updated_at"
            case professionalLocation = "professional_location"
            case etaSeconds = "eta_seconds"
        }
    }

    private struct PhoneBody: Encodable { let phone: String }
    private struct OTPBody: Encodable { let phone: String; let code: String }
    private struct RefreshBody: Encodable {
        let refreshToken: String
        enum CodingKeys: String, CodingKey { case refreshToken = "refresh_token" }
    }

    private struct Session: Codable {
        let accessToken: String
        let refreshToken: String
        let expiresAt: Date

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresAt = "expires_at"
        }

        var validTokens: Bool {
            func usable(_ value: String) -> Bool {
                !value.isEmpty && value.utf8.count <= 16384 &&
                    value.utf8.allSatisfy { (33...126).contains($0) }
            }
            return usable(accessToken) && usable(refreshToken)
        }
    }

    private struct SessionKeychain: Sendable {
        let account: String

        private var query: [String: Any] {
            [kSecClass as String: kSecClassGenericPassword,
             kSecAttrService as String: "com.sevam.gateway.session",
             kSecAttrAccount as String: account,
             kSecAttrSynchronizable as String: false]
        }

        func read() -> Session? {
            var lookup = query
            lookup[kSecReturnData as String] = true
            lookup[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: CFTypeRef?
            guard SecItemCopyMatching(lookup as CFDictionary, &result) == errSecSuccess,
                  let data = result as? Data else { return nil }
            return try? JSONDecoder().decode(Session.self, from: data)
        }

        func write(_ session: Session) throws {
            let data = try JSONEncoder().encode(session)
            let values = [kSecValueData as String: data]
            let result = SecItemUpdate(query as CFDictionary, values as CFDictionary)
            if result == errSecSuccess { return }
            guard result == errSecItemNotFound else { throw Failure.invalidResponse }
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(insert as CFDictionary, nil) == errSecSuccess else { throw Failure.invalidResponse }
        }

        func clear() { SecItemDelete(query as CFDictionary) }
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    private let baseURL: URL
    private nonisolated let checkoutHosts: Set<String>
    private let http: URLSession
    private nonisolated let keychain: SessionKeychain
    private var epoch = 0
    private var refreshTask: Task<Session, Error>?

    init(baseURL: URL, paymentEnvironment: PaymentEnvironment, checkoutHosts: Set<String> = [],
         sessionConfiguration: URLSessionConfiguration = .ephemeral) {
        self.baseURL = baseURL
        switch paymentEnvironment {
        case .disabled: self.checkoutHosts = []
        case .test: self.checkoutHosts = checkoutHosts.isEmpty ? ["rzp.io"] : checkoutHosts
        case .live: self.checkoutHosts = checkoutHosts
        }
        self.keychain = SessionKeychain(account: baseURL.absoluteString)
        sessionConfiguration.httpShouldSetCookies = false
        sessionConfiguration.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.http = URLSession(configuration: sessionConfiguration, delegate: NoRedirects(), delegateQueue: nil)
    }

    deinit { http.invalidateAndCancel() }

    nonisolated var paymentsEnabled: Bool { !checkoutHosts.isEmpty }

    nonisolated var hasSession: Bool { keychain.read()?.validTokens == true }

    func signOut() {
        epoch += 1
        refreshTask?.cancel()
        refreshTask = nil
        keychain.clear()
    }

    func catalog() async throws -> [ProntoLocalAPI.Service] {
        let services: [ProntoLocalAPI.Service] = try await get(["services"])
        guard Set(services.map(\.id)).count == services.count,
              services.allSatisfy({ $0.id >= 0 && !$0.name.isEmpty && !$0.durations.isEmpty &&
                  Set($0.durations.map(\.minutes)).count == $0.durations.count &&
                  $0.durations.allSatisfy { $0.minutes > 0 && $0.price > 0 } })
        else { throw Failure.invalidResponse }
        return services
    }

    func availability(date: String, durationMinutes: Int) async throws -> ProntoLocalAPI.Availability {
        let query = [URLQueryItem(name: "date", value: date),
                     URLQueryItem(name: "duration_minutes", value: String(durationMinutes))]
        let result: ProntoLocalAPI.Availability = try await get(["availability"], query: query)
        guard result.date == date, result.durationMinutes == durationMinutes,
              result.timezone == "Asia/Kolkata", result.starts.allSatisfy({ Self.date($0) != nil })
        else { throw Failure.invalidResponse }
        return result
    }

    func requestPhoneCode(phone: String) async throws {
        guard Self.validPhone(phone) else { throw Failure.invalidRequest }
        _ = try await send(postRequest(["auth", "otp"], body: PhoneBody(phone: phone)))
    }

    func verifyPhoneCode(phone: String, code: String) async throws {
        guard Self.validPhone(phone), (4...8).contains(code.utf8.count),
              code.utf8.allSatisfy({ (48...57).contains($0) }) else { throw Failure.invalidRequest }
        let currentEpoch = epoch
        let session: Session = try decode(await send(postRequest(["auth", "verify"], body: OTPBody(phone: phone, code: code))))
        guard currentEpoch == epoch else { throw Failure.signInRequired }
        try save(session)
        epoch += 1
        refreshTask?.cancel()
        refreshTask = nil
    }

    func createCheckout(_ checkout: CheckoutRequest) async throws -> Checkout {
        guard paymentsEnabled else { throw Failure.paymentsUnavailable }
        let scheduleIsValid: Bool
        switch checkout.mode {
        case .instant: scheduleIsValid = checkout.startsAt.isEmpty
        case .scheduled: scheduleIsValid = checkout.startsAt.count == 1
        case .recurring: scheduleIsValid = !checkout.startsAt.isEmpty
        }
        guard Self.validID(checkout.clientRequestID), !checkout.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !checkout.items.isEmpty, checkout.items.allSatisfy({ $0.serviceID >= 0 && $0.minutes > 0 && $0.quantity > 0 }),
              checkout.tipPaise >= 0, scheduleIsValid, checkout.startsAt.allSatisfy({ Self.date($0) != nil })
        else { throw Failure.invalidRequest }
        var request = try postRequest(["checkouts"], body: checkout)
        request.setValue(checkout.clientRequestID, forHTTPHeaderField: "Idempotency-Key")
        return try validateCheckout(decode(await authenticated(request)))
    }

    func checkoutStatus(id: String) async throws -> Checkout {
        guard Self.validID(id) else { throw Failure.invalidRequest }
        let checkout = try validateCheckout(await get(["checkouts", id], secure: true))
        guard checkout.id == id else { throw Failure.invalidResponse }
        return checkout
    }

    func bookings() async throws -> [Booking] {
        let bookings: [Booking] = try await get(["bookings"], secure: true)
        try validateBookings(bookings)
        return bookings
    }

    func cancelBooking(id: String) async throws -> Booking {
        guard Self.validID(id) else { throw Failure.invalidRequest }
        var request = try endpoint(["bookings", id, "cancel"])
        request.httpMethod = "POST"
        let booking: Booking = try decode(await authenticated(request))
        try validateBookings([booking])
        guard booking.id == id, booking.status == .cancelled else { throw Failure.invalidResponse }
        return booking
    }

    func searchPlaces(query: String) async throws -> [Place] {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
        let results: [Place] = try await get(["places", "search"], query: [.init(name: "q", value: query)])
        guard Set(results.map(\.id)).count == results.count,
              results.allSatisfy({ !$0.id.isEmpty && !$0.title.isEmpty && $0.coordinate.isValid })
        else { throw Failure.invalidResponse }
        return results
    }

    func tracking(bookingID: String) async throws -> Tracking {
        guard Self.validID(bookingID) else { throw Failure.invalidRequest }
        let tracking: Tracking = try await get(["bookings", bookingID, "tracking"], secure: true)
        guard tracking.professionalLocation?.isValid != false,
              tracking.route.allSatisfy(\.isValid),
              tracking.etaSeconds.map({ $0 >= 0 }) != false else { throw Failure.invalidResponse }
        return tracking
    }

    private func validateCheckout(_ checkout: Checkout) throws -> Checkout {
        guard Self.validID(checkout.id), checkout.totalPaise >= 0 else { throw Failure.invalidResponse }
        if let checkoutURL = checkout.checkoutURL {
            guard let validated = Self.httpsURL(checkoutURL.absoluteString),
                  let host = validated.host?.lowercased(), checkoutHosts.contains(host),
                  validated.port == nil || validated.port == 443 else { throw Failure.invalidResponse }
        }
        if checkout.status == .awaitingPayment, checkout.checkoutURL == nil {
            throw Failure.invalidResponse
        }
        if checkout.status == .confirmed {
            guard let bookings = checkout.bookings, !bookings.isEmpty else { throw Failure.invalidResponse }
            try validateBookings(bookings)
        }
        return checkout
    }

    private func validateBookings(_ bookings: [Booking]) throws {
        guard Set(bookings.map(\.id)).count == bookings.count,
              bookings.allSatisfy({ booking in
                  Self.validID(booking.id) && booking.totalPaise >= 0 && !booking.address.isEmpty &&
                  !booking.items.isEmpty && booking.items.allSatisfy {
                    $0.serviceID >= 0 && !$0.name.isEmpty && $0.minutes > 0 && $0.quantity > 0
                  }
              }) else { throw Failure.invalidResponse }
    }

    private func endpoint(_ path: [String], query: [URLQueryItem] = []) throws -> URLRequest {
        guard let base = Self.httpsURL(baseURL.absoluteString, permitsQuery: false) else { throw Failure.invalidRequest }
        let url = path.reduce(base.appendingPathComponent("v1")) { $0.appendingPathComponent($1) }
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw Failure.invalidRequest
        }
        if !query.isEmpty { components.queryItems = query }
        guard let target = components.url else { throw Failure.invalidRequest }
        var request = URLRequest(url: target, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private func postRequest<Body: Encodable>(_ path: [String], body: Body) throws -> URLRequest {
        var request = try endpoint(path)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return request
    }

    private func get<Value: Decodable>(_ path: [String], query: [URLQueryItem] = [], secure: Bool = false) async throws -> Value {
        let request = try endpoint(path, query: query)
        let data = try await (secure ? authenticated(request) : send(request))
        return try decode(data)
    }

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await http.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw Failure.invalidResponse }
        guard (200..<300).contains(status) else { throw Failure.rejected(status) }
        return data
    }

    private func authenticated(_ request: URLRequest) async throws -> Data {
        let currentEpoch = epoch
        let token = try await validSession().accessToken
        guard epoch == currentEpoch else { throw Failure.signInRequired }
        var authenticatedRequest = request
        authenticatedRequest.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        do {
            let data = try await send(authenticatedRequest)
            guard epoch == currentEpoch else { throw Failure.signInRequired }
            return data
        } catch Failure.rejected(401) {
            if epoch == currentEpoch, keychain.read()?.accessToken == token { signOut() }
            throw Failure.signInRequired
        }
    }

    private func validSession() async throws -> Session {
        guard let previous = keychain.read(), previous.validTokens else { throw Failure.signInRequired }
        if previous.expiresAt.timeIntervalSinceNow > 45 { return previous }
        let currentEpoch = epoch
        if let refreshTask {
            let refreshed = try await refreshTask.value
            guard epoch == currentEpoch else { throw Failure.signInRequired }
            return refreshed
        }
        let task = Task<Session, Error> {
            let request = try postRequest(["auth", "refresh"], body: RefreshBody(refreshToken: previous.refreshToken))
            let session: Session = try decode(await send(request))
            guard epoch == currentEpoch else { throw Failure.signInRequired }
            try save(session)
            return session
        }
        refreshTask = task
        do {
            let refreshed = try await task.value
            if epoch == currentEpoch { refreshTask = nil }
            return refreshed
        } catch {
            if epoch == currentEpoch {
                refreshTask = nil
                if let failure = error as? Failure, failure == .rejected(401) || failure == .rejected(400) {
                    signOut()
                    throw Failure.signInRequired
                }
            }
            throw error
        }
    }

    private func save(_ session: Session) throws {
        guard session.validTokens, session.expiresAt > .now else { throw Failure.invalidResponse }
        try keychain.write(session)
    }

    private func decode<Value: Decodable>(_ data: Data) throws -> Value {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let value = try decoder.singleValueContainer().decode(String.self)
            guard let date = Self.date(value) else { throw Failure.invalidResponse }
            return date
        }
        do { return try decoder.decode(Value.self, from: data) }
        catch { throw Failure.invalidResponse }
    }

    private static func date(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: value) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value)
    }

    private static func validPhone(_ value: String) -> Bool {
        guard value.first == "+" else { return false }
        let digits = value.utf8.dropFirst()
        return (8...15).contains(digits.count) && digits.first != 48 &&
            digits.allSatisfy { (48...57).contains($0) }
    }

    private static func validID(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 128 && value.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95
        }
    }

    fileprivate static func validCheckoutHost(_ host: String) -> Bool {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        return host.contains(".") && !host.hasSuffix(".") && components.url?.host == host &&
            host.utf8.allSatisfy { (48...57).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 46 }
    }

    fileprivate static func httpsURL(_ value: String, permitsQuery: Bool = true) -> URL? {
        guard let components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty, components.user == nil, components.password == nil,
              components.fragment == nil, permitsQuery || components.query == nil else { return nil }
        return components.url
    }
}
