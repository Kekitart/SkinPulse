import Foundation

enum MoneyFormatter {
    static func string(minor: Int64?, currency: String) -> String {
        guard let minor else { return "—" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSDecimalNumber(value: Double(minor) / 100)) ?? "—"
    }

    static func compact(minor: Int64?, currency: String) -> String {
        guard let minor else { return "—" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        return formatter.string(from: NSDecimalNumber(value: Double(minor) / 100)) ?? "—"
    }
}

enum MetricFormatter {
    static func percent(_ value: Double?) -> String {
        guard let value else { return "Недоступно" }
        return String(format: "%+.2f%%", value)
    }

    static func absolute(_ change: ChangeValue?, currency: String) -> String {
        guard let change else { return "" }
        let sign = change.absoluteMinor >= 0 ? "+" : "−"
        return sign + MoneyFormatter.string(minor: abs(change.absoluteMinor), currency: currency)
    }
}

extension Date {
    var providerDateString: String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: self)
    }
}
