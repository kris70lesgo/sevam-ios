import Foundation

/// A device-local receipt for exercising the booking flow without a payment or dispatch provider.
struct ProntoDemoBooking: Codable, Identifiable, Equatable {
    struct Item: Codable, Equatable {
        let serviceID: Int
        let name: String
        let minutes: Int
        let quantity: Int

        var displayName: String {
            serviceID == 20 ? "Sevam Verified" : name
        }
    }

    enum Status: String, Codable {
        case scheduled, cancelled
    }

    let id: UUID
    let startsAt: Date
    let address: String
    let items: [Item]
    let totalPaise: Int
    let visits: Int
    let recurrence: String?
    let includesPass: Bool
    let verifiedUpgrade: Bool
    var status: Status = .scheduled
    var recurrenceDates: [Date]? = nil
    var localBackendID: UInt64? = nil
    var localBackendRequestID: String? = nil

    func isUpcoming(at date: Date = .now) -> Bool {
        status == .scheduled && (recurrenceDates?.contains(where: { $0 >= date }) ?? (startsAt >= date))
    }

    static func scheduledDate(day: String, time: String, now: Date = .now) -> Date? {
        guard let date = ProntoScheduleCalendar.dateString(for: day, from: now) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = ProntoScheduleCalendar.india
        formatter.timeZone = ProntoScheduleCalendar.india.timeZone
        formatter.dateFormat = "yyyy-MM-dd h:mm a"
        formatter.isLenient = false
        guard let result = formatter.date(from: "\(date) \(time)"), result > now else { return nil }
        return result
    }
}

/// Calendar used by the service area, independent of the phone's time zone.
enum ProntoScheduleCalendar {
    static let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    static func weekdayName(for date: Date) -> String {
        weekdays[india.component(.weekday, from: date) - 1]
    }

    /// The start is the first day of the booking window and supplies the time of day.
    static func recurringDates(start: Date, durationDays: Int, frequency: String, weekdays selected: Set<String>) -> [Date] {
        guard (1...365).contains(durationDays), ["Daily", "Weekly", "Custom"].contains(frequency) else { return [] }
        return (0..<durationDays).compactMap { offset in
            guard let date = india.date(byAdding: .day, value: offset, to: start) else { return nil }
            switch frequency {
            case "Daily": return date
            case "Weekly": return offset.isMultiple(of: 7) ? date : nil
            default: return selected.contains(weekdayName(for: date)) ? date : nil
            }
        }
    }

    static func nextRecurringStart(from now: Date = .now) -> Date {
        let tomorrow = india.date(byAdding: .day, value: 1, to: now) ?? now
        return india.date(bySettingHour: 10, minute: 30, second: 0, of: tomorrow) ?? tomorrow
    }

    static let india: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return calendar
    }()

    static func dayLabels(from date: Date = .now, calendar: Calendar = india) -> [String] {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_IN")
        formatter.dateFormat = "EEEE"
        let weekdays = (2...6).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: date).map(formatter.string(from:))
        }
        return ["Today", "Tomorrow"] + weekdays
    }

    static func dateString(for label: String, from date: Date = .now) -> String? {
        guard let offset = dayLabels(from: date).firstIndex(of: label),
              let selected = india.date(byAdding: .day, value: offset, to: date) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = india
        formatter.timeZone = india.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: selected)
    }

    static func slotLabel(_ timestamp: String) -> (period: String, label: String)? {
        let timestampFormatter = ISO8601DateFormatter()
        let parsed = timestampFormatter.date(from: timestamp)
        timestampFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = parsed ?? timestampFormatter.date(from: timestamp) else { return nil }
        let hour = india.component(.hour, from: date)
        let period = hour < 12 ? "Morning" : hour < 18 ? "Afternoon" : "Evening"
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = india.timeZone
        formatter.dateFormat = "h:mm a"
        return (period, formatter.string(from: date).lowercased())
    }

    /// Offline examples for the cart picker. Live capacity is supplied by a booking provider.
    static func cartSlots(dayOffset: Int, period: String, from now: Date = .now) -> [String] {
        guard (0...6).contains(dayOffset),
              let day = india.date(byAdding: .day, value: dayOffset, to: now) else { return [] }
        let minutes: [Int]
        switch period {
        case "Morning": minutes = dayOffset == 1 ? [630] : [420, 450, 480, 630]
        case "Afternoon": minutes = dayOffset == 0 ? [840, 870, 900, 930, 960] : [750]
        default: minutes = []
        }
        let start = india.startOfDay(for: day)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = india.timeZone
        formatter.dateFormat = "h:mm a"
        return minutes.compactMap { minute in
            guard let date = india.date(byAdding: .minute, value: minute, to: start),
                  date >= now.addingTimeInterval(30 * 60) else { return nil }
            return formatter.string(from: date).lowercased()
        }
    }
}

