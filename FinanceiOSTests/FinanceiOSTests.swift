import XCTest
import SQLite3
@testable import FinanceiOS

final class FinanceiOSTests: XCTestCase {

    // MARK: - 1. JalaliCalendar Tests

    func testJalaliBalanceStartAndBoundaryDates() {
        XCTAssertEqual(JalaliCalendar.balanceStartISO, "2026-09-23")
        XCTAssertEqual(JalaliCalendar.toGregorian(year: 1405, month: 7, day: 1), "2026-09-23")
        XCTAssertEqual(JalaliCalendar.toJalali("2026-09-23"), JalaliDate(year: 1405, month: 7, day: 1))

        // Leap year 1403 boundary (Nowruz 1403 -> Esfand 30 -> Nowruz 1404)
        XCTAssertEqual(JalaliCalendar.toGregorian(year: 1403, month: 1, day: 1), "2024-03-20")
        XCTAssertEqual(JalaliCalendar.toGregorian(year: 1403, month: 12, day: 30), "2025-03-20")
        XCTAssertEqual(JalaliCalendar.toJalali("2025-03-20"), JalaliDate(year: 1403, month: 12, day: 30))

        // Non-leap year 1404 boundary (Esfand 29 -> Nowruz 1405)
        XCTAssertEqual(JalaliCalendar.toGregorian(year: 1404, month: 1, day: 1), "2025-03-21")
        XCTAssertEqual(JalaliCalendar.toGregorian(year: 1404, month: 12, day: 29), "2026-03-20")
        XCTAssertEqual(JalaliCalendar.toGregorian(year: 1405, month: 1, day: 1), "2026-03-21")
        XCTAssertEqual(JalaliCalendar.toJalali("2026-03-21"), JalaliDate(year: 1405, month: 1, day: 1))
    }

    func testJalaliLeapYearsAndMonthLengths() {
        XCTAssertTrue(JalaliCalendar.isLeap(year: 1399))
        XCTAssertTrue(JalaliCalendar.isLeap(year: 1403))
        XCTAssertFalse(JalaliCalendar.isLeap(year: 1404))
        XCTAssertFalse(JalaliCalendar.isLeap(year: 1405))
        XCTAssertTrue(JalaliCalendar.isLeap(year: 1408))

        XCTAssertEqual(JalaliCalendar.monthLength(year: 1404, month: 1), 31)
        XCTAssertEqual(JalaliCalendar.monthLength(year: 1404, month: 6), 31)
        XCTAssertEqual(JalaliCalendar.monthLength(year: 1404, month: 7), 30)
        XCTAssertEqual(JalaliCalendar.monthLength(year: 1404, month: 11), 30)
        XCTAssertEqual(JalaliCalendar.monthLength(year: 1403, month: 12), 30)
        XCTAssertEqual(JalaliCalendar.monthLength(year: 1404, month: 12), 29)
    }

    func testJalaliWeekdaysAddMonthsAndClampDay() {
        // Saturday-first Iranian week: 0=Sat, 4=Wed, 6=Fri
        XCTAssertEqual(JalaliCalendar.weekdaySatFirst("2026-03-21"), 0) // Saturday
        XCTAssertEqual(JalaliCalendar.weekdaySatFirst("2026-09-23"), 4) // Wednesday
        XCTAssertEqual(JalaliCalendar.weekdaySatFirst("2026-03-20"), 6) // Friday

        let nextYear = JalaliCalendar.addMonths(year: 1405, month: 12, delta: 1)
        XCTAssertEqual(nextYear.year, 1406)
        XCTAssertEqual(nextYear.month, 1)

        let prevYear = JalaliCalendar.addMonths(year: 1405, month: 1, delta: -1)
        XCTAssertEqual(prevYear.year, 1404)
        XCTAssertEqual(prevYear.month, 12)

        XCTAssertEqual(JalaliCalendar.clampDay(year: 1403, month: 12, day: 31), 30)
        XCTAssertEqual(JalaliCalendar.clampDay(year: 1404, month: 12, day: 31), 29)
        XCTAssertEqual(JalaliCalendar.clampDay(year: 1405, month: 6, day: 31), 31)
        XCTAssertEqual(JalaliCalendar.clampDay(year: 1405, month: 7, day: 31), 30)
        XCTAssertEqual(JalaliCalendar.clampDay(year: 1405, month: 1, day: 0), 1)

        XCTAssertEqual(JalaliCalendar.shiftDays("2026-09-23", by: 7), "2026-09-30")
        XCTAssertEqual(JalaliCalendar.shiftDays("2026-09-23", by: -1), "2026-09-22")
        XCTAssertEqual(JalaliCalendar.daysBetween(from: "2026-09-23", to: "2026-10-03"), 10)
        XCTAssertEqual(JalaliCalendar.daysBetween(from: "2026-10-03", to: "2026-09-23"), -10)
    }

