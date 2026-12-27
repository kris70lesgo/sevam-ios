import Foundation

@main
struct ProntoLocalAPISmoke {
    static func main() async throws {
        precondition(ProntoLocalAPI(environment: [:]) == nil)
        precondition(ProntoLocalAPI(environment: ["PRONTO_API_BASE_URL": "http://example.com"]) == nil)
        precondition(ProntoLocalAPI(environment: ["PRONTO_API_BASE_URL": "https://user:pass@example.com"]) == nil)
        precondition(ProntoLocalAPI(environment: ["PRONTO_API_BASE_URL": "http://127.0.0.1:8080"]) != nil)
        precondition(ProntoLocalAPI(environment: ["PRONTO_API_BASE_URL": "https://example.com"])?.supportsLocalBookingTests == false)

        let sample = Data("""
        [{"id":0,"name":"Shaadi Shine Bundle","durations":[{"minutes":90,"price_inr":239,"original_price_inr":null}]}]
        """.utf8)
        let decoded = try JSONDecoder().decode([ProntoLocalAPI.Service].self, from: sample)
        precondition(decoded[0].durations[0].price == 239)
        precondition(decoded[0].durations[0].originalPrice == nil)

        let boundary = ISO8601DateFormatter().date(from: "2026-12-24T20:00:00Z")!
        let scheduled = ProntoDemoBooking.scheduledDate(day: "Tomorrow", time: "10:30 am", now: boundary)
        precondition(scheduled == ISO8601DateFormatter().date(from: "2026-12-26T05:00:00Z"))
        precondition(ProntoDemoBooking.scheduledDate(day: "Tomorrow", time: "invalid", now: boundary) == nil)
        var booking = ProntoDemoBooking(id: UUID(), startsAt: scheduled!, address: "Test address",
            items: [.init(serviceID: 1, name: "Hourly Service", minutes: 30, quantity: 1)],
            totalPaise: 5900, visits: 1, recurrence: nil, includesPass: false, verifiedUpgrade: false)
        let restored = try JSONDecoder().decode(ProntoDemoBooking.self, from: JSONEncoder().encode(booking))
        precondition(restored == booking && restored.isUpcoming(at: boundary))
        booking.status = .cancelled
        precondition(!booking.isUpcoming(at: boundary))
        precondition(ProntoScheduleCalendar.dateString(for: "Today", from: boundary) == "2026-12-25")
        precondition(ProntoScheduleCalendar.dateString(for: "Tomorrow", from: boundary) == "2026-12-26")
        precondition(ProntoScheduleCalendar.dateString(for: "Sunday", from: boundary) == "2026-12-27")
        precondition(ProntoScheduleCalendar.slotLabel("2026-12-25T12:30:00+05:30")?.label == "12:30 pm")
        precondition(ProntoScheduleCalendar.slotLabel("2026-12-25T06:30:00Z")?.period == "Afternoon")
        precondition(ProntoScheduleCalendar.slotLabel("invalid") == nil)
        let evening = ISO8601DateFormatter().date(from: "2026-12-24T16:00:00Z")!
        precondition(ProntoScheduleCalendar.cartSlots(dayOffset: 0, period: "Afternoon", from: evening).isEmpty)
        precondition(ProntoScheduleCalendar.cartSlots(dayOffset: 1, period: "Morning", from: evening) == ["10:30 am"])
        precondition(ProntoScheduleCalendar.cartSlots(dayOffset: 2, period: "Morning", from: evening) == ["7:00 am", "7:30 am", "8:00 am", "10:30 am"])
        precondition(ProntoScheduleCalendar.cartSlots(dayOffset: 2, period: "Afternoon", from: evening) == ["12:30 pm"])
        precondition(ProntoScheduleCalendar.cartSlots(dayOffset: 2, period: "Evening", from: evening).isEmpty)
        let iso = ISO8601DateFormatter()
        let recurrenceStart = iso.date(from: "2026-12-25T05:00:00Z")!
        let daily = ProntoScheduleCalendar.recurringDates(start: recurrenceStart, durationDays: 7, frequency: "Daily", weekdays: [])
        let weekly = ProntoScheduleCalendar.recurringDates(start: recurrenceStart, durationDays: 30, frequency: "Weekly", weekdays: [])
        let custom = ProntoScheduleCalendar.recurringDates(start: recurrenceStart, durationDays: 7, frequency: "Custom", weekdays: ["Monday", "Wednesday"])
        precondition(daily.count == 7 && daily.first == recurrenceStart)
        precondition(weekly.count == 5 && weekly.last == iso.date(from: "2027-01-22T05:00:00Z"))
        precondition(custom == [iso.date(from: "2026-12-28T05:00:00Z")!, iso.date(from: "2026-12-30T05:00:00Z")!])
        precondition(ProntoScheduleCalendar.recurringDates(start: recurrenceStart, durationDays: 7, frequency: "Custom", weekdays: []).isEmpty)
        precondition(ProntoScheduleCalendar.weekdayName(for: iso.date(from: "2026-12-24T20:00:00Z")!) == "Friday")
        var series = ProntoDemoBooking(id: UUID(), startsAt: recurrenceStart, address: "Test",
            items: [], totalPaise: 0, visits: custom.count, recurrence: "Custom",
            includesPass: false, verifiedUpgrade: false, recurrenceDates: custom)
        precondition(series.isUpcoming(at: iso.date(from: "2026-12-29T05:00:00Z")!))
        precondition(!series.isUpcoming(at: iso.date(from: "2026-12-31T05:00:00Z")!))
        series.status = .cancelled
        precondition(!series.isUpcoming(at: recurrenceStart))
        let seriesRestored = try JSONDecoder().decode(ProntoDemoBooking.self, from: JSONEncoder().encode(series))
        precondition(seriesRestored.recurrenceDates == custom)

        if let api = ProntoLocalAPI() {
            let catalog = try await api.catalog()
            precondition(catalog.count == 21)
            precondition(Set(catalog.map(\.id)).count == 21)
            precondition(catalog.first(where: { $0.id == 0 })?.durations.first?.price == 239)
            let tomorrow = ProntoScheduleCalendar.dateString(for: "Tomorrow")!
            let availability = try await api.availability(date: tomorrow, durationMinutes: 60)
            precondition(availability.date == tomorrow && availability.durationMinutes == 60)
            precondition(availability.timezone == "Asia/Kolkata" && !availability.starts.isEmpty)
            precondition(availability.starts.allSatisfy { ProntoScheduleCalendar.slotLabel($0)?.period == "Afternoon" })
            if ProcessInfo.processInfo.environment["PRONTO_TEST_BOOKING"] == "1" {
                precondition(api.supportsLocalBookingTests)
                let booking = ProntoLocalAPI.BookingRequest(
                    clientRequestID: UUID().uuidString, startAt: availability.starts[0],
                    address: "Development test address", items: [.init(serviceID: 1, minutes: 30, quantity: 1)])
                let first = try await api.createLocalBooking(booking)
                let replay = try await api.createLocalBooking(booking)
                precondition(first.id == replay.id && first.total == 59 && first.durationMinutes == 30)
                let cancelled = try await api.cancelLocalBooking(id: first.id)
                let repeated = try await api.cancelLocalBooking(id: first.id)
                let history = try await api.localBookingHistory()
                let cancelledReplay = try await api.createLocalBooking(booking)
                precondition(cancelled.status == "cancelled" && repeated.id == first.id)
                precondition(history.contains(where: { $0.id == first.id && $0.status == "cancelled" }))
                precondition(cancelledReplay.status == "cancelled")
                print("Local booking, replay, cancellation and history passed.")
                let twoDays = ProntoScheduleCalendar.recurringDates(
                    start: iso.date(from: booking.startAt)!, durationDays: 2, frequency: "Daily", weekdays: [])
                let request = ProntoLocalAPI.BookingSeriesRequest(
                    clientRequestID: UUID().uuidString, startsAt: twoDays.map(iso.string(from:)),
                    address: booking.address, items: booking.items)
                let series = try await api.createLocalBookingSeries(request)
                let retry = try await api.createLocalBookingSeries(request)
                precondition(series.count == 2 && series.map(\.id) == retry.map(\.id))
                precondition(series.allSatisfy { $0.total == 59 && $0.status == "local_pending" })
                _ = try await api.cancelLocalBooking(id: series[0].id)
                let afterCancellation = try await api.createLocalBookingSeries(request)
                precondition(afterCancellation.map(\.status) == ["cancelled", "local_pending"])
                _ = try await api.cancelLocalBooking(id: series[1].id)
                print("Local series creation, replay and individual cancellation passed.")
            }
            print("Live catalog decoded successfully: \(catalog.count) services")
        } else {
            print("Local API decoding and configuration checks passed")
        }
    }
}
