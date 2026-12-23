import Foundation
import Testing

@testable import Pastry

@Suite("Smart actions")
struct SmartActionTests {
    // Wednesday, January 1, 2025, noon local time.
    let now = Calendar.current.date(from: DateComponents(year: 2025, month: 1, day: 1, hour: 12))!

    @Test func ignoresVideoTimestamps() {
        let actions = SmartAction.detect(in: "[hex-annotate 0:55 · Spaceman]", now: now)
        #expect(!actions.contains { if case .addToCalendar = $0 { true } else { false } })
    }

    @Test func findsDateWithTimeAndAddress() {
        let text = """
            Project kick-off
            Friday, April 18, 2025 at 10 am in the third-floor room.
            1845 25th St, San Francisco, CA
            """
        let actions = SmartAction.detect(in: text, now: now)
        guard case .addToCalendar(let date, let allDay, let title) = actions.first else {
            Issue.record("no date found in \(actions)")
            return
        }
        let parts = Calendar.current.dateComponents([.month, .day, .hour], from: date)
        #expect(parts.month == 4 && parts.day == 18 && parts.hour == 10)
        #expect(!allDay)
        #expect(title == "Project kick-off")
        #expect(actions.contains { if case .openInMaps(let a) = $0 { a.contains("1845 25th St") } else { false } })
    }

    @Test func dateWithoutTimeIsAllDay() {
        let actions = SmartAction.detect(in: "Deadline: March 3, 2025.", now: now)
        guard case .addToCalendar(_, let allDay, _) = actions.first else {
            Issue.record("no date in \(actions)")
            return
        }
        #expect(allDay)
    }

    @Test func skipsPastDates() {
        #expect(SmartAction.detect(in: "Signed on March 3, 2019", now: now).isEmpty)
    }

    @Test func findsPhoneNumbers() {
        let actions = SmartAction.detect(in: "Call me at (415) 555-0132", now: now)
        #expect(actions == [.call(phone: "(415) 555-0132")])
    }

    @Test func findsUPSAndUSPSTracking() {
        let ups = SmartAction.tracking(in: "Your package 1z999aa10123456784 shipped")
        #expect(
            ups
                == .track(
                    carrier: "UPS", number: "1Z999AA10123456784",
                    url: URL(string: "https://www.ups.com/track?tracknum=1Z999AA10123456784")!))
        let usps = SmartAction.tracking(in: "9400 1000 0000 0000 0000 00")
        guard case .track(let carrier, let number, _) = usps else {
            Issue.record("no USPS match")
            return
        }
        #expect(carrier == "USPS" && number == "9400100000000000000000")
        #expect(SmartAction.tracking(in: "Order 123456789012") == nil)
    }

    @Test func plainTextHasNoActions() {
        #expect(SmartAction.detect(in: "Spend less time on routine tasks.", now: now).isEmpty)
    }

    @Test func calendarFileIsValidICS() {
        let date = Date(timeIntervalSince1970: 1_744_995_600)  // 2025-04-18 17:00 UTC
        let ics = SmartAction.calendarFile(
            date: date, allDay: false, title: "Kick-off; room 3", notes: "a\nb", uid: "x")
        #expect(ics.contains("DTSTART:20250418T170000Z\r\n"))
        #expect(ics.contains("DTEND:20250418T180000Z\r\n"))
        #expect(ics.contains("SUMMARY:Kick-off\\; room 3\r\n"))
        #expect(ics.contains("DESCRIPTION:a\\nb\r\n"))
        #expect(ics.hasPrefix("BEGIN:VCALENDAR\r\n") && ics.hasSuffix("END:VCALENDAR\r\n"))
        let allDay = SmartAction.calendarFile(date: date, allDay: true, title: "T", notes: "", uid: "x")
        #expect(allDay.contains("DTSTART;VALUE=DATE:"))
    }

    @Test func colorCodes() {
        let c = RGBA(r: 1, g: 0, b: 0, a: 1)
        #expect(ColorCode.hex.format(c) == "#FF0000")
        #expect(ColorCode.rgb.format(c) == "rgb(255, 0, 0)")
        #expect(ColorCode.hsl.format(c) == "hsl(0, 100%, 50%)")
        #expect(ColorCode.hsl.format(RGBA(r: 0.5, g: 0.5, b: 0.5, a: 1)) == "hsl(0, 0%, 50%)")
        #expect(ColorCode.hsl.format(RGBA(r: 0, g: 0, b: 1, a: 1)) == "hsl(240, 100%, 50%)")
        #expect(ColorCode.swiftUI.format(c) == "Color(red: 1.000, green: 0.000, blue: 0.000)")
    }
}
