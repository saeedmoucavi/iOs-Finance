import Foundation

/// Parsed Iranian bank withdrawal SMS payload ready to store as an incomplete expense transaction.
public struct ParsedBankSms: Hashable, Sendable {
    public let amountToman: Int64
    public let dateISO: String
    public let bankName: String
    public let note: String
    public let hash: String
    public let rawText: String

    public init(
        amountToman: Int64,
        dateISO: String,
        bankName: String,
        note: String,
        hash: String,
        rawText: String
    ) {
        self.amountToman = amountToman
        self.dateISO = dateISO
        self.bankName = bankName
        self.note = note
        self.hash = hash
        self.rawText = rawText
    }
}

public struct SmsImportResult: Hashable, Sendable {
    public let added: Int
    public let duplicate: Int
    public let ignored: Int
    public let disabled: Bool

    public init(added: Int = 0, duplicate: Int = 0, ignored: Int = 0, disabled: Bool = false) {
        self.added = added
        self.duplicate = duplicate
        self.ignored = ignored
        self.disabled = disabled
    }
}

/// Pure-Swift port of `FinanceWeb/js/features/sms.js` Iranian bank withdrawal SMS parser,
/// plus URL payload extractor for `financeios://sms?text=...` and Shortcuts AppIntent ingestion.
public enum BankSmsService {
    public static let customURLScheme = "financeios"
    public static let shortcutURLTemplate = "financeios://sms?text="

    private enum BankPattern {
        case literal(String, String)
        case regex(String, String)
    }

