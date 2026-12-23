import Foundation

struct ClockTime: Equatable, Sendable {
    private static let posixLocale = Locale(identifier: "en_US_POSIX")
    private static let twoDigitTable: [String] = (0...99).map { value in
        String(
            format: "%02d",
            locale: posixLocale,
            value
        )
    }

    let hours: String
    let minutes: String
    let seconds: String

    var segments: [String] {
        [hours, minutes, seconds]
    }

    init(date: Date, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Self.posixLocale
        calendar.timeZone = timeZone

        let components = calendar.dateComponents(
            [.hour, .minute, .second],
            from: date
        )

        hours = Self.twoDigits(components.hour ?? 0)
        minutes = Self.twoDigits(components.minute ?? 0)
        seconds = Self.twoDigits(components.second ?? 0)
    }

    static func twoDigits(_ value: Int) -> String {
        if (0...99).contains(value) {
            return twoDigitTable[value]
        }

        return String(
            format: "%02d",
            locale: posixLocale,
            value
        )
    }
}
