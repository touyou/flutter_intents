import Foundation

/// Reads the text Dart's `DateTime.toIso8601String()` writes.
///
/// `ISO8601DateFormatter` cannot read it as it is: Dart leaves out the offset of
/// a local time, and writes three or six fraction digits.
public enum DartDate {
    /// Returns nil when `value` is not a date in that form.
    public static func parse(_ value: Any?) -> Date? {
        guard var text = value as? String else { return nil }

        var fraction: TimeInterval = 0
        if let range = text.range(of: #"\.\d+"#, options: .regularExpression) {
            fraction = TimeInterval("0" + text[range]) ?? 0
            text.removeSubrange(range)
        }

        let formatter = ISO8601DateFormatter()
        if text.range(of: #"T.*(Z|[+-]\d{2}:?\d{2})$"#, options: .regularExpression) == nil {
            formatter.timeZone = .current
            formatter.formatOptions = [
                .withFullDate, .withTime, .withDashSeparatorInDate, .withColonSeparatorInTime,
            ]
        }
        return formatter.date(from: text)?.addingTimeInterval(fraction)
    }
}