    private static let banks: [BankPattern] = [
        .literal("بلوبانک", "بلوبانک"),
        .literal("بلو بانک", "بلوبانک"),
        .regex(#"\bblubank\b|\bblu\b"#, "بلوبانک"),
        .literal("ویپاد", "ویپاد"),
        .literal("بانک ملت", "بانک ملت"),
        .literal("ملت", "بانک ملت"),
        .literal("بانک ملی", "بانک ملی"),
        .literal("ملی ایران", "بانک ملی"),
        .literal("بانک سامان", "بانک سامان"),
        .literal("سامان", "بانک سامان"),
        .literal("پاسارگاد", "بانک پاسارگاد"),
        .literal("تجارت", "بانک تجارت"),
        .literal("صادرات", "بانک صادرات"),
        .literal("سپه", "بانک سپه"),
        .literal("کشاورزی", "بانک کشاورزی"),
        .literal("بانک رفاه", "بانک رفاه"),
        .literal("پارسیان", "بانک پارسیان"),
        .literal("بانک آینده", "بانک آینده"),
        .literal("بانک شهر", "بانک شهر"),
        .literal("اقتصاد نوین", "اقتصاد نوین"),
        .literal("اقتصادنوین", "اقتصاد نوین"),
        .literal("بانک مسکن", "بانک مسکن"),
        .literal("بانک سینا", "بانک سینا"),
        .literal("بانک گردشگری", "بانک گردشگری"),
        .literal("رسالت", "بانک رسالت"),
        .literal("مهر ایران", "بانک مهر ایران"),
        .literal("مهرایران", "بانک مهر ایران"),
        .literal("پست بانک", "پست بانک"),
        .literal("کارآفرین", "بانک کارآفرین"),
        .literal("ایران زمین", "بانک ایران زمین"),
        .literal("بانک سرمایه", "بانک سرمایه"),
        .literal("خاورمیانه", "بانک خاورمیانه"),
        .literal("بانک دی", "بانک دی")
    ]

    private static let otpRegex = makeRegex(#"رمز\s*(?:پویا|دوم|یکبار|یک‌بار|موقت|اینترنتی|عبور)|کد\s*(?:تایید|تأیید|ورود|فعالسازی|فعال‌سازی)|\botp\b|verification\s*code|passcode"#)
    private static let balanceSegRegex = makeRegex(#"(?:مانده|موجودی|باقی‌?مانده|balance|avail(?:able)?)\s*[:：\-]?\s*[+\-]?\s*[\d,،٬.\s]+(?:ریال|تومان|تومن|rial|irr|toman)?"#)
    private static let withdrawRegex = makeRegex(#"(?:برداشت|کسر|خرید|پرداخت|بدهکار|انتقال\s*وجه|کارت\s*به\s*کارت|انتقال\s*از|withdraw|debit|purchase|payment)"#)
    private static let strongDebitRegex = makeRegex(#"(?:برداشت|کسر|خرید|پرداخت|بدهکار|withdraw|debit|purchase)"#)
    private static let depositRegex = makeRegex(#"(?:واریز|افزایش|بستانکار|دریافت\s*وجه|برگشت\s*وجه|استرداد|deposit|credit)"#)
    private static let negAmtRegex = makeRegex(#"(?:^|[\s:：])-\s*\d[\d,،٬]{2,}|\d[\d,،٬]{2,}\s*-(?=\s|$|ریال|تومان|تومن|rial|toman)"#)

    private static let stripDatesRegex = makeRegex(#"\b\d{2,4}[\/\-]\d{1,2}[\/\-]\d{1,2}\b"#)
    private static let stripTimesRegex = makeRegex(#"\b\d{1,2}:\d{2}(?::\d{2})?\b"#)
    private static let stripMaskedCardRegex = makeRegex(#"\d{2,6}\*+\d{2,6}|\*\d{3,6}"#)
    private static let stripLabeledIdsRegex = makeRegex(#"(?:حساب|کارت|شبا|شماره|پیگیری|ارجاع|ترمینال|پایانه|پذیرنده|مرجع)\s*[:：#\-]?\s*(?!-?\s*\d[\d,،٬.]*[,،٬]\d{3})(?!-?\s*\d+[ \t]*(?:ریال|تومان|تومن|rial|irr|toman))[A-Za-z]{0,2}[\d\-*.]+"#)
    private static let stripLongIdsRegex = makeRegex(#"(?<![\d,،٬])\d{10,}(?![\d,،٬])"#)

    private static let amountPatterns: [NSRegularExpression] = [
        makeRegex(#"(?:مبلغ(?:\s*برداشت|\s*خرید|\s*پرداخت)?|برداشت(?:\s*از\s*حساب)?|کسر|خرید|پرداخت|بدهکار|debit|withdraw(?:al)?|amount)\s*[:：\-]?\s*-?\s*(\d[\d,،٬.]*)\s*-?\s*(ریال|تومان|تومن|rial|irr|toman)?"#),
        makeRegex(#"(?:^|[\s:：])-\s*(\d[\d,،٬.]+)\s*(ریال|تومان|تومن|rial|irr|toman)?"#),
        makeRegex(#"(\d[\d,،٬.]+)\s*-\s*(ریال|تومان|تومن|rial|irr|toman)?"#),
        makeRegex(#"(\d[\d,،٬.]+)\s*(ریال|تومان|تومن|rial|irr|toman)"#),
        makeRegex(#"(\d{1,3}(?:[,،٬]\d{3})+)"#)
    ]

    private static let fullJalaliRegex = makeRegex(#"(1[34]\d{2})[\/\-](\d{1,2})[\/\-](\d{1,2})"#)
    private static let shortJalaliRegex = makeRegex(#"(?:^|[\s\n])(\d{2})[\/\-](\d{1,2})[\/\-](\d{1,2})(?=\s|$|-|:)"#)
    private static let cardLast4Regex = makeRegex(#"(?:\*+|کارت\s*[:：]?\s*\d{0,6}\*+)(\d{4})"#)
    private static let tomanWordRegex = makeRegex(#"تومان|تومن|\btoman\b"#)
    private static let rialWordRegex = makeRegex(#"ریال|\brial\b|\birr\b"#)
    private static let dottedThousandsRegex = makeRegex(#"^\d{1,3}(?:\.\d{3})+$"#)
    private static let multiSplitRegex = makeRegex(#"\n\s*\n\s*\n|^-{3,}$"#, options: [.anchorsMatchLines])

    private static func makeRegex(
        _ pattern: String,
        options: NSRegularExpression.Options = [.caseInsensitive]
    ) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: options)
    }

    private static func matches(_ regex: NSRegularExpression, in text: String) -> Bool {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, options: [], range: range) != nil
    }

    private static func replacing(_ regex: NSRegularExpression, in text: String, with template: String) -> String {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: template)
    }

    private static func firstGroups(_ regex: NSRegularExpression, in text: String) -> [String]? {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let m = regex.firstMatch(in: text, options: [], range: range) else { return nil }
        return (0..<m.numberOfRanges).map { idx in
            let r = m.range(at: idx)
            guard r.location != NSNotFound, let sr = Range(r, in: text) else { return "" }
            return String(text[sr])
        }
    }

    private static func normalize(_ raw: String) -> String {
        var s = Formatters.toLatinDigits(raw)
        s = s.replacingOccurrences(of: "ي", with: "ی")
            .replacingOccurrences(of: "ك", with: "ک")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{2212}", with: "-")
            .replacingOccurrences(of: "\u{2013}", with: "-")
            .replacingOccurrences(of: "\u{2014}", with: "-")
        let strippedScalars = s.unicodeScalars.filter { sc in
            let v = sc.value
            if v == 0x200E || v == 0x200F { return false }
            if v >= 0x202A && v <= 0x202E { return false }
            if v >= 0x2066 && v <= 0x2069 { return false }
            return true
        }
        return String(String.UnicodeScalarView(strippedScalars))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseNumToken(_ token: String) -> Int64 {
        guard !token.isEmpty else { return 0 }
        var s = token
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "،", with: "")
            .replacingOccurrences(of: "٬", with: "")
            .replacingOccurrences(of: " ", with: "")
        if matches(dottedThousandsRegex, in: s) {
            s = s.replacingOccurrences(of: ".", with: "")
        } else if s.contains(".") {
            return 0
        }
        guard !s.isEmpty, s.allSatisfy({ $0 >= "0" && $0 <= "9" }), let val = Int64(s) else {
            return 0
        }
        return val
    }

    private static func detectBank(_ norm: String) -> String {
        for pat in banks {
            switch pat {
            case .literal(let needle, let label):
                if norm.contains(needle) { return label }
            case .regex(let pattern, let label):
                if matches(makeRegex(pattern), in: norm) { return label }
            }
        }
        return ""
    }

    private static func detectDate(_ norm: String) -> String {
        if let g = firstGroups(fullJalaliRegex, in: norm), g.count >= 4,
           let y = Int(g[1]), let m = Int(g[2]), let d = Int(g[3]),
           (1...12).contains(m), d >= 1, d <= JalaliCalendar.monthLength(year: y, month: m) {
            return JalaliCalendar.toGregorian(year: y, month: m, day: d)
        }
        if let g = firstGroups(shortJalaliRegex, in: norm), g.count >= 4,
           let yy = Int(g[1]), let m = Int(g[2]), let d = Int(g[3]) {
            let y = 1400 + yy
            if (1...12).contains(m), d >= 1, d <= JalaliCalendar.monthLength(year: y, month: m) {
                return JalaliCalendar.toGregorian(year: y, month: m, day: d)
            }
        }
        return JalaliCalendar.todayISO()
    }

    private static func detectUnit(matchUnit: String, norm: String, defaultUnit: CurrencyUnit) -> CurrencyUnit {
        let u = matchUnit.lowercased()
        if u.contains("تومان") || u.contains("تومن") || u.contains("toman") { return .toman }
        if u.contains("ریال") || u.contains("rial") || u.contains("irr") { return .rial }
        if matches(tomanWordRegex, in: norm) { return .toman }
        if matches(rialWordRegex, in: norm) { return .rial }
        return defaultUnit
    }

    private static func fnvHash(_ str: String) -> String {
        var h: UInt32 = 0x811C9DC5
        for u in str.utf16 {
            h ^= UInt32(u)
            h = h &* 0x01000193
        }
        return String(format: "%08x-%d", h, str.utf16.count)
    }

    /// Parses a single Iranian bank withdrawal SMS. Returns `nil` for OTPs, deposits, or non-bank messages.
    public static func parseBankWithdrawalSms(
        _ raw: String,
        defaultUnit: CurrencyUnit = .rial,
        lang: AppLanguage = .fa
    ) -> ParsedBankSms? {
        let norm = normalize(raw)
        guard !norm.isEmpty, !matches(otpRegex, in: norm) else { return nil }

        let body = replacing(balanceSegRegex, in: norm, with: " ")
        let hasNeg = matches(negAmtRegex, in: body)
        let hasWithdraw = matches(withdrawRegex, in: body)
        let hasDeposit = matches(depositRegex, in: body)
        guard hasWithdraw || hasNeg else { return nil }
        if hasDeposit && !matches(strongDebitRegex, in: body) && !hasNeg { return nil }

        var cleaned = replacing(stripDatesRegex, in: body, with: " ")
        cleaned = replacing(stripTimesRegex, in: cleaned, with: " ")
        cleaned = replacing(stripMaskedCardRegex, in: cleaned, with: " ")
        cleaned = replacing(stripLabeledIdsRegex, in: cleaned, with: " ")
        cleaned = replacing(stripLongIdsRegex, in: cleaned, with: " ")

        var rawVal: Int64 = 0
        var unitToken = ""
        for re in amountPatterns {
            guard let groups = firstGroups(re, in: cleaned), groups.count >= 2 else { continue }
            let val = parseNumToken(groups[1])
            if val >= 100 {
                rawVal = val
                unitToken = groups.count >= 3 ? groups[2] : ""
                break
            }
        }
        guard rawVal > 0 else { return nil }

        let unit = detectUnit(matchUnit: unitToken, norm: norm, defaultUnit: defaultUnit)
        let amountToman: Int64 = (unit == .rial)
            ? Int64((Double(rawVal) / 10.0).rounded())
            : rawVal
        guard amountToman >= 100 else { return nil }

        let bank = detectBank(norm)
        let dateISO = detectDate(norm)

        var noteParts: [String] = [bank.isEmpty ? L.t("sms_bank_default", lang: lang) : bank]
        if let cardGroups = firstGroups(cardLast4Regex, in: norm), cardGroups.count >= 2, !cardGroups[1].isEmpty {
            noteParts.append("*\(cardGroups[1])")
        }
        if let descLine = norm.split(separator: "\n")
            .map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) })
            .first(where: { $0.hasPrefix("خرید از") || $0.hasPrefix("پذیرنده") }) {
            noteParts.append(String(descLine.prefix(48)))
        }

        let compactForHash = norm.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return ParsedBankSms(
            amountToman: amountToman,
            dateISO: dateISO,
            bankName: bank,
            note: noteParts.joined(separator: " · "),
            hash: fnvHash(compactForHash),
            rawText: norm
        )
    }

    private static func matchAccountId(bankName: String, accounts: [Account]) -> Int64? {
        guard !accounts.isEmpty else { return nil }
        if !bankName.isEmpty {
            let key = bankName.replacingOccurrences(of: "بانک ", with: "")
            if let hit = accounts.first(where: {
                $0.nameFa.contains(key) || $0.nameEn.localizedCaseInsensitiveContains(key)
            }) {
                return hit.id
            }
        }
        return (accounts.first(where: { $0.kind == "card" }) ?? accounts.first)?.id
    }

    private static func splitChunks(_ text: String) -> [String] {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = multiSplitRegex.matches(in: text, options: [], range: range)
        guard !matches.isEmpty else { return [text] }
        var chunks: [String] = []
        var cursor = text.startIndex
        for m in matches {
            guard let r = Range(m.range, in: text) else { continue }
            let part = String(text[cursor..<r.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !part.isEmpty { chunks.append(part) }
            cursor = r.upperBound
        }
        let tail = String(text[cursor..<text.endIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { chunks.append(tail) }
        return chunks.isEmpty ? [text] : chunks
    }

    /// Parses one or more SMS messages and inserts valid bank withdrawals into `db` as incomplete transactions.
    public static func importSmsText(
        _ rawText: String,
        into db: FinanceDB,
        respectEnabledSetting: Bool = false
    ) -> SmsImportResult {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return SmsImportResult() }

        let settings = db.allSettings()
        if respectEnabledSetting && (settings["sms_enabled"] ?? "0") != "1" {
            return SmsImportResult(disabled: true)
        }
        let defaultUnit: CurrencyUnit = (settings["sms_unit"] == "toman") ? .toman : .rial
        let lang = AppLanguage(rawValue: settings["lang"] ?? "fa") ?? .fa
        let accounts = db.accounts(includeArchived: false)

        var chunks = splitChunks(trimmed)
        if chunks.count > 1 {
            let validCount = chunks.compactMap { parseBankWithdrawalSms($0, defaultUnit: defaultUnit, lang: lang) }.count
            if validCount < 2 {
                chunks = [trimmed]
            }
        }

        var added = 0
        var duplicate = 0
        var ignored = 0
        for chunk in chunks {
            guard let parsed = parseBankWithdrawalSms(chunk, defaultUnit: defaultUnit, lang: lang) else {
                ignored += 1
                continue
            }
            let accId = matchAccountId(bankName: parsed.bankName, accounts: accounts)
            if db.addIncompleteSmsTransaction(
                date: parsed.dateISO,
                amount: parsed.amountToman,
                accountId: accId,
                note: parsed.note,
                hash: parsed.hash,
                rawText: parsed.rawText
            ) != nil {
                added += 1
            } else {
                duplicate += 1
            }
        }
        return SmsImportResult(added: added, duplicate: duplicate, ignored: ignored, disabled: false)
    }

    /// Extracts an incoming SMS string from `financeios://sms?text=...`, `financeios://?sms=...`,
    /// or a `#sms=...` fragment. Returns `nil` for non-SMS URLs (such as `.db` files).
    public static func extractSmsPayload(from url: URL) -> String? {
        guard url.scheme?.lowercased() == customURLScheme else { return nil }
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            if let item = components.queryItems?.first(where: { $0.name == "text" || $0.name == "sms" }),
               let val = item.value,
               !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return val
            }
            if let frag = components.fragment, frag.hasPrefix("sms=") {
                let raw = String(frag.dropFirst(4))
                let decoded = raw.removingPercentEncoding ?? raw
                if !decoded.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return decoded
                }
            }
        }
        return nil
    }
}