    func testTehranDateConversion() {
        // 2026-09-22T20:30:00Z + 03:30 = 2026-09-23T00:00:00 Tehran
        let formatter = ISO8601DateFormatter()
        let midnightTehran = formatter.date(from: "2026-09-22T20:30:00Z")!
        let oneSecBefore = formatter.date(from: "2026-09-22T20:29:59Z")!
        XCTAssertEqual(JalaliCalendar.tehranDateISO(milliseconds: midnightTehran.timeIntervalSince1970 * 1000.0), "2026-09-23")
        XCTAssertEqual(JalaliCalendar.tehranDateISO(milliseconds: oneSecBefore.timeIntervalSince1970 * 1000.0), "2026-09-22")
    }

    // MARK: - 2. Formatters Tests

    func testDigitNormalizationAndParsing() {
        XCTAssertEqual(Formatters.toPersianDigits("0123456789"), "۰۱۲۳۴۵۶۷۸۹")
        XCTAssertEqual(Formatters.toLatinDigits("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩"), "01234567890123456789")

        XCTAssertEqual(Formatters.parseDisplayAmount("۱,۲۵۰,۰۰۰", unit: .toman), 1_250_000)
        XCTAssertEqual(Formatters.parseDisplayAmount("۱۲,۵۰۰,۰۰۰", unit: .rial), 1_250_000)
        XCTAssertEqual(Formatters.parseDisplayAmount("١٢٣٤٥", unit: .toman), 12_345)

        XCTAssertEqual(Formatters.parseDecimal("۲٫۷۵"), 2.75, accuracy: 0.0001)
        XCTAssertEqual(Formatters.parseDecimal("0.0025"), 0.0025, accuracy: 0.00001)
        XCTAssertEqual(Formatters.parseDecimal("12,5"), 12.5, accuracy: 0.0001)
    }

    func testMoneyBiDiAndCompactFormatting() {
        let faPos = Formatters.formatMoney(1_500_000, unit: .toman, lang: .fa, faDigits: true, withUnit: true)
        XCTAssertEqual(faPos, "\u{2066}۱,۵۰۰,۰۰۰\u{2069} تومان")

        let faNeg = Formatters.formatMoney(-500_000, unit: .toman, lang: .fa, faDigits: true)
        XCTAssertEqual(faNeg, "\u{2066}\u{2212}۵۰۰,۰۰۰\u{2069}")

        let enRial = Formatters.formatMoney(250_000, unit: .rial, lang: .en, faDigits: false, signed: true, withUnit: true)
        XCTAssertEqual(enRial, "\u{2066}+2,500,000\u{2069} Rial")

        let faZero = Formatters.formatMoney(0, unit: .toman, lang: .fa, faDigits: true)
        XCTAssertEqual(faZero, "۰")

        XCTAssertEqual(Formatters.formatCompact(1_200_000, unit: .toman, lang: .fa, faDigits: true), "۱٫۲ میلیون")
        XCTAssertEqual(Formatters.formatCompact(2_000_000, unit: .toman, lang: .fa, faDigits: true), "۲ میلیون")
        XCTAssertEqual(Formatters.formatCompact(3_500_000_000, unit: .toman, lang: .fa, faDigits: true), "۳٫۵ میلیارد")
        XCTAssertEqual(Formatters.formatCompact(1_500_000, unit: .toman, lang: .en, faDigits: false), "1.5M")
        XCTAssertEqual(Formatters.formatCompact(-2_500_000, unit: .toman, lang: .en, faDigits: false), "\u{2066}\u{2212}2.5\u{2069}M")
    }

    func testPercentQuantityAndDateFormatting() {
        XCTAssertEqual(Formatters.formatPercent(45, lang: .fa, faDigits: true), "۴۵٪")
        XCTAssertEqual(Formatters.formatPercent(45, lang: .en, faDigits: false), "45%")
        XCTAssertEqual(Formatters.formatPercent(12.34, lang: .fa, faDigits: true, fractionDigits: 2), "۱۲٫۳۴٪")

        XCTAssertEqual(Formatters.formatQuantity(1.25, lang: .fa, faDigits: true), "۱٫۲۵")
        XCTAssertEqual(Formatters.formatQuantity(0.005, lang: .en, faDigits: false), "0.005")

        XCTAssertEqual(Formatters.formatDateLong("2026-09-23", lang: .fa, faDigits: true), "۱ مهر ۱۴۰۵")
        XCTAssertEqual(Formatters.formatDateShort("2026-09-23", lang: .fa, faDigits: true), "۱۴۰۵/۰۷/۰۱")
        XCTAssertEqual(Formatters.formatDayMonth("2026-09-23", lang: .en, faDigits: false), "1 Mehr")
        XCTAssertEqual(Formatters.formatRelativeDay("2026-09-23", lang: .fa, faDigits: true, todayISO: "2026-09-23"), "امروز · ۱ مهر")
        XCTAssertEqual(Formatters.formatRelativeDay("2026-09-22", lang: .fa, faDigits: true, todayISO: "2026-09-23"), "دیروز · ۳۱ شهریور")
    }

