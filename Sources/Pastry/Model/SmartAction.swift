import Foundation

/// Something useful Pastry can do with what's in a clip, like adding a date to Calendar.
enum SmartAction: Hashable {
    case addToCalendar(date: Date, allDay: Bool, title: String)
    case openInMaps(address: String)
    case call(phone: String)
    case track(carrier: String, number: String, url: URL)

    var title: String {
        switch self {
        case .addToCalendar(let date, let allDay, _):
            String(
                localized: "Add \(date.formatted(date: .abbreviated, time: allDay ? .omitted : .shortened)) to Calendar"
            )
        case .openInMaps: String(localized: "Open in Maps")
        case .call(let phone): String(localized: "Call \(phone)")
        case .track(let carrier, _, _): String(localized: "Track \(carrier) Package")
        }
    }

    var symbol: String {
        switch self {
        case .addToCalendar: "calendar.badge.plus"
        case .openInMaps: "map"
        case .call: "phone"
        case .track: "shippingbox"
        }
    }

    /// Finds dates, addresses, phone numbers, and tracking numbers. At most one action of each kind, first match wins.
    static func detect(in text: String, now: Date = Date()) -> [Self] {
        let sample = String(text.prefix(4000))
        var actions: [Self] = []
        let types: NSTextCheckingResult.CheckingType = [.date, .address, .phoneNumber]
        guard let detector = try? NSDataDetector(types: types.rawValue) else { return [] }
        let range = NSRange(sample.startIndex..., in: sample)
        var seen = Set<String>()
        for match in detector.matches(in: sample, range: range) {
            guard let swiftRange = Range(match.range, in: sample) else { continue }
            let found = String(sample[swiftRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            switch match.resultType {
            case .date where !seen.contains("date"):
                // Bare timestamps in logs and video annotations are not calendar events.
                guard found.range(of: #"^\d{1,2}:\d{2}(:\d{2})?$"#, options: .regularExpression) == nil,
                    let date = match.date, date > now.addingTimeInterval(-86_400)
                else { continue }
                seen.insert("date")
                let allDay = !Self.mentionsTime(found)
                actions.append(.addToCalendar(date: date, allDay: allDay, title: Self.eventTitle(sample)))
            case .address where !seen.contains("address"):
                seen.insert("address")
                actions.append(.openInMaps(address: found.replacingOccurrences(of: "\n", with: ", ")))
            case .phoneNumber where !seen.contains("phone"):
                guard let phone = match.phoneNumber, phone.filter(\.isNumber).count >= 7 else { continue }
                seen.insert("phone")
                actions.append(.call(phone: phone))
            default:
                continue
            }
        }
        if let tracking = Self.tracking(in: sample) { actions.append(tracking) }
        return actions
    }

    /// The first line, shortened, as the event name.
    static func eventTitle(_ text: String) -> String {
        let first = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let trimmed = first.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return "Event" }
        return trimmed.count > 60 ? String(trimmed.prefix(59)) + "…" : trimmed
    }

    private static func mentionsTime(_ text: String) -> Bool {
        text.range(
            of: #"\d\s*(am|pm|a\.m\.|p\.m\.)|\d:\d\d|noon|midnight"#, options: [.regularExpression, .caseInsensitive])
            != nil
    }

    // MARK: Tracking numbers

    /// UPS (1Z + 16) and USPS (22 digits starting 92–95) have formats distinct enough to spot without guessing.
    static func tracking(in text: String) -> Self? {
        if let ups = firstMatch(#"\b1Z[0-9A-Z]{16}\b"#, in: text.uppercased()),
            let url = URL(string: "https://www.ups.com/track?tracknum=\(ups)")
        {
            return .track(carrier: "UPS", number: ups, url: url)
        }
        let compact = text.replacingOccurrences(of: #"(?<=\d) (?=\d)"#, with: "", options: .regularExpression)
        if let usps = firstMatch(#"\b9[2-5]\d{20}\b"#, in: compact),
            let url = URL(string: "https://tools.usps.com/go/TrackConfirmAction?tLabels=\(usps)")
        {
            return .track(carrier: "USPS", number: usps, url: url)
        }
        return nil
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        text.range(of: pattern, options: .regularExpression).map { String(text[$0]) }
    }

    // MARK: Calendar file

    /// A one-event iCalendar file. Opening it in Calendar asks which calendar to add it to, with no permission prompt.
    static func calendarFile(date: Date, allDay: Bool, title: String, notes: String, uid: String = UUID().uuidString)
        -> String
    {
        let stamp = ISO8601DateFormatter.ics.string(from: Date())
        let start: String
        let end: String
        if allDay {
            start = "DTSTART;VALUE=DATE:" + DateFormatter.icsDay.string(from: date)
            end = "DTEND;VALUE=DATE:" + DateFormatter.icsDay.string(from: date.addingTimeInterval(86_400))
        } else {
            start = "DTSTART:" + ISO8601DateFormatter.ics.string(from: date)
            end = "DTEND:" + ISO8601DateFormatter.ics.string(from: date.addingTimeInterval(3600))
        }
        let lines = [
            "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Pastry//EN", "BEGIN:VEVENT",
            "UID:\(uid)", "DTSTAMP:\(stamp)", start, end,
            "SUMMARY:\(escape(title))", "DESCRIPTION:\(escape(String(notes.prefix(1000))))",
            "END:VEVENT", "END:VCALENDAR",
        ]
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: "\r\n", with: "\\n")
            .replacingOccurrences(of: "\n", with: "\\n")
    }
}

extension ISO8601DateFormatter {
    /// UTC, basic format: 20250418T170000Z. `nonisolated(unsafe)` because ISO8601DateFormatter is thread-safe and
    /// nothing changes it after setup.
    nonisolated(unsafe) fileprivate static let ics: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withYear, .withMonth, .withDay, .withTime, .withTimeZone]
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()
}

extension DateFormatter {
    fileprivate static let icsDay: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd"
        return f
    }()
}

/// Color formats for "Copy Color As".
enum ColorCode: CaseIterable, Identifiable {
    case hex, rgb, hsl, swiftUI

    var id: Self { self }

    var title: String {
        switch self {
        case .hex: "HEX"
        case .rgb: "RGB (CSS)"
        case .hsl: "HSL (CSS)"
        case .swiftUI: "SwiftUI Color"
        }
    }

    func format(_ c: RGBA) -> String {
        switch self {
        case .hex: return c.hex
        case .rgb: return c.rgbString
        case .hsl:
            let (h, s, l) = Self.hsl(c)
            return "hsl(\(h), \(s)%, \(l)%)"
        case .swiftUI:
            func n(_ v: Double) -> String { String(format: "%.3f", v) }
            return "Color(red: \(n(c.r)), green: \(n(c.g)), blue: \(n(c.b)))"
        }
    }

    private static func hsl(_ c: RGBA) -> (Int, Int, Int) {
        let maxV = max(c.r, c.g, c.b)
        let minV = min(c.r, c.g, c.b)
        let l = (maxV + minV) / 2
        let d = maxV - minV
        guard d > 0 else { return (0, 0, Int((l * 100).rounded())) }
        let s = d / (1 - abs(2 * l - 1))
        var h: Double
        switch maxV {
        case c.r: h = (c.g - c.b) / d + (c.g < c.b ? 6 : 0)
        case c.g: h = (c.b - c.r) / d + 2
        default: h = (c.r - c.g) / d + 4
        }
        h *= 60
        return (Int(h.rounded()) % 360, Int((s * 100).rounded()), Int((l * 100).rounded()))
    }
}
