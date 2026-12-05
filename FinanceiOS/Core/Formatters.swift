import Foundation

/// Exact port of `FinanceWeb/js/core.js` formatting & parsing rules, including BiDi isolation.
public enum Formatters {
    /// Left-to-Right Isolate (`U+2066`) and Pop Directional Isolate (`U+2069`) keep
    /// minus/plus signs attached to numeric values inside Persian RTL strings.
    public static let lri = "\u{2066}"
    public static let pdi = "\u{2069}"
    public static let unicodeMinus = "\u{2212}"
    public static let persianDecimal = "\u{066B}"
    public static let persianPercent = "\u{066A}"

    private static let persianZero: UInt32 = 0x06F0 // ۰
    private static let arabicZero: UInt32 = 0x0660  // ٠
    private static let asciiZero: UInt32 = 0x0030   // 0

    // MARK: - Digit Conversion

    public static func toPersianDigits(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for scalar in text.unicodeScalars {
            if scalar.value >= asciiZero && scalar.value <= asciiZero + 9 {
                let mapped = UnicodeScalar(persianZero + (scalar.value - asciiZero))!
                result.unicodeScalars.append(mapped)
            } else {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    public static func toLatinDigits(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for scalar in text.unicodeScalars {
            if scalar.value >= persianZero && scalar.value <= persianZero + 9 {
                let mapped = UnicodeScalar(asciiZero + (scalar.value - persianZero))!
                result.unicodeScalars.append(mapped)
            } else if scalar.value >= arabicZero && scalar.value <= arabicZero + 9 {
                let mapped = UnicodeScalar(asciiZero + (scalar.value - arabicZero))!
                result.unicodeScalars.append(mapped)
            } else {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    public static func digits(_ text: String, lang: AppLanguage, faDigits: Bool) -> String {
        guard faDigits && lang == .fa else { return text }
        return toPersianDigits(text)
    }

    public static func digits(_ number: Int, lang: AppLanguage, faDigits: Bool) -> String {
        digits(String(number), lang: lang, faDigits: faDigits)
    }

    public static func digits(_ number: Int64, lang: AppLanguage, faDigits: Bool) -> String {
        digits(String(number), lang: lang, faDigits: faDigits)
    }

    public static func isolate(_ text: String) -> String {
        lri + text + pdi
    }

    // MARK: - Grouping & Parsing

    /// Formats an integer with ASCII commas (`1,234,567`) and optional Persian digits.
    public static func groupNumber(_ value: Int64, lang: AppLanguage, faDigits: Bool) -> String {
        let negative = value < 0
        let absDigits = String(value == Int64.min ? UInt64(Int64.max) + 1 : UInt64(abs(value)))
        var grouped = ""
        grouped.reserveCapacity(absDigits.count + absDigits.count / 3 + 1)
        for (index, ch) in absDigits.reversed().enumerated() {
            if index > 0 && index % 3 == 0 {
                grouped.append(",")
            }
            grouped.append(ch)
        }
        let body = (negative ? unicodeMinus : "") + String(grouped.reversed())
        return digits(body, lang: lang, faDigits: faDigits)
    }

    /// Sanitizes an integer amount input string (accepts Persian/Arabic/Latin digits, strips non-digits, max 15 chars).
    public static func sanitizeAmountDigits(_ raw: String, maxLength: Int = 15) -> String {
        let latin = toLatinDigits(raw)
        let onlyDigits = latin.filter { $0 >= "0" && $0 <= "9" }
        let limited = String(onlyDigits.prefix(maxLength))
        let trimmed = limited.drop { $0 == "0" }
        return String(trimmed)
    }

    /// Parses a user-entered amount string (in display unit: Toman or Rial) into whole stored Toman (`Int64`).
    public static func parseDisplayAmount(_ text: String, unit: CurrencyUnit) -> Int64 {
        let clean = sanitizeAmountDigits(text)
        guard let v = Int64(clean) else { return 0 }
        return unit.fromDisplay(v)
    }

    /// Sanitizes a decimal input string (converts `٫` and `,` to `.`, keeps single `.`, max 14 chars).
    public static func sanitizeDecimal(_ raw: String, maxLength: Int = 14) -> String {
        let latin = toLatinDigits(raw)
            .replacingOccurrences(of: persianDecimal, with: ".")
            .replacingOccurrences(of: ",", with: ".")
        var out = ""
        var seenDot = false
        for ch in latin {
            if ch >= "0" && ch <= "9" {
                out.append(ch)
            } else if ch == "." && !seenDot {
                seenDot = true
                out.append(ch)
            }
            if out.count >= maxLength { break }
        }
        return out
    }

    public static func parseDecimal(_ text: String) -> Double {
        Double(sanitizeDecimal(text)) ?? 0
    }

    // MARK: - Money Formatting

    /// Formats a whole Toman amount into display currency with BiDi isolation.
    public static func formatMoney(
        _ toman: Int64,
        unit: CurrencyUnit,
        lang: AppLanguage,
        faDigits: Bool,
        signed: Bool = false,
        withUnit: Bool = false
    ) -> String {
        let v = unit.toDisplay(toman)
        let absVal: Int64 = v == Int64.min ? Int64.max : abs(v)
        var text = groupNumber(absVal, lang: lang, faDigits: faDigits)
        if v < 0 {
            text = unicodeMinus + text
        } else if signed && v > 0 {
            text = "+" + text
        }
        if v != 0 || signed {
            text = isolate(text)
        }
        return withUnit ? "\(text) \(unit.label(lang: lang))" : text
    }

    /// Short form for cards/charts: `۱٫۲ میلیون`, `1.2M`.
    public static func formatCompact(
        _ toman: Int64,
        unit: CurrencyUnit,
        lang: AppLanguage,
        faDigits: Bool
    ) -> String {
        let v = unit.toDisplay(toman)
        let sign = v < 0 ? unicodeMinus : ""
        let a = Double(v == Int64.min ? Int64.max : abs(v))
        let steps: [(Double, String)] = lang == .fa
            ? [(1e9, "میلیارد"), (1e6, "میلیون"), (1e3, "هزار")]
            : [(1e9, "B"), (1e6, "M"), (1e3, "K")]

        for (size, suffix) in steps {
            if a >= size {
                var s = String(format: "%.1f", a / size)
                if s.hasSuffix(".0") {
                    s = String(s.dropLast(2))
                }
                s = digits(s, lang: lang, faDigits: faDigits)
                if lang == .fa && faDigits {
                    s = s.replacingOccurrences(of: ".", with: persianDecimal)
                }
                let body = sign.isEmpty ? s : isolate(sign + s)
                return lang == .fa ? "\(body) \(suffix)" : (body + suffix)
            }
        }

        let grouped = groupNumber(Int64(a.rounded()), lang: lang, faDigits: faDigits)
        return sign.isEmpty ? grouped : isolate(sign + grouped)
    }

    // MARK: - Percent & Quantity Formatting

    public static func formatPercent(_ value: Int, lang: AppLanguage, faDigits: Bool) -> String {
        let s = digits(String(value), lang: lang, faDigits: faDigits)
        return lang == .fa ? (s + persianPercent) : (s + "%")
    }

    public static func formatPercent(
        _ value: Double,
        lang: AppLanguage,
        faDigits: Bool,
        fractionDigits: Int? = nil
    ) -> String {
        let raw: String
        if let f = fractionDigits {
            raw = String(format: "%.\(f)f", value)
        } else {
            let rounded = (value * 100.0).rounded() / 100.0
            if rounded == rounded.rounded() {
                raw = String(Int(rounded))
            } else {
                var s = String(format: "%.2f", rounded)
                while s.hasSuffix("0") { s.removeLast() }
                if s.hasSuffix(".") { s.removeLast() }
                raw = s
            }
        }
        var formatted = digits(raw, lang: lang, faDigits: faDigits)
        if lang == .fa && faDigits {
            formatted = formatted.replacingOccurrences(of: ".", with: persianDecimal)
        }
        return lang == .fa ? (formatted + persianPercent) : (formatted + "%")
    }

    /// Formats a holding quantity with up to 4 fractional digits and grouping.
    public static func formatQuantity(_ value: Double, lang: AppLanguage, faDigits: Bool) -> String {
        let rounded = (value * 10000.0).rounded() / 10000.0
        let nf = NumberFormatter()
        nf.locale = Locale(identifier: "en_US_POSIX")
        nf.numberStyle = .decimal
        nf.minimumFractionDigits = 0
        nf.maximumFractionDigits = 4
        let raw = nf.string(from: NSNumber(value: rounded)) ?? String(rounded)
        var s = digits(raw, lang: lang, faDigits: faDigits)
        if lang == .fa && faDigits {
            s = s.replacingOccurrences(of: ".", with: persianDecimal)
        }
        return s
    }

    // MARK: - Jalali Date Formatting

    public static func formatDateLong(_ iso: String, lang: AppLanguage, faDigits: Bool) -> String {
        guard !iso.isEmpty else { return "" }
        let j = JalaliCalendar.toJalali(iso)
        let raw = "\(j.day) \(JalaliCalendar.monthName(month: j.month, lang: lang)) \(j.year)"
        return digits(raw, lang: lang, faDigits: faDigits)
    }

    public static func formatDateShort(_ iso: String, lang: AppLanguage, faDigits: Bool) -> String {
        guard !iso.isEmpty else { return "" }
        let j = JalaliCalendar.toJalali(iso)
        let raw = String(format: "%d/%02d/%02d", j.year, j.month, j.day)
        return digits(raw, lang: lang, faDigits: faDigits)
    }

    public static func formatDayMonth(_ iso: String, lang: AppLanguage, faDigits: Bool) -> String {
        guard !iso.isEmpty else { return "" }
        let j = JalaliCalendar.toJalali(iso)
        let raw = "\(j.day) \(JalaliCalendar.monthName(month: j.month, lang: lang))"
        return digits(raw, lang: lang, faDigits: faDigits)
    }

    public static func formatMonthYear(year: Int, month: Int, lang: AppLanguage, faDigits: Bool) -> String {
        let raw = "\(JalaliCalendar.monthName(month: month, lang: lang)) \(year)"
        return digits(raw, lang: lang, faDigits: faDigits)
    }

    public static func formatWeekday(_ iso: String, lang: AppLanguage) -> String {
        let idx = JalaliCalendar.weekdaySatFirst(iso)
        return JalaliCalendar.weekdayName(satIndex: idx, lang: lang)
    }

    /// Formats a transaction day header: `امروز · ۱۵ مهر` / `دیروز · ۱۴ مهر` / `شنبه · ۱۳ مهر`.
    public static func formatRelativeDay(
        _ iso: String,
        lang: AppLanguage,
        faDigits: Bool,
        todayISO: String = JalaliCalendar.todayISO()
    ) -> String {
        let prefix: String
        if iso == todayISO {
            prefix = L.t("today", lang: lang)
        } else if iso == JalaliCalendar.shiftDays(todayISO, by: -1) {
            prefix = L.t("yesterday", lang: lang)
        } else {
            prefix = formatWeekday(iso, lang: lang)
        }
        return "\(prefix) · \(formatDayMonth(iso, lang: lang, faDigits: faDigits))"
    }

    /// Formats a `Date` as `HH:mm` clock time for market price status.
    public static func formatClock(_ date: Date, lang: AppLanguage, faDigits: Bool) -> String {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_GB")
        df.dateFormat = "HH:mm"
        return digits(df.string(from: date), lang: lang, faDigits: faDigits)
    }
}