    // MARK: - 3. Strings Tests

    func testStringsLocalizationAndPositionalFormatting() {
        XCTAssertEqual(L.t("app_title", lang: .fa), "داشبورد مالی")
        XCTAssertEqual(L.t("app_title", lang: .en), "Finance Dashboard")
        XCTAssertEqual(L.t("paid_of", lang: .fa, "۳", "۱۲"), "۳ از ۱۲ قسط پرداخت شده")
        XCTAssertEqual(L.t("paid_of", lang: .en, "3", "12"), "3 of 12 installments paid")
        XCTAssertEqual(L.t("days_left", lang: .en, "5"), "5 days left")
        XCTAssertEqual(L.t("ics_title", lang: .en, "2", "Mellat"), "Installment 2 · Mellat")

        // Verify all native iOS keys exist and do not fall back to raw key
        let nativeKeys = [
            "bio_lock", "bio_lock_sub", "bio_reason",
            "notifications_enable", "notifications_enabled", "notifications_denied",
            "face_id", "touch_id"
        ]
        for key in nativeKeys {
            XCTAssertNotEqual(L.t(key, lang: .fa), key, "Missing fa key: \(key)")
            XCTAssertNotEqual(L.t(key, lang: .en), key, "Missing en key: \(key)")
        }
    }

    // MARK: - 4. FinanceDB Tests

    func testDatabaseSeededDefaultsAndSchemaV3() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("pfd-schema-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let dbURL = tempDir.appendingPathComponent("schema.db")
        let db = try FinanceDB(url: dbURL)
        XCTAssertEqual(db.categories(kind: .expense).count, 12)
        XCTAssertEqual(db.categories(kind: .income).count, 4)
        XCTAssertEqual(db.categories().count, 16)
        XCTAssertEqual(db.accounts().count, 2)

        let settings = db.allSettings()
        XCTAssertEqual(settings["lang"], "fa")
        XCTAssertEqual(settings["unit"], "toman")
        XCTAssertEqual(settings["fa_digits"], "1")
        XCTAssertEqual(settings["reminder_days"], "3")
        XCTAssertEqual(settings["schema_version"], "3")

        // Verify all 11 tables and 6 indexes exist in sqlite_master
        var handle: OpaquePointer?
        XCTAssertEqual(sqlite3_open_v2(dbURL.path, &handle, SQLITE_OPEN_READONLY, nil), SQLITE_OK)
        defer { if let handle { sqlite3_close_v2(handle) } }

        func masterNames(type: String) -> Set<String> {
            var stmt: OpaquePointer?
            var out = Set<String>()
            let sql = "SELECT name FROM sqlite_master WHERE type='\(type)' AND name NOT LIKE 'sqlite_%'"
            if sqlite3_prepare_v2(handle, sql, -1, &stmt, nil) == SQLITE_OK, let stmt {
                defer { sqlite3_finalize(stmt) }
                while sqlite3_step(stmt) == SQLITE_ROW {
                    if let p = sqlite3_column_text(stmt, 0) { out.insert(String(cString: p)) }
                }
            }
            return out
        }

        let expectedTables: Set<String> = [
            "settings", "categories", "accounts", "transactions", "loans",
            "installments", "assets", "asset_history", "debts", "prices", "price_history",
            "savings_withdrawals", "sms_imports"
        ]
        let expectedIndexes: Set<String> = [
            "idx_tx_date", "idx_tx_kind", "idx_inst_due",
            "idx_inst_loan", "idx_debt_dir", "idx_hist_asset",
            "idx_sw_date", "idx_sms_tx"
        ]
        XCTAssertEqual(masterNames(type: "table"), expectedTables)
        XCTAssertEqual(masterNames(type: "index"), expectedIndexes)
    }

