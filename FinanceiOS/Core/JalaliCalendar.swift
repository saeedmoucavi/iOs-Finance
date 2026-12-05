import Foundation

/// A Jalali (Shamsi / Solar Hijri) calendar date.
public struct JalaliDate: Hashable, Codable, Comparable, Sendable {
    public let year: Int
    public let month: Int // 1...12
    public let day: Int   // 1...31

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public static func < (lhs: JalaliDate, rhs: JalaliDate) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }
}

/// Exact port of `FinanceWeb/js/jalali.js` using the Borkowski algorithm
/// (matching `jalaali-js`, Windows, Android, and Web `finance.db` dates).
public enum JalaliCalendar {

    public static let monthsFa: [String] = [
        "فروردین", "اردیبهشت", "خرداد", "تیر", "مرداد", "شهریور",
        "مهر", "آبان", "آذر", "دی", "بهمن", "اسفند"
    ]

    public static let monthsEn: [String] = [
        "Farvardin", "Ordibehesht", "Khordad", "Tir", "Mordad", "Shahrivar",
        "Mehr", "Aban", "Azar", "Dey", "Bahman", "Esfand"
    ]

    public static let weekdaysFa: [String] = [
        "شنبه", "یکشنبه", "دوشنبه", "سه‌شنبه", "چهارشنبه", "پنجشنبه", "جمعه"
    ]

    public static let weekdaysEn: [String] = [
        "Saturday", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday"
    ]

    public static let weekShortFa: [String] = ["ش", "ی", "د", "س", "چ", "پ", "ج"]
    public static let weekShortEn: [String] = ["Sa", "Su", "Mo", "Tu", "We", "Th", "Fr"]

    /// The Home screen rollover balance starts from 1 Mehr 1405 (2026-09-23).
    public static let balanceStartISO: String = monthRange(year: 1405, month: 7).start

    private static let breaks: [Int] = [
        -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181,
        1210, 1635, 2060, 2097, 2192, 2262, 2324, 2394, 2456, 3178
    ]

    // MARK: - Borkowski Core

    private struct JalCalResult {
        let leap: Int
        let gy: Int
        let march: Int
    }

    private static func jalCal(_ jy: Int) -> JalCalResult {
        let gy = jy + 621
        var leapJ = -14
        var jp = breaks[0]
        var jump = 0
        for i in 1..<breaks.count {
            let jm = breaks[i]
            jump = jm - jp
            if jy < jm { break }
            leapJ += (jump / 33) * 8 + ((jump % 33) / 4)
            jp = jm
        }
        var n = jy - jp
        leapJ += (n / 33) * 8 + (((n % 33) + 3) / 4)
        if (jump % 33) == 4 && (jump - n) == 4 {
            leapJ += 1
        }
        let leapG = (gy / 4) - (((gy / 100) + 1) * 3) / 4 - 150
        let march = 20 + leapJ - leapG
        if (jump - n) < 6 {
            n = n - jump + ((jump + 4) / 33) * 33
        }
        var leap = (((n + 1) % 33) - 1) % 4
        if leap == -1 { leap = 4 }
        return JalCalResult(leap: leap, gy: gy, march: march)
    }

    // MARK: - Civil / Epoch-Day Math (Howard Hinnant, Days Since 1970-01-01)

    /// Pure integer days since 1970-01-01 (timezone & locale independent).
    public static func epochDay(year y: Int, month m: Int, day d: Int) -> Int {
        let yr = m <= 2 ? y - 1 : y
        let era = (yr >= 0 ? yr : yr - 399) / 400
        let yoe = yr - era * 400
        let mp = m + (m > 2 ? -3 : 9)
        let doy = (153 * mp + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    /// Inverse of `epochDay`, returning Gregorian `(year, month, day)`.
    public static func gregorianOfEpoch(_ z: Int) -> (year: Int, month: Int, day: Int) {
        let z2 = z + 719468
        let era = (z2 >= 0 ? z2 : z2 - 146096) / 146097
        let doe = z2 - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp + (mp < 10 ? 3 : -9)
        return (y + (m <= 2 ? 1 : 0), m, d)
    }

    private static func isoOfEpoch(_ z: Int) -> String {
        let (y, m, d) = gregorianOfEpoch(z)
        return formatGregorianISO(year: y, month: m, day: d)
    }

    public static func formatGregorianISO(year: Int, month: Int, day: Int) -> String {
        let ys = String(format: "%04d", year)
        let ms = String(format: "%02d", month)
        let ds = String(format: "%02d", day)
        return "\(ys)-\(ms)-\(ds)"
    }

    /// Parses a Gregorian `YYYY-MM-DD` string into `(year, month, day)`.
    public static func parseISO(_ iso: String) -> (year: Int, month: Int, day: Int)? {
        let parts = iso.prefix(10).split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]),
              (1...12).contains(m),
              (1...31).contains(d) else {
            return nil
        }
        return (y, m, d)
    }

    private static func epochOfISO(_ iso: String) -> Int {
        guard let p = parseISO(iso) else { return epochOfToday() }
        return epochDay(year: p.year, month: p.month, day: p.day)
    }

    private static func epochOfJalali(year jy: Int, month jm: Int, day jd: Int) -> Int {
        let c = jalCal(jy)
        return epochDay(year: c.gy, month: 3, day: c.march)
            + (jm - 1) * 31
            - (jm / 7) * (jm - 7)
            + jd - 1
    }

    private static func epochOfToday() -> Int {
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents([.year, .month, .day], from: Date())
        return epochDay(
            year: comps.year ?? 2026,
            month: comps.month ?? 1,
            day: comps.day ?? 1
        )
    }