/// Optional development API. No requests are made without an explicit endpoint.
struct ProntoLocalAPI {
    struct BookingItem: Codable, Equatable {
        let serviceID: Int
        let minutes: Int
        let quantity: Int

        enum CodingKeys: String, CodingKey {
            case serviceID = "service_id"
            case minutes, quantity
        }
    }

    struct BookingRequest: Codable, Equatable {
        let clientRequestID: String
        let startAt: String
        let address: String
        let items: [BookingItem]

        enum CodingKeys: String, CodingKey {
            case clientRequestID = "client_request_id"
            case startAt = "start_at"
            case address, items
        }
    }

    struct BookingSeriesRequest: Encodable, Equatable {
        let clientRequestID: String
        let startsAt: [String]
        let address: String
        let items: [BookingItem]

        enum CodingKeys: String, CodingKey {
            case clientRequestID = "client_request_id"
            case startsAt = "starts_at"
            case address, items
        }
    }

    struct BookingReceipt: Decodable {
        struct RequestReference: Decodable {
            let clientRequestID: String
            enum CodingKeys: String, CodingKey { case clientRequestID = "client_request_id" }
        }
        let id: UInt64
        let status: String
        let total: Int
        let durationMinutes: Int
        let request: RequestReference?

        enum CodingKeys: String, CodingKey {
            case id, status, request
            case total = "total_inr"
            case durationMinutes = "duration_minutes"
        }
    }

    private struct BookingResponse: Decodable { let booking: BookingReceipt }
    private struct BookingIdentity: Decodable {
        struct Request: Decodable {
            let clientRequestID: String
            enum CodingKeys: String, CodingKey { case clientRequestID = "client_request_id" }
        }
        let id: UInt64
        let request: Request
    }
    private struct BookingSeriesResponse: Decodable { let bookings: [BookingReceipt] }
    private struct ErrorResponse: Decodable { let message: String }

    struct BookingError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
    struct Duration: Decodable {
        let minutes: Int
        let price: Int
        let originalPrice: Int?

        enum CodingKeys: String, CodingKey {
            case minutes
            case price = "price_inr"
            case originalPrice = "original_price_inr"
        }
    }

    struct Service: Decodable {
        let id: Int
        let name: String
        let durations: [Duration]
    }

    struct Availability: Decodable {
        let date: String
        let durationMinutes: Int
        let timezone: String
        let starts: [String]

        enum CodingKeys: String, CodingKey {
            case date, timezone, starts
            case durationMinutes = "duration_minutes"
        }
    }

    private let baseURL: URL

    var supportsLocalBookingTests: Bool {
        baseURL.scheme == "http" && ["127.0.0.1", "localhost", "::1", "[::1]"].contains(baseURL.host ?? "")
    }

    init?(environment: [String: String] = ProcessInfo.processInfo.environment) {
        guard let value = environment["PRONTO_API_BASE_URL"],
              let url = URL(string: value),
              url.scheme == "https" || (url.scheme == "http" && ["localhost", "127.0.0.1", "::1"].contains(url.host ?? "")),
              url.host != nil, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil else { return nil }
        baseURL = url
    }

    func catalog() async throws -> [Service] {
        let url = baseURL.appendingPathComponent("v1").appendingPathComponent("services")
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode([Service].self, from: data)
    }