    func testTransactionsTotalsRolloverAndTopSlices() throws {
        let db = try FinanceDB(inMemory: true)
        let expCats = db.categories(kind: .expense)
        let incCats = db.categories(kind: .income)
        let acc = db.accounts().first!

        // Mehr 1405 (2026-09-23 .. 2026-10-22)
        let txId = db.addTransaction(kind: .income, date: "2026-09-25", amount: 50_000_000, categoryId: incCats[0].id, accountId: acc.id, note: "Salary")
        XCTAssertGreaterThan(txId, 0)
        // Add 6 distinct expense categories to test top-4 + "Others" collapsing
        for i in 0..<6 {
            db.addTransaction(kind: .expense, date: "2026-09-26", amount: Int64((6 - i) * 1_000_000), categoryId: expCats[i].id, accountId: acc.id, note: "Exp \(i)")
        }
        // Total Mehr expense = 6+5+4+3+2+1 = 21M; Mehr net = 50M - 21M = 29M
        let mehrRoll = db.rolloverBalance(year: 1405, month: 7)
        XCTAssertEqual(mehrRoll.carry, 0)
        XCTAssertEqual(mehrRoll.current.income, 50_000_000)
        XCTAssertEqual(mehrRoll.current.expense, 21_000_000)
        XCTAssertEqual(mehrRoll.balance, 29_000_000)

        let (ms, me) = JalaliCalendar.monthRange(year: 1405, month: 7)
        let slices = db.topExpenseSlices(start: ms, end: me)
        XCTAssertEqual(slices.count, 5)
        XCTAssertTrue(slices.last?.isOthers == true)
        XCTAssertEqual(slices.last?.total, 3_000_000) // 2M + 1M collapsed

        // Aban 1405 (2026-10-23 .. 2026-11-21)
        db.addTransaction(kind: .expense, date: "2026-10-25", amount: 9_000_000, categoryId: expCats[0].id, accountId: acc.id, note: "Aban exp")
        let abanRoll = db.rolloverBalance(year: 1405, month: 8)
        XCTAssertEqual(abanRoll.carry, 29_000_000)
        XCTAssertEqual(abanRoll.current.net, -9_000_000)
        XCTAssertEqual(abanRoll.balance, 20_000_000)
        XCTAssertEqual(abanRoll.previousExpense, 21_000_000)

        // Update & delete transaction
        db.updateTransaction(id: txId, kind: .income, date: "2026-09-25", amount: 60_000_000, categoryId: incCats[0].id, accountId: acc.id, note: "Salary+")
        XCTAssertEqual(db.transaction(id: txId)?.amount, 60_000_000)
        db.deleteTransaction(id: txId)
        XCTAssertNil(db.transaction(id: txId))
    }

    func testLoanScheduleRemainderPayRebuildAndUndo() throws {
        // Bahman 1404 (30d) -> Esfand 1404 (29d non-leap) -> Farvardin 1405 (31d) with dueDay = 31
        let sched = FinanceDB.buildSchedule(total: 10_000_000, count: 3, firstDueISO: "2026-01-21", dueDay: 31)
        XCTAssertEqual(sched.count, 3)
        XCTAssertEqual(sched[0].dueDate, "2026-02-19") // 1404-11-30
        XCTAssertEqual(sched[1].dueDate, "2026-03-20") // 1404-12-29
        XCTAssertEqual(sched[2].dueDate, "2026-04-20") // 1405-01-31
        XCTAssertEqual(sched[0].amount, 3_333_333)
        XCTAssertEqual(sched[1].amount, 3_333_333)
        XCTAssertEqual(sched[2].amount, 3_333_334)
        XCTAssertEqual(sched.reduce(Int64(0)) { $0 + $1.amount }, 10_000_000)

        let db = try FinanceDB(inMemory: true)
        let loanId = db.createLoan(
            lender: "بانک ملت",
            total: 10_000_000,
            count: 3,
            dueDay: 31,
            firstDue: "2026-01-21",
            taken: "2026-01-01",
            note: ""
        )
        let insts = db.installments(loanId: loanId)
        XCTAssertEqual(insts.count, 3)

        // Pay installment 1 in full
        db.payInstallment(id: insts[0].id, paid: insts[0].amount, date: "2026-02-19", accountId: nil, note: "paid 1")
        XCTAssertEqual(db.installment(id: insts[0].id)?.isPaid, true)

        // Rebuild loan to 4 installments of 2,500,000 -> seq 1 payment preserved and clamped to 2,500,000!
        db.updateLoan(
            id: loanId,
            lender: "بانک ملت",
            total: 10_000_000,
            count: 4,
            dueDay: 31,
            firstDue: "2026-01-21",
            taken: "2026-01-01",
            note: "updated",
            archived: false,
            rebuild: true
        )
        let rebuilt = db.installments(loanId: loanId)
        XCTAssertEqual(rebuilt.count, 4)
        XCTAssertEqual(rebuilt[0].paid, 2_500_000)
        XCTAssertEqual(rebuilt[0].paidDate, "2026-02-19")
        XCTAssertEqual(rebuilt[1].paid, 0)

        // Undo payment
        db.payInstallment(id: rebuilt[0].id, paid: 0, date: "2026-02-19", accountId: nil)
        let undone = db.installment(id: rebuilt[0].id)!
        XCTAssertEqual(undone.paid, 0)
        XCTAssertNil(undone.paidDate)
    }