    // MARK: - Conversions

    /// Converts Gregorian `YYYY-MM-DD` to a `JalaliDate`.
    public static func toJalali(_ iso: String) -> JalaliDate {
        guard let g = parseISO(iso) else { return today() }
        return toJalali(gregorianYear: g.year, month: g.month, day: g.day)
    }

    /// Converts Gregorian `(year, month, day)` to a `JalaliDate`.
    public static func toJalali(gregorianYear gy: Int, month gm: Int, day gd: Int) -> JalaliDate {
        let e = epochDay(year: gy, month: gm, day: gd)
        var jy = gy - 621
        let c = jalCal(jy)
        var k = e - epochDay(year: c.gy, month: 3, day: c.march)
        if k >= 0 {
            if k <= 185 {
                return JalaliDate(year: jy, month: 1 + (k / 31), day: (k % 31) + 1)
            }
            k -= 186
        } else {
            jy -= 1
            k += 179
            if c.leap == 1 { k += 1 }
        }
        return JalaliDate(year: jy, month: 7 + (k / 30), day: (k % 30) + 1)
    }

    /// Converts a `JalaliDate` to Gregorian `YYYY-MM-DD`.
    public static func toGregorian(_ j: JalaliDate) -> String {
        toGregorian(year: j.year, month: j.month, day: j.day)
    }

    /// Converts Jalali `(year, month, day)` to Gregorian `YYYY-MM-DD`.
    public static func toGregorian(year jy: Int, month jm: Int, day jd: Int) -> String {
        isoOfEpoch(epochOfJalali(year: jy, month: jm, day: jd))
    }

    /// Converts Gregorian ISO `YYYY-MM-DD` to a local `Date` at the specified hour/minute (for notifications).
    public static func localDate(fromISO iso: String, hour: Int = 9, minute: Int = 0) -> Date? {
        guard let g = parseISO(iso) else { return nil }
        var comps = DateComponents()
        comps.calendar = Calendar(identifier: .gregorian)
        comps.year = g.year
        comps.month = g.month
        comps.day = g.day
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return comps.date
    }

    // MARK: - Calendar Helpers

    public static func isLeap(year jy: Int) -> Bool {
        jalCal(jy).leap == 0
    }

    public static func monthLength(year jy: Int, month jm: Int) -> Int {
        if jm <= 6 { return 31 }
        if jm <= 11 { return 30 }
        return isLeap(year: jy) ? 30 : 29
    }

    public static func clampDay(year jy: Int, month jm: Int, day d: Int) -> Int {
        max(1, min(d, monthLength(year: jy, month: jm)))
    }

    public static func addMonths(year jy: Int, month jm: Int, delta n: Int) -> (year: Int, month: Int) {
        let total = jy * 12 + (jm - 1) + n
        let newYear = total >= 0 ? (total / 12) : ((total - 11) / 12)
        let newMonth = ((total % 12) + 12) % 12 + 1
        return (newYear, newMonth)
    }

    public static func monthRange(year jy: Int, month jm: Int) -> (start: String, end: String) {
        let s = toGregorian(year: jy, month: jm, day: 1)
        let e = toGregorian(year: jy, month: jm, day: monthLength(year: jy, month: jm))
        return (s, e)
    }

    public static func yearRange(year jy: Int) -> (start: String, end: String) {
        let s = toGregorian(year: jy, month: 1, day: 1)
        let e = toGregorian(year: jy, month: 12, day: monthLength(year: jy, month: 12))
        return (s, e)
    }

    /// Current local wall-clock date as Gregorian `YYYY-MM-DD`.
    public static func todayISO() -> String {
        isoOfEpoch(epochOfToday())
    }

    /// Current local wall-clock date as a `JalaliDate`.
    public static func today() -> JalaliDate {
        toJalali(todayISO())
    }

    /// Shifts a Gregorian ISO date by `days` (positive or negative).
    public static func shiftDays(_ iso: String, by days: Int) -> String {
        isoOfEpoch(epochOfISO(iso) + days)
    }

    /// Signed day difference `to - from`.
    public static func daysBetween(from a: String, to b: String) -> Int {
        epochOfISO(b) - epochOfISO(a)
    }

    /// Saturday-first weekday index (`0 = Saturday ... 6 = Friday`), matching the Iranian week.
    public static func weekdaySatFirst(_ iso: String) -> Int {
        let z = epochOfISO(iso)
        // 1970-01-01 (z = 0) was Thursday -> index 5 in Sat-first week.
        return ((z + 5) % 7 + 7) % 7
    }

    public static func monthName(month jm: Int, lang: AppLanguage) -> String {
        let idx = max(0, min(11, jm - 1))
        return lang == .fa ? monthsFa[idx] : monthsEn[idx]
    }

    public static func weekdayName(satIndex: Int, lang: AppLanguage) -> String {
        let idx = ((satIndex % 7) + 7) % 7
        return lang == .fa ? weekdaysFa[idx] : weekdaysEn[idx]
    }

    public static func weekdayShortNames(lang: AppLanguage) -> [String] {
        lang == .fa ? weekShortFa : weekShortEn
    }

    /// Converts a Unix timestamp in milliseconds to a Gregorian `YYYY-MM-DD` date in Tehran time (`UTC+3:30`).
    public static func tehranDateISO(milliseconds ms: Double) -> String {
        let tehranSeconds = (ms / 1000.0) + 3.5 * 3600.0
        let days = Int(floor(tehranSeconds / 86400.0))
        return isoOfEpoch(days)
    }
}