    func availability(date: String, durationMinutes: Int) async throws -> Availability {
        let endpoint = baseURL.appendingPathComponent("v1").appendingPathComponent("availability")
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
            throw URLError(.badURL)
        }
        components.queryItems = [URLQueryItem(name: "date", value: date),
                                 URLQueryItem(name: "duration_minutes", value: String(durationMinutes))]
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let result = try JSONDecoder().decode(Availability.self, from: data)
        guard result.date == date, result.durationMinutes == durationMinutes,
              result.timezone == "Asia/Kolkata",
              result.starts.allSatisfy({ ProntoScheduleCalendar.slotLabel($0) != nil }) else {
            throw URLError(.cannotParseResponse)
        }
        return result
    }

    func createLocalBooking(_ booking: BookingRequest) async throws -> BookingReceipt {
        guard supportsLocalBookingTests else { throw URLError(.unsupportedURL) }
        let url = baseURL.appendingPathComponent("v1").appendingPathComponent("bookings")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(booking)
        let data = try await localBookingResponse(request, expectedStatuses: [200, 201])
        let receipt = try JSONDecoder().decode(BookingResponse.self, from: data).booking
        try validateReceipt(receipt)
        return receipt
    }

    func createLocalBookingSeries(_ series: BookingSeriesRequest) async throws -> [BookingReceipt] {
        guard supportsLocalBookingTests else { throw URLError(.unsupportedURL) }
        guard (2...7).contains(series.startsAt.count) else { throw URLError(.badURL) }
        var request = URLRequest(url: baseURL.appendingPathComponent("v1/booking-series"))
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(series)
        let data = try await localBookingResponse(request, expectedStatuses: [200, 201])
        let visits = try JSONDecoder().decode(BookingSeriesResponse.self, from: data).bookings
        guard visits.count == series.startsAt.count, Set(visits.map(\.id)).count == visits.count else {
            throw URLError(.cannotParseResponse)
        }
        for visit in visits { try validateReceipt(visit) }
        return visits
    }

    func localBookingHistory() async throws -> [BookingReceipt] {
        guard supportsLocalBookingTests else { throw URLError(.unsupportedURL) }
        let url = baseURL.appendingPathComponent("v1").appendingPathComponent("bookings")
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let data = try await localBookingResponse(request, expectedStatuses: [200])
        let receipts = try JSONDecoder().decode([BookingReceipt].self, from: data)
        for receipt in receipts { try validateReceipt(receipt) }
        return receipts
    }

    func cancelLocalBooking(id: UInt64, expectedRequestID: String? = nil) async throws -> BookingReceipt {
        guard supportsLocalBookingTests else { throw URLError(.unsupportedURL) }
        let url = baseURL.appendingPathComponent("v1").appendingPathComponent("bookings")
            .appendingPathComponent(String(id))
        if let expectedRequestID {
            var lookup = URLRequest(url: url)
            lookup.timeoutInterval = 8
            let data = try await localBookingResponse(lookup, expectedStatuses: [200])
            let identity = try JSONDecoder().decode(BookingIdentity.self, from: data)
            guard identity.id == id, identity.request.clientRequestID == expectedRequestID else {
                throw BookingError(message: "This local service does not contain the original booking.")
            }
        }
        var request = URLRequest(url: url.appendingPathComponent("cancel"))
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        let data = try await localBookingResponse(request, expectedStatuses: [200])
        let receipt = try JSONDecoder().decode(BookingReceipt.self, from: data)
        try validateReceipt(receipt)
        guard receipt.id == id, receipt.status == "cancelled" else { throw URLError(.cannotParseResponse) }
        return receipt
    }

    private func validateReceipt(_ receipt: BookingReceipt) throws {
        guard ["local_pending", "cancelled"].contains(receipt.status),
              receipt.total > 0, receipt.durationMinutes > 0 else {
            throw URLError(.cannotParseResponse)
        }
    }

    private func localBookingResponse(_ request: URLRequest, expectedStatuses: [Int]) async throws -> Data {
        let session = URLSession(configuration: .ephemeral, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard expectedStatuses.contains(response.statusCode) else {
            let message = (try? JSONDecoder().decode(ErrorResponse.self, from: data).message)
                ?? "The local booking request failed."
            throw BookingError(message: message)
        }
        return data
    }
}