    func testAssetsValuationHistoryAndValueSeries() throws {
        let db = try FinanceDB(inMemory: true)
        db.savePrices([
            MarketPrice(marketKey: "137121", title: "طلای ۱۸ عیار", toman: 4_000_000, changePct: -2.4, updatedAt: "2026-10-10T10:00:00Z")
        ])
        let loadedPrice = db.prices()["137121"]
        XCTAssertEqual(loadedPrice?.toman, 4_000_000)
        XCTAssertEqual(loadedPrice?.changePct ?? 0, -2.4, accuracy: 0.001)

        // Add market gold holding: 2.5g bought on 2026-10-06
        let goldId = db.addAsset(
            name: "طلای ۱۸ عیار",
            kind: .gold,
            amount: 10_000_000,
            note: "",
            marketKey: "137121",
            quantity: 2.5,
            since: "2026-10-06"
        )
        // Revalue with updated price 4,400,000 -> 2.5 * 4.4M = 11,000,000
        db.savePrices([
            MarketPrice(marketKey: "137121", title: "طلای ۱۸ عیار", toman: 4_400_000, changePct: 1.5, updatedAt: "2026-10-10T11:00:00Z")
        ])
        db.revalueAssets()
        XCTAssertEqual(db.asset(id: goldId)?.amount, 11_000_000)

        // Buy +0.5g -> qty 3.0g, amount 13,200,000, logs asset_history
        db.adjustAsset(id: goldId, delta: 0.5, date: "2026-10-10", note: "+0.5 g")
        XCTAssertEqual(db.asset(id: goldId)?.quantity ?? 0, 3.0, accuracy: 0.0001)
        XCTAssertEqual(db.asset(id: goldId)?.amount, 13_200_000)
        XCTAssertEqual(db.assetHistory(assetId: goldId).count, 2)

        // Daily price history + valueSeries(7 days ending 2026-10-10)
        db.savePriceHistory(marketKey: "137121", points: [
            PriceHistoryPoint(date: "2026-10-05", toman: 3_800_000),
            PriceHistoryPoint(date: "2026-10-06", toman: 4_000_000),
            PriceHistoryPoint(date: "2026-10-09", toman: 4_200_000)
        ])
        let series = db.valueSeries(days: 7, todayISO: "2026-10-10")
        XCTAssertEqual(series.points.count, 7)
        // 2026-10-04 and 2026-10-05 are before `since` (2026-10-06) -> value 0
        XCTAssertEqual(series.points[0].value, 0)
        XCTAssertEqual(series.points[1].value, 0)
        // 2026-10-06: 3.0 * 4,000,000 = 12,000,000
        XCTAssertEqual(series.points[2].value, 12_000_000)
        // Today (2026-10-10): live 3.0 * 4,400,000 = 13,200,000 (+10%)
        XCTAssertEqual(series.points.last?.value, 13_200_000)
        XCTAssertEqual(series.changePercent ?? 0, 10.0, accuracy: 0.01)
    }

    func testDebtsAndSettleClamping() throws {
        let db = try FinanceDB(inMemory: true)
        let recId = db.addDebt(direction: .receivable, counterparty: "علی", amount: 5_000_000, date: "2026-10-01", dueDate: "2026-11-01", note: "")
        _ = db.addDebt(direction: .payable, counterparty: "رضا", amount: 2_000_000, date: "2026-10-01", dueDate: nil, note: "")

        XCTAssertEqual(db.debtTotals().net, 3_000_000)

        // Overflow clamp to 5,000,000
        db.settleDebt(id: recId, settled: 9_000_000, date: "2026-10-05")
        let settledRec = db.debts(direction: .receivable).first { $0.id == recId }
        XCTAssertEqual(settledRec?.settled, 5_000_000)
        XCTAssertEqual(settledRec?.settledDate, "2026-10-05")
        XCTAssertEqual(db.debtTotals().net, -2_000_000)

        // Negative clamp to 0 and nil settledDate
        db.settleDebt(id: recId, settled: -100, date: "2026-10-06")
        let resetRec = db.debts(direction: .receivable).first { $0.id == recId }
        XCTAssertEqual(resetRec?.settled, 0)
        XCTAssertNil(resetRec?.settledDate)
    }

