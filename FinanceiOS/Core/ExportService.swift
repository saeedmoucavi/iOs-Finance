import Foundation
import UIKit

/// Pure-Swift exporters for Excel (`.xlsx`), iPhone Calendar (`.ics`), printable HTML,
/// and native A4 PDF reports — zero third-party dependencies, exact parity with `FinanceWeb/js/export.js`.
public final class ExportService: Sendable {
    public init() {}

    // MARK: - File Naming

    public func fileStem(for report: ReportBundle) -> String {
        let startJ = JalaliCalendar.toJalali(report.startISO)
        let endJ = JalaliCalendar.toJalali(report.endISO)
        if startJ.month == 1 && endJ.month == 12 && endJ.day >= 29 {
            return "report-\(startJ.year)"
        }
        return String(format: "report-%d-%02d", startJ.year, startJ.month)
    }

    private func asciiJalaliDate(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "" }
        let j = JalaliCalendar.toJalali(iso)
        return String(format: "%d/%02d/%02d", j.year, j.month, j.day)
    }

    // MARK: - Uncompressed ZIP + CRC32 (for .xlsx)

    private static let crcTable: [UInt32] = {
        (0..<256).map { n -> UInt32 in
            var c = UInt32(n)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
    }()

    private static func crc32(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFFFFFF
        for b in data {
            let idx = Int((c ^ UInt32(b)) & 0xFF)
            c = crcTable[idx] ^ (c >> 8)
        }
        return c ^ 0xFFFFFFFF
    }

    private static func appendLE16(_ out: inout Data, _ v: UInt16) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
    }

    private static func appendLE32(_ out: inout Data, _ v: UInt32) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
    }

    private static func buildZip(entries: [(name: String, content: String)]) -> Data {
        var body = Data()
        var central = Data()
        var offset: UInt32 = 0

        for (name, content) in entries {
            let nameData = Data(name.utf8)
            let fileData = Data(content.utf8)
            let crc = crc32(fileData)
            let size = UInt32(fileData.count)
            let nameLen = UInt16(nameData.count)

            // Local file header (30 bytes)
            appendLE32(&body, 0x04034B50)
            appendLE16(&body, 20)     // version needed
            appendLE16(&body, 0x0800) // UTF-8 filename flag
            appendLE16(&body, 0)      // compression: store
            appendLE16(&body, 0)      // mod time
            appendLE16(&body, 0)      // mod date
            appendLE32(&body, crc)
            appendLE32(&body, size)
            appendLE32(&body, size)
            appendLE16(&body, nameLen)
            appendLE16(&body, 0)      // extra len
            body.append(nameData)
            body.append(fileData)

            // Central directory header (46 bytes)
            appendLE32(&central, 0x02014B50)
            appendLE16(&central, 20)     // version made by
            appendLE16(&central, 20)     // version needed
            appendLE16(&central, 0x0800) // UTF-8
            appendLE16(&central, 0)      // compression: store
            appendLE16(&central, 0)      // mod time
            appendLE16(&central, 0)      // mod date
            appendLE32(&central, crc)
            appendLE32(&central, size)
            appendLE32(&central, size)
            appendLE16(&central, nameLen)
            appendLE16(&central, 0)      // extra len
            appendLE16(&central, 0)      // comment len
            appendLE16(&central, 0)      // disk start
            appendLE16(&central, 0)      // internal attrs
            appendLE32(&central, 0)      // external attrs
            appendLE32(&central, offset)
            central.append(nameData)

            offset &+= 30 &+ UInt32(nameData.count) &+ size
        }

        let cdSize = UInt32(central.count)
        let count = UInt16(entries.count)

        // End of central directory (22 bytes)
        var eocd = Data()
        appendLE32(&eocd, 0x06054B50)
        appendLE16(&eocd, 0)
        appendLE16(&eocd, 0)
        appendLE16(&eocd, count)
        appendLE16(&eocd, count)
        appendLE32(&eocd, cdSize)
        appendLE32(&eocd, offset)
        appendLE16(&eocd, 0)

        var zip = Data()
        zip.reserveCapacity(body.count + central.count + eocd.count)
        zip.append(body)
        zip.append(central)
        zip.append(eocd)
        return zip
    }

    // MARK: - Excel (.xlsx)

    private enum CellValue {
        case empty
        case text(String)
        case int(Int64)
        case double(Double)
    }

    private struct SheetBuilder {
        let name: String
        let widths: [Int]
        var rows: [([CellValue], Int)] = []

        mutating func row(_ cells: [CellValue], style: Int = 0) {
            rows.append((cells, style))
        }
    }

    private static func xmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func colRef(_ index: Int) -> String {
        var n = index + 1
        var out = ""
        while n > 0 {
            let r = (n - 1) % 26
            out = String(UnicodeScalar(65 + r)!) + out
            n = (n - 1) / 26
        }
        return out
    }

    private static func renderSheetXML(_ sheet: SheetBuilder, isRTL: Bool) -> String {
        let rtlAttr = isRTL ? " rightToLeft=\"1\"" : ""
        var x = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
        <sheetViews><sheetView\(rtlAttr) workbookViewId="0"/></sheetViews><cols>
        """
        for (i, w) in sheet.widths.enumerated() {
            x += "<col min=\"\(i + 1)\" max=\"\(i + 1)\" width=\"\(w)\" customWidth=\"1\"/>"
        }
        x += "</cols><sheetData>"
        for (r, (cells, style)) in sheet.rows.enumerated() {
            let rowNum = r + 1
            x += "<row r=\"\(rowNum)\">"
            for (c, val) in cells.enumerated() {
                let ref = colRef(c) + String(rowNum)
                switch val {
                case .empty:
                    break
                case .int(let num):
                    let st = style == 1 ? 3 : 2
                    x += "<c r=\"\(ref)\" s=\"\(st)\"><v>\(num)</v></c>"
                case .double(let num):
                    let st = style == 1 ? 3 : 2
                    x += "<c r=\"\(ref)\" s=\"\(st)\"><v>\(num)</v></c>"
                case .text(let str):
                    if !str.isEmpty {
                        x += "<c r=\"\(ref)\" t=\"inlineStr\" s=\"\(style)\"><is><t xml:space=\"preserve\">\(xmlEscape(str))</t></is></c>"
                    }
                }
            }
            x += "</row>"
        }
        x += "</sheetData></worksheet>"
        return x
    }

    private static let xlsxStylesXML = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
    <numFmts count="1"><numFmt numFmtId="164" formatCode="#,##0"/></numFmts>
    <fonts count="3"><font><sz val="11"/><name val="Tahoma"/></font><font><b/><sz val="11"/><name val="Tahoma"/></font><font><b/><sz val="14"/><name val="Tahoma"/></font></fonts>
    <fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FFE6E9ED"/><bgColor indexed="64"/></patternFill></fill></fills>
    <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
    <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
    <cellXfs count="5"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
    <xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>
    <xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
    <xf numFmtId="164" fontId="1" fillId="2" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1"/>
    <xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs>
    <cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>
    """

    public func exportExcel(report r: ReportBundle, lang: AppLanguage, unit: CurrencyUnit) throws -> URL {
        let tr: (String) -> String = { L.t($0, lang: lang) }
        let disp: (Int64) -> Int64 = { unit.toDisplay($0) }

        var sheets: [SheetBuilder] = []

        // Sheet 1: Summary
        var s1 = SheetBuilder(name: tr("x_summary"), widths: [34, 22])
        s1.row([.text(tr("report_title"))], style: 4)
        s1.row([.text(tr("period")), .text(r.label)])
        s1.row([.text(tr("unit")), .text(unit.label(lang: lang))])
        s1.row([])
        s1.row([.text(tr("item")), .text(tr("amount"))], style: 1)
        s1.row([.text(tr("income")), .int(disp(r.totals.income))])
        s1.row([.text(tr("savings_withdrawal")), .int(disp(r.totals.savingsWithdrawal))])
        s1.row([.text(tr("expenses")), .int(disp(r.totals.expense))])
        s1.row([.text(tr("installments_paid")), .int(disp(r.totals.paidInstallments))])
        s1.row([.text(tr("installments_due")), .int(disp(r.totals.dueInstallments))])
        s1.row([.text(tr("balance")), .int(disp(r.totals.net))])
        s1.row([])
        s1.row([.text(tr("position")), .text(tr("amount"))], style: 1)
        s1.row([.text(tr("assets_total")), .int(disp(r.position.assets))])
        s1.row([.text(tr("final_total")), .int(disp(r.position.finalTotal))])
        s1.row([.text(tr("receivables")), .int(disp(r.position.receivable))])
        s1.row([.text(tr("payables")), .int(disp(r.position.payable))])
        s1.row([.text(tr("loan_debt")), .int(disp(r.position.loanDebt))])
        s1.row([.text(tr("net_worth")), .int(disp(r.position.netWorth))])
        sheets.append(s1)

        // Sheet 2: Categories
        var s2 = SheetBuilder(name: tr("x_categories"), widths: [28, 12, 18, 10])
        s2.row([.text(tr("category")), .text(tr("type")), .text(tr("amount")), .text(tr("percent"))], style: 1)
        for (list, kindKey) in [(r.expenseCategories, "expense"), (r.incomeCategories, "income")] {
            let total = max(Int64(1), list.reduce(Int64(0)) { $0 + $1.total })
            for c in list {
                let pct = ((Double(c.total) * 1000.0) / Double(total)).rounded() / 10.0
                s2.row([.text(c.displayName(lang: lang)), .text(tr(kindKey)), .int(disp(c.total)), .double(pct)])
            }
        }
        sheets.append(s2)

        // Sheet 3: Transactions
        var s3 = SheetBuilder(name: tr("x_transactions"), widths: [13, 10, 24, 16, 18, 34])
        s3.row([
            .text(tr("date")), .text(tr("type")), .text(tr("category")),
            .text(tr("method")), .text(tr("amount")), .text(tr("note"))
        ], style: 1)
        for tx in r.transactions {
            s3.row([
                .text(asciiJalaliDate(tx.date)),
                .text(tr(tx.kind.rawValue)),
                .text(tx.categoryDisplayName(lang: lang)),
                .text(tx.accountDisplayName(lang: lang)),
                .int(disp(tx.amount)),
                .text(tx.note)
            ])
        }
        for sw in r.savingsWithdrawals {
            s3.row([
                .text(asciiJalaliDate(sw.date)),
                .text(tr("savings_withdrawal")),
                .text(tr("savings_withdrawal")),
                .text(sw.accountDisplayName(lang: lang)),
                .int(disp(sw.amount)),
                .text(sw.note)
            ])
        }
        sheets.append(s3)

        // Sheet 4: Installments
        var s4 = SheetBuilder(name: tr("x_installments"), widths: [22, 8, 13, 18, 18, 13, 14])
        s4.row([
            .text(tr("lender")), .text(tr("number")), .text(tr("due_date")),
            .text(tr("amount")), .text(tr("paid_amount")), .text(tr("pay_date")), .text(tr("status"))
        ], style: 1)
        for i in r.dueInstallments {
            s4.row([
                .text(i.lender),
                .int(Int64(i.seq)),
                .text(asciiJalaliDate(i.dueDate)),
                .int(disp(i.amount)),
                .int(disp(i.paid)),
                .text(asciiJalaliDate(i.paidDate)),
                .text(tr(i.paid < i.amount ? "open" : "paid_check"))
            ])
        }
        sheets.append(s4)

        // Sheet 5: Loans
        var s5 = SheetBuilder(name: tr("x_loans"), widths: [22, 18, 10, 12, 18])
        s5.row([
            .text(tr("lender")), .text(tr("loan_total")), .text(tr("inst_count")),
            .text(tr("paid_count")), .text(tr("remaining"))
        ], style: 1)
        for l in r.loans {
            s5.row([
                .text(l.lender),
                .int(disp(l.totalAmount)),
                .int(Int64(l.totalCount)),
                .int(Int64(l.doneCount)),
                .int(disp(l.remaining))
            ])
        }
        sheets.append(s5)

        let sheetOverrides = sheets.indices.map { i in
            "<Override PartName=\"/xl/worksheets/sheet\(i + 1).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"
        }.joined()
        let contentTypes = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
        <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
        \(sheetOverrides)
        </Types>
        """

        let rootRels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
        """

        let sheetNodes = sheets.enumerated().map { (i, s) in
            let safeName = Self.xmlEscape(String(s.name.prefix(31)))
            return "<sheet name=\"\(safeName)\" sheetId=\"\(i + 1)\" r:id=\"rId\(i + 1)\"/>"
        }.joined()
        let workbookXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
        <bookViews><workbookView/></bookViews><sheets>\(sheetNodes)</sheets></workbook>
        """

        let sheetRels = sheets.indices.map { i in
            "<Relationship Id=\"rId\(i + 1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\(i + 1).xml\"/>"
        }.joined()
        let wbRels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        \(sheetRels)<Relationship Id="rId\(sheets.count + 1)" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
        </Relationships>
        """

        var entries: [(String, String)] = [
            ("[Content_Types].xml", contentTypes),
            ("_rels/.rels", rootRels),
            ("xl/workbook.xml", workbookXML),
            ("xl/_rels/workbook.xml.rels", wbRels),
            ("xl/styles.xml", Self.xlsxStylesXML)
        ]
        for (i, s) in sheets.enumerated() {
            entries.append(("xl/worksheets/sheet\(i + 1).xml", Self.renderSheetXML(s, isRTL: lang.isRTL)))
        }

        let zipData = Self.buildZip(entries: entries)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(fileStem(for: r)).xlsx")
        try zipData.write(to: url, options: .atomic)
        return url
    }

    // MARK: - iPhone Calendar (.ics)

    public func exportCalendar(
        openInstallments: [Installment],
        reminderDays: Int,
        lang: AppLanguage,
        unit: CurrencyUnit,
        faDigits: Bool
    ) throws -> URL {
        let days = max(1, min(15, reminderDays))
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT: 0)
        df.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        let stamp = df.string(from: Date())

        let icsEscape: (String) -> String = { s in
            s.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: ",", with: "\\,")
                .replacingOccurrences(of: ";", with: "\\;")
                .replacingOccurrences(of: "\n", with: "\\n")
        }

        var lines: [String] = [
            "BEGIN:VCALENDAR",
            "VERSION:2.0",
            "PRODID:-//Personal Finance Dashboard//FA",
            "CALSCALE:GREGORIAN",
            "METHOD:PUBLISH",
            "X-WR-CALNAME:\(L.t("notify_channel", lang: lang))"
        ]

        for inst in openInstallments {
            let d = inst.dueDate.replacingOccurrences(of: "-", with: "")
            let next = JalaliCalendar.shiftDays(inst.dueDate, by: 1).replacingOccurrences(of: "-", with: "")
            let seqStr = Formatters.digits(inst.seq, lang: lang, faDigits: faDigits)
            let moneyStr = Formatters.formatMoney(
                inst.remaining,
                unit: unit,
                lang: lang,
                faDigits: faDigits,
                withUnit: true
            )
                .replacingOccurrences(of: Formatters.lri, with: "")
                .replacingOccurrences(of: Formatters.pdi, with: "")
            let summary = L.t("ics_title", lang: lang, seqStr, inst.lender) + " · " + moneyStr

            lines.append(contentsOf: [
                "BEGIN:VEVENT",
                "UID:pfd-inst-\(inst.id)-\(d)@finance",
                "DTSTAMP:\(stamp)",
                "DTSTART;VALUE=DATE:\(d)",
                "DTEND;VALUE=DATE:\(next)",
                "SUMMARY:\(icsEscape(summary))",
                "TRANSP:TRANSPARENT",
                "BEGIN:VALARM",
                "ACTION:DISPLAY",
                "DESCRIPTION:\(icsEscape(inst.lender))",
                "TRIGGER:-P\(days - 1)DT15H",
                "END:VALARM",
                "BEGIN:VALARM",
                "ACTION:DISPLAY",
                "DESCRIPTION:\(icsEscape(inst.lender))",
                "TRIGGER:PT9H",
                "END:VALARM",
                "END:VEVENT"
            ])
        }
        lines.append("END:VCALENDAR")

        let text = lines.joined(separator: "\r\n") + "\r\n"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("installments.ics")
        try Data(text.utf8).write(to: url, options: .atomic)
        return url
    }

    // MARK: - Printable HTML & Native A4 PDF

    private static func htmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    public func buildReportHTML(
        report r: ReportBundle,
        lang: AppLanguage,
        unit: CurrencyUnit,
        faDigits: Bool
    ) -> String {
        let tr: (String) -> String = { L.t($0, lang: lang) }
        let money: (Int64) -> String = {
            Formatters.formatMoney($0, unit: unit, lang: lang, faDigits: faDigits)
        }
        let kv: [(String, Int64)] = [
            (tr("income"), r.totals.income),
            (tr("savings_withdrawal"), r.totals.savingsWithdrawal),
            (tr("expenses"), r.totals.expense),
            (tr("installments_paid"), r.totals.paidInstallments),
            (tr("installments_due"), r.totals.dueInstallments),
            (tr("balance"), r.totals.net),
            (tr("assets_total"), r.position.assets),
            (tr("final_total"), r.position.finalTotal),
            (tr("receivables"), r.position.receivable),
            (tr("payables"), r.position.payable),
            (tr("loan_debt"), r.position.loanDebt),
            (tr("net_worth"), r.position.netWorth)
        ]

        var body = """
        <div class="band">
          <h1>\(Self.htmlEscape(tr("report_title")))</h1>
          <div class="sub">\(Self.htmlEscape(r.label)) · \(Self.htmlEscape(unit.label(lang: lang)))</div>
        </div>
        <h3>\(Self.htmlEscape(tr("summary")))</h3>
        <div class="kv">
        \(kv.map { "<div><span>\(Self.htmlEscape($0.0))</span><b>\(Self.htmlEscape(money($0.1)))</b></div>" }.joined())
        </div>
        """

        if !r.expenseCategories.isEmpty {
            let total = max(Int64(1), r.expenseCategories.reduce(Int64(0)) { $0 + $1.total })
            let maxVal = max(Int64(1), r.expenseCategories.map(\.total).max() ?? 1)
            body += "<h3>\(Self.htmlEscape(tr("expenses_by_cat")))</h3><table>"
            for c in r.expenseCategories {
                let widthPct = (Double(c.total) / Double(maxVal)) * 100.0
                let sharePct = Int((Double(c.total) * 100.0 / Double(total)).rounded())
                let color = c.color.isEmpty ? "#BFC9CA" : c.color
                body += """
                <tr>
                  <td style="width:30%">\(Self.htmlEscape(c.displayName(lang: lang)))</td>
                  <td><div class="rbar" style="width:\(String(format: "%.1f", widthPct))%;background:\(Self.htmlEscape(color))"></div></td>
                  <td style="width:24%"><b>\(Self.htmlEscape(money(c.total)))</b> \(Self.htmlEscape(Formatters.formatPercent(sharePct, lang: lang, faDigits: faDigits)))</td>
                </tr>
                """
            }
            body += "</table>"
        }

        if !r.transactions.isEmpty || !r.savingsWithdrawals.isEmpty {
            body += """
            <h3>\(Self.htmlEscape(tr("x_transactions")))</h3>
            <table>
              <tr>
                <th>\(Self.htmlEscape(tr("date")))</th>
                <th>\(Self.htmlEscape(tr("type")))</th>
                <th>\(Self.htmlEscape(tr("category")))</th>
                <th>\(Self.htmlEscape(tr("method")))</th>
                <th>\(Self.htmlEscape(tr("amount")))</th>
                <th>\(Self.htmlEscape(tr("note")))</th>
              </tr>
            """
            for tx in r.transactions {
                body += """
                <tr>
                  <td>\(Self.htmlEscape(Formatters.formatDateShort(tx.date, lang: lang, faDigits: faDigits)))</td>
                  <td>\(Self.htmlEscape(tr(tx.kind.rawValue)))</td>
                  <td>\(Self.htmlEscape(tx.categoryDisplayName(lang: lang)))</td>
                  <td>\(Self.htmlEscape(tx.accountDisplayName(lang: lang)))</td>
                  <td>\(Self.htmlEscape(money(tx.amount)))</td>
                  <td>\(Self.htmlEscape(tx.note))</td>
                </tr>
                """
            }
            for sw in r.savingsWithdrawals {
                body += """
                <tr>
                  <td>\(Self.htmlEscape(Formatters.formatDateShort(sw.date, lang: lang, faDigits: faDigits)))</td>
                  <td>\(Self.htmlEscape(tr("savings_withdrawal")))</td>
                  <td>\(Self.htmlEscape(tr("savings_withdrawal")))</td>
                  <td>\(Self.htmlEscape(sw.accountDisplayName(lang: lang)))</td>
                  <td>\(Self.htmlEscape(money(sw.amount)))</td>
                  <td>\(Self.htmlEscape(sw.note))</td>
                </tr>
                """
            }
            body += "</table>"
        }

        if !r.dueInstallments.isEmpty {
            body += """
            <h3>\(Self.htmlEscape(tr("x_installments")))</h3>
            <table>
              <tr>
                <th>\(Self.htmlEscape(tr("lender")))</th>
                <th>\(Self.htmlEscape(tr("number")))</th>
                <th>\(Self.htmlEscape(tr("due_date")))</th>
                <th>\(Self.htmlEscape(tr("amount")))</th>
                <th>\(Self.htmlEscape(tr("paid_amount")))</th>
                <th>\(Self.htmlEscape(tr("status")))</th>
              </tr>
            """
            for inst in r.dueInstallments {
                body += """
                <tr>
                  <td>\(Self.htmlEscape(inst.lender))</td>
                  <td>\(Self.htmlEscape(Formatters.digits(inst.seq, lang: lang, faDigits: faDigits)))</td>
                  <td>\(Self.htmlEscape(Formatters.formatDateShort(inst.dueDate, lang: lang, faDigits: faDigits)))</td>
                  <td>\(Self.htmlEscape(money(inst.amount)))</td>
                  <td>\(Self.htmlEscape(money(inst.paid)))</td>
                  <td>\(Self.htmlEscape(tr(inst.paid < inst.amount ? "open" : "paid_check")))</td>
                </tr>
                """
            }
            body += "</table>"
        }

        return """
        <!doctype html>
        <html lang="\(lang.rawValue)" dir="\(lang.isRTL ? "rtl" : "ltr")">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width,initial-scale=1">
        <title>\(Self.htmlEscape(tr("report_title")))</title>
        <style>
          body { font-family: 'Vazirmatn', -apple-system, Tahoma, sans-serif; padding: 16px; color: #1E2330; font-size: 10.5pt; }
          .band { background: #1B1F26; color: #FFFFFF; border-radius: 14px; padding: 14px 18px; margin-bottom: 14px; }
          .band h1 { margin: 0 0 4px 0; font-size: 16pt; }
          .band .sub { opacity: 0.85; font-size: 10pt; }
          h3 { margin: 14px 0 6px; font-size: 12pt; }
          table { width: 100%; border-collapse: collapse; margin-bottom: 10px; }
          th { background: #F1F2F4; text-align: start; padding: 6px; font-size: 9pt; }
          td { border-bottom: 1px solid #E6E9ED; padding: 5px 6px; font-size: 9pt; }
          .kv { display: grid; grid-template-columns: 1fr 1fr; gap: 6px; }
          .kv div { background: #F5F6F8; border-radius: 8px; padding: 6px 10px; display: flex; justify-content: space-between; }
          .rbar { height: 9px; border-radius: 5px; }
        </style>
        </head>
        <body>\(body)</body>
        </html>
        """
    }

    public func exportHTMLReport(
        report r: ReportBundle,
        lang: AppLanguage,
        unit: CurrencyUnit,
        faDigits: Bool
    ) throws -> URL {
        let html = buildReportHTML(report: r, lang: lang, unit: unit, faDigits: faDigits)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(fileStem(for: r)).html")
        try Data(html.utf8).write(to: url, options: .atomic)
        return url
    }

    /// Renders a crisp multi-page A4 PDF matching `css/print.css` (14mm margins).
    @MainActor
    public func exportPDFReport(
        report r: ReportBundle,
        lang: AppLanguage,
        unit: CurrencyUnit,
        faDigits: Bool
    ) throws -> URL {
        let html = buildReportHTML(report: r, lang: lang, unit: unit, faDigits: faDigits)
        let formatter = UIMarkupTextPrintFormatter(markupText: html)
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(formatter, startingAtPageAt: 0)

        // A4 in points (210mm x 297mm @ 72dpi), 14mm margin (~39.685pt)
        let paperRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        let margin: CGFloat = 39.7
        let printableRect = paperRect.insetBy(dx: margin, dy: margin)
        renderer.setValue(NSValue(cgRect: paperRect), forKey: "paperRect")
        renderer.setValue(NSValue(cgRect: printableRect), forKey: "printableRect")

        let pageCount = max(1, renderer.numberOfPages)
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: pageCount))

        let pdfRenderer = UIGraphicsPDFRenderer(bounds: paperRect)
        let pdfData = pdfRenderer.pdfData { ctx in
            for pageIndex in 0..<pageCount {
                ctx.beginPage()
                renderer.drawPage(at: pageIndex, in: ctx.pdfContextBounds)
            }
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(fileStem(for: r)).pdf")
        try pdfData.write(to: url, options: .atomic)
        return url
    }
}