    func testWALPatchingValidationAndExportImportRoundTrip() throws {
        // WAL header patching
        var fakeHeader = Data(repeating: 0, count: 32)
        fakeHeader[18] = 2
        fakeHeader[19] = 2
        let patched = FinanceDB.patchWALHeader(fakeHeader)
        XCTAssertEqual(patched[18], 1)
        XCTAssertEqual(patched[19], 1)

        XCTAssertFalse(FinanceDB.looksValid(data: Data("not a sqlite file".utf8)))

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("pfd-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let srcURL = tempDir.appendingPathComponent("src.db")
        let dstURL = tempDir.appendingPathComponent("dst.db")
        let srcDB = try FinanceDB(url: srcURL)
        srcDB.addTransaction(kind: .expense, date: "2026-10-01", amount: 750_000, categoryId: nil, accountId: nil, note: "Coffee")
        srcDB.createLoan(lender: "TestBank", total: 6_000_000, count: 2, dueDay: 10, firstDue: "2026-10-02", taken: "2026-09-02", note: "")

        let exportedURL = try srcDB.exportDatabaseCopy()
        defer { try? FileManager.default.removeItem(at: exportedURL) }
        let exportedData = try Data(contentsOf: exportedURL)
        XCTAssertTrue(FinanceDB.looksValid(data: exportedData))
        // Exported single-file copy must use rollback journal header (1) for FinanceWeb sql.js compatibility
        XCTAssertEqual(exportedData[18], 1)

        let dstDB = try FinanceDB(url: dstURL)
        try dstDB.importDatabase(from: exportedURL)
        XCTAssertEqual(dstDB.transactions(start: "2026-10-01", end: "2026-10-31").first?.note, "Coffee")
        XCTAssertEqual(dstDB.loans().first?.lender, "TestBank")

        let backupBeforeImport = tempDir.appendingPathComponent("finance.before-import.db")
        XCTAssertTrue(FileManager.default.fileExists(atPath: backupBeforeImport.path))
    }

    // MARK: - 5. MarketService Tests

    func testMarketCatalogAndGuessKey() {
        XCTAssertEqual(MarketService.catalog.count, 27)
        XCTAssertEqual(MarketService.items(in: .gold).count, 4)
        XCTAssertEqual(MarketService.items(in: .coin).count, 5)
        XCTAssertEqual(MarketService.items(in: .currency).count, 11)
        XCTAssertEqual(MarketService.items(in: .crypto).count, 7)
        XCTAssertTrue(MarketService.items(in: .crypto).allSatisfy(\.isUSD))
        XCTAssertEqual(MarketService.dollarKey, "137203")

        XCTAssertEqual(MarketService.guessKey(from: "ربع سکه"), "137140")
        XCTAssertEqual(MarketService.guessKey(from: "دلار"), "137203")
        XCTAssertEqual(MarketService.guessKey(from: "Bitcoin"), "398096")
        XCTAssertEqual(MarketService.guessKey(from: "طلای ۱۸ عیار"), "137121")
        XCTAssertNil(MarketService.guessKey(from: ""))
    }

    // MARK: - 6. ExportService & Security Hash Tests

    func testExportExcelICSAndHTMLReport() throws {
        let db = try FinanceDB(inMemory: true)
        db.addTransaction(kind: .income, date: "2026-09-25", amount: 15_000_000, categoryId: nil, accountId: nil, note: "Income")
        db.addTransaction(kind: .expense, date: "2026-09-26", amount: 3_000_000, categoryId: nil, accountId: nil, note: "Groceries")
        db.createLoan(lender: "بانک ملی", total: 4_000_000, count: 2, dueDay: 15, firstDue: "2026-10-07", taken: "2026-09-07", note: "")

        let (start, end) = JalaliCalendar.monthRange(year: 1405, month: 7)
        let bundle = db.reportBundle(start: start, end: end, label: "مهر ۱۴۰۵")
        let exporter = ExportService()

        // Excel (.xlsx) ZIP validation
        let xlsxURL = try exporter.exportExcel(report: bundle, lang: .fa, unit: .toman)
        defer { try? FileManager.default.removeItem(at: xlsxURL) }
        let xlsxData = try Data(contentsOf: xlsxURL)
        XCTAssertGreaterThan(xlsxData.count, 500)
        XCTAssertEqual([UInt8](xlsxData.prefix(4)), [0x50, 0x4B, 0x03, 0x04]) // PK\x03\x04
        let xlsxASCII = String(decoding: xlsxData, as: UTF8.self)
        XCTAssertTrue(xlsxASCII.contains("[Content_Types].xml"))
        XCTAssertTrue(xlsxASCII.contains("xl/workbook.xml"))
        XCTAssertTrue(xlsxASCII.contains("xl/worksheets/sheet1.xml"))
        XCTAssertTrue(xlsxASCII.contains("xl/worksheets/sheet5.xml"))
        XCTAssertTrue(xlsxASCII.contains("rightToLeft=\"1\""))

        // Calendar (.ics) validation
        let icsURL = try exporter.exportCalendar(
            openInstallments: db.openInstallments(),
            reminderDays: 3,
            lang: .fa,
            unit: .toman,
            faDigits: true
        )
        defer { try? FileManager.default.removeItem(at: icsURL) }
        let icsText = try String(contentsOf: icsURL, encoding: .utf8)
        XCTAssertTrue(icsText.contains("BEGIN:VCALENDAR\r\n"))
        XCTAssertTrue(icsText.contains("BEGIN:VEVENT\r\n"))
        XCTAssertTrue(icsText.contains("UID:pfd-inst-"))
        XCTAssertTrue(icsText.contains("TRIGGER:-P2DT15H\r\n"))
        XCTAssertTrue(icsText.contains("TRIGGER:PT9H\r\n"))
        XCTAssertTrue(icsText.contains("END:VCALENDAR\r\n"))

        // HTML Report validation
        let htmlURL = try exporter.exportHTMLReport(report: bundle, lang: .fa, unit: .toman, faDigits: true)
        defer { try? FileManager.default.removeItem(at: htmlURL) }
        let html = try String(contentsOf: htmlURL, encoding: .utf8)
        XCTAssertTrue(html.contains("dir=\"rtl\""))
        XCTAssertTrue(html.contains("گزارش مالی"))
        XCTAssertTrue(html.contains("مهر ۱۴۰۵"))
        XCTAssertTrue(html.contains("Groceries"))
    }

    func testSecuritySHA256SaltedHashDeterminism() {
        let h1 = SecurityService.sha256Hex(salt: "abc123", pin: "1234")
        let h2 = SecurityService.sha256Hex(salt: "abc123", pin: "1234")
        let h3 = SecurityService.sha256Hex(salt: "abc123", pin: "4321")
        XCTAssertEqual(h1.count, 64)
        XCTAssertEqual(h1, h2)
        XCTAssertNotEqual(h1, h3)
    }

    // MARK: - 7. Crystal Skins, Architectures, Asset Conversion & Savings Withdrawals Tests

    func testSkinsAndArchitecturesParity() {
        XCTAssertEqual(AppSkin.allCases.count, 16)
        XCTAssertEqual(AppSkin.crystalSkins.count, 9)
        XCTAssertEqual(AppSkin.classicSkins.count, 7)
        XCTAssertEqual(AppArch.allCases.count, 8)
        XCTAssertEqual(AppSkin.resolve(saved: "bento-graphite-steel", systemIsDark: false), .crystalGraphiteSteel)
        XCTAssertEqual(AppArch.resolve(saved: nil), .bentoLaunchpad)
    }

    func testAssetConversionToSavingsWithdrawalDoesNotPolluteIncome() throws {
        let db = try FinanceDB(inMemory: true)
        let today = "2026-10-05"
        let (ms, me) = JalaliCalendar.monthRange(year: 1405, month: 7)
        let bankAcc = db.accounts().first(where: { $0.kind == "card" })
        let salaryCat = db.categories(kind: .income).first

        db.addTransaction(kind: .income, date: today, amount: 20_000_000, categoryId: salaryCat?.id, accountId: bankAcc?.id, note: "Salary")
        db.savePrices([MarketPrice(marketKey: "137121", title: "gold18", toman: 6_000_000, changePct: 0, updatedAt: "2026-10-05T10:00:00Z")])
        let goldId = db.addAsset(name: "طلای ۱۸ عیار", kind: .gold, amount: 30_000_000, note: "", marketKey: "137121", quantity: 5, since: today)

        let swId = db.convertAssetToAccount(
            id: goldId,
            delta: 2,
            tomanAmount: 12_000_000,
            date: today,
            accountId: bankAcc?.id,
            assetNote: "−۲ گرم · تبدیل به حساب بانکی",
            txNote: "۲ گرم طلای ۱۸ عیار"
        )
        XCTAssertNotNil(swId)

        let tot = db.totals(start: ms, end: me)
        XCTAssertEqual(tot.income, 20_000_000)
        XCTAssertEqual(tot.savingsWithdrawal, 12_000_000)
        XCTAssertEqual(tot.net, 32_000_000)
        XCTAssertEqual(db.transactions(start: ms, end: me, kind: .income).count, 1)
        XCTAssertEqual(db.savingsWithdrawals(start: ms, end: me).count, 1)

        let updatedGold = db.asset(id: goldId)
        XCTAssertEqual(updatedGold?.quantity ?? 0, 3.0, accuracy: 0.0001)
        XCTAssertEqual(updatedGold?.amount, 18_000_000)

        if let swId {
            db.deleteSavingsWithdrawal(id: swId)
        }
        let afterDel = db.totals(start: ms, end: me)
        XCTAssertEqual(afterDel.savingsWithdrawal, 0)
        XCTAssertEqual(afterDel.net, 20_000_000)
    }

    // MARK: - 8. Bank SMS Parser & Incomplete Transaction Workflow Tests

    func testBankSmsParserIranianFormatsAndRejections() {
        let mellat = BankSmsService.parseBankWithdrawalSms(
            "بانک ملت\nبرداشت از حساب\nمبلغ: 2,500,000 ریال\nتاریخ: 1405/09/28\nمانده: 48,120,000 ریال",
            defaultUnit: .rial
        )
        XCTAssertEqual(mellat?.amountToman, 250_000)
        XCTAssertEqual(mellat?.bankName, "بانک ملت")

        let khavarmianeh = BankSmsService.parseBankWithdrawalSms(
            "بانک خاورمیانه\nبرداشت از حساب: 4,200,000 ریال\nمانده: 31,000,000 ریال",
            defaultUnit: .rial
        )
        XCTAssertEqual(khavarmianeh?.amountToman, 420_000)
        XCTAssertEqual(khavarmianeh?.bankName, "بانک خاورمیانه")

        let blu = BankSmsService.parseBankWithdrawalSms(
            "بلوبانک\nخرید از سوپرمارکت\nمبلغ: ۲۵۰٬۰۰۰ تومان\nبرداشت از حساب\nمانده: ۴٬۲۰۰٬۰۰۰ تومان",
            defaultUnit: .rial
        )
        XCTAssertEqual(blu?.amountToman, 250_000)
        XCTAssertEqual(blu?.bankName, "بلوبانک")

        XCTAssertNil(BankSmsService.parseBankWithdrawalSms("رمز پویا: 482910 مبلغ 1,500,000 ریال بانک ملت"))
        XCTAssertNil(BankSmsService.parseBankWithdrawalSms("بانک ملت\nواریز به حساب\nمبلغ: 5,000,000 ریال\nمانده: 20,000,000 ریال"))
        XCTAssertNil(BankSmsService.parseBankWithdrawalSms("سلام ساعت 5 میبینمت"))
    }

    func testBankSmsIncompleteTransactionImportAndCompletion() throws {
        let db = try FinanceDB(inMemory: true)
        let sms = "بانک سامان برداشت 3,400,000 ریال از حساب 812-100-1 مانده: 22,500,000 ریال"

        // Blocked when disabled
        let rDisabled = BankSmsService.importSmsText(sms, into: db, respectEnabledSetting: true)
        XCTAssertTrue(rDisabled.disabled)
        XCTAssertEqual(rDisabled.added, 0)

        // Enable & import
        db.setSetting("sms_enabled", value: "1")
        let r1 = BankSmsService.importSmsText(sms, into: db, respectEnabledSetting: true)
        XCTAssertEqual(r1.added, 1)
        XCTAssertEqual(db.pendingSmsCount(), 1)

        // Duplicate ignored
        let rDup = BankSmsService.importSmsText(sms, into: db, respectEnabledSetting: true)
        XCTAssertEqual(rDup.added, 0)
        XCTAssertEqual(rDup.duplicate, 1)

        // Complete by assigning category
        let pending = db.pendingSmsTransactions()
        XCTAssertEqual(pending.count, 1)
        XCTAssertNil(pending[0].categoryId)
        XCTAssertEqual(pending[0].amount, 340_000)
        XCTAssertTrue(db.isPendingSmsTx(id: pending[0].id))

        let expCat = db.categories(kind: .expense)[0]
        db.updateTransaction(
            id: pending[0].id,
            kind: .expense,
            date: pending[0].date,
            amount: pending[0].amount,
            categoryId: expCat.id,
            accountId: pending[0].accountId,
            note: pending[0].note
        )
        XCTAssertEqual(db.pendingSmsCount(), 0)
        XCTAssertFalse(db.isPendingSmsTx(id: pending[0].id))

        // URL scheme extraction
        let encoded = sms.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
        let url = URL(string: "financeios://sms?text=\(encoded)")!
        XCTAssertEqual(BankSmsService.extractSmsPayload(from: url), sms)
    }
}
