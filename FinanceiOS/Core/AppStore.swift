import Foundation
import Combine
import SwiftUI

// MARK: - View-Ready Aggregates

public struct HomeSummary: Sendable {
    public let today: JalaliDate
    public let balance: Int64
    public let carry: Int64
    public let totals: PeriodTotals
    public let previousExpense: Int64
    public let expenseDeltaPercent: Int?
    public let previousMonthName: String
    public let loanTotals: LoanTotals
    public let topExpenseSlices: [CategorySlice]
    public let upcomingInstallments: [UpcomingInstallment]
    public let needsBackupReminder: Bool
}

public struct TransactionDayGroup: Identifiable, Hashable, Sendable {
    public let date: String
    public let label: String
    public let items: [TransactionFeedItem]

    public var id: String { date }
}

public struct LoanPlanSummary: Sendable {
    public let isEmpty: Bool
    public let buckets: [LoanPlanBucket]
    public let total: Int64
    public let paid: Int64
    public let overdue: Int64
    public let upcoming: Int64
    public let count: Int
    public let doneCount: Int
    public let maxBucketTotal: Int64

    public var left: Int64 { overdue + upcoming }
    public var paidFraction: Double { total > 0 ? Double(paid) / Double(total) : 0 }
}

// MARK: - Modal Presentation Enums

public enum ActiveSheet: Identifiable, Hashable {
    case addTransaction(initialMode: Int, editing: Transaction?, pendingQueue: Bool = false)
    case assetForm(editing: Asset?)
    case assetConvert(Asset)
    case debtForm(editing: Debt?)
    case loanForm(editing: Loan?)
    case styleSheet
    case smsCapture
    case pinSetup

    public var id: String {
        switch self {
        case .addTransaction(let mode, let tx, let queue):
            return "add-\(mode)-\(tx?.id ?? -1)-\(queue ? 1 : 0)"
        case .assetForm(let a):
            return "asset-\(a?.id ?? -1)"
        case .assetConvert(let a):
            return "asset-convert-\(a.id)"
        case .debtForm(let d):
            return "debt-\(d?.id ?? -1)"
        case .loanForm(let l):
            return "loan-\(l?.id ?? -1)"
        case .styleSheet:
            return "style-sheet"
        case .smsCapture:
            return "sms-capture"
        case .pinSetup:
            return "pin-setup"
        }
    }
}

public enum ActiveDialog: Identifiable, Hashable {
    case payInstallment(Installment)
    case adjustAsset(Asset, sign: Int)
    case settleDebt(Debt)
    case bucketCap(index: Int)

    public var id: String {
        switch self {
        case .payInstallment(let i): return "pay-\(i.id)"
        case .adjustAsset(let a, let s): return "adj-\(a.id)-\(s)"
        case .settleDebt(let d): return "settle-\(d.id)"
        case .bucketCap(let idx): return "bucket-cap-\(idx)"
        }
    }
}

// MARK: - AppStore

@MainActor
public final class AppStore: ObservableObject {
    private enum DefaultsKey {
        static let theme = "pfd_theme"
        static let arch = "pfd_arch"
        static let clarity = "pfd_clarity"
        static let v8BentoMigrated = "pfd_v8_bento"
        static let bucketCaps = "pfd_bucket_caps"
        static let bioEnabled = "pfd_bio_enabled"
        static let notificationsEnabled = "pfd_notifications_enabled"
        static let lastBackup = "pfd_last_backup"
    }

    public let db: FinanceDB
    public let market: MarketService
    public let security: SecurityService
    public let exporter: ExportService

    private let defaults: UserDefaults

    // MARK: Published Core State
    @Published public private(set) var settings: AppSettings
    @Published public var selectedTab: RootTab = .home
    @Published public var navPath: [SubRoute] = []
    @Published public private(set) var revision: Int = 0

    // Lock & Lifecycle
    @Published public var isLocked: Bool = false
    @Published public var systemIsDark: Bool = false

    // Market State
    @Published public var isRefreshingMarket: Bool = false
    @Published public var isMarketOffline: Bool = false
    @Published public var lastMarketUpdate: Date? = nil

    // Toast & Modals
    @Published public var toastMessage: String? = nil
    @Published public var activeSheet: ActiveSheet? = nil
    @Published public var activeDialog: ActiveDialog? = nil
    @Published public var shareURL: URL? = nil
    @Published public var showImportPicker: Bool = false
    @Published public var pendingImportURL: URL? = nil
    @Published public var showImportConfirmation: Bool = false

    // Screen Filter & UI State (mirrors FinanceWeb/js/ui/state.js)
    @Published public var homeYear: Int
    @Published public var homeMonth: Int
    @Published public var homeHeroView: String = "tiles"
    @Published public var archWalletFront: Int = 0
    @Published public var archWalletTab: Int = 0
    @Published public var archChrFilter: String = "all"
    @Published public var archRingSel: Int = 0
    @Published public var archMosaicMode: String = "expense"
    @Published public var archMosaicSel: Int = 0
    @Published public var archPulseSel: Int = 0

    @Published public var txFilter: Int = 0
    @Published public var txYear: Int
    @Published public var txMonth: Int
    @Published public var txSearchQuery: String = ""
    @Published public var txSearching: Bool = false
    @Published public var txCategoryFilter: Int64? = nil

    @Published public var assetsPeriodIndex: Int = 1

    @Published public var showArchivedLoans: Bool = false
    @Published public var expandedLoanId: Int64? = nil
    @Published public var showAllInstallmentsLoanIds: Set<Int64> = []

    @Published public var loanPlanYearly: Bool = false
    @Published public var loanPlanYear: Int
    @Published public var expandedPlanBucketId: String? = nil

    @Published public var debtTab: DebtDirection = .receivable

    @Published public var reportYearly: Bool = false
    @Published public var reportYear: Int
    @Published public var reportMonth: Int

    @Published public var listsTab: Int = 0

    // Internal Timers / Tasks
    private var pendingImportData: Data? = nil
    private var toastTask: Task<Void, Never>?
    private var autoRefreshTask: Task<Void, Never>?
    private var assetsVisible: Bool = false
    private var backgroundedAt: Date? = nil
    private var hasBooted: Bool = false

    // MARK: - Init

    public init(
        db: FinanceDB? = nil,
        market: MarketService = MarketService(),
        security: SecurityService = SecurityService(),
        exporter: ExportService = ExportService(),
        defaults: UserDefaults = .standard
    ) {
        let resolvedDB: FinanceDB
        if let db {
            resolvedDB = db
        } else if let diskDB = try? FinanceDB() {
            resolvedDB = diskDB
        } else {
            resolvedDB = try! FinanceDB(inMemory: true)
        }

        self.db = resolvedDB
        self.market = market
        self.security = security
        self.exporter = exporter
        self.defaults = defaults

        let today = JalaliCalendar.today()
        self.homeYear = today.year
        self.homeMonth = today.month
        self.txYear = today.year
        self.txMonth = today.month
        self.loanPlanYear = today.year
        self.reportYear = today.year
        self.reportMonth = today.month

        self.settings = AppSettings()
        reloadSettings()
        self.isLocked = security.hasPIN
        self.lastMarketUpdate = MarketService.lastUpdateDate(prices: resolvedDB.prices())
        self.expandedLoanId = resolvedDB.loans(includeArchived: false).first?.id
    }

    // MARK: - Convenience Accessors & Formatting

    public var lang: AppLanguage { settings.lang }
    public var unit: CurrencyUnit { settings.unit }
    public var faDigits: Bool { settings.faDigits }
    public var skin: AppSkin { settings.skin }
    public var arch: AppArch { settings.arch }
    public var clarity: GlassClarity { settings.clarity }
    public var smsEnabled: Bool { settings.smsEnabled }
    public var smsUnit: CurrencyUnit { settings.smsUnit }
    public var hasPIN: Bool { security.hasPIN }
    public var availableBiometry: BiometryKind { security.availableBiometry() }

    public var biometryDisplayName: String {
        switch availableBiometry {
        case .faceID: return t("face_id")
        case .touchID: return t("touch_id")
        case .none: return t("bio_lock")
        }
    }

    public var needsBackupReminder: Bool {
        guard db.hasAnyTransactions() else { return false }
        let elapsed = Date().timeIntervalSince1970 - settings.lastBackupTimestamp
        return elapsed > 14.0 * 86400.0
    }

    public func t(_ key: String, _ args: String...) -> String {
        L.t(key, lang: lang, args: args)
    }

    public func money(_ toman: Int64, signed: Bool = false, withUnit: Bool = false) -> String {
        Formatters.formatMoney(toman, unit: unit, lang: lang, faDigits: faDigits, signed: signed, withUnit: withUnit)
    }

    public func compact(_ toman: Int64) -> String {
        Formatters.formatCompact(toman, unit: unit, lang: lang, faDigits: faDigits)
    }

    public func pct(_ value: Int) -> String {
        Formatters.formatPercent(value, lang: lang, faDigits: faDigits)
    }

    public func pct(_ value: Double, fractionDigits: Int? = nil) -> String {
        Formatters.formatPercent(value, lang: lang, faDigits: faDigits, fractionDigits: fractionDigits)
    }

    public func qty(_ value: Double) -> String {
        Formatters.formatQuantity(value, lang: lang, faDigits: faDigits)
    }

    public func num(_ value: Int) -> String {
        Formatters.digits(value, lang: lang, faDigits: faDigits)
    }

    public func num(_ value: Int64) -> String {
        Formatters.digits(value, lang: lang, faDigits: faDigits)
    }

    public func dateLong(_ iso: String) -> String {
        Formatters.formatDateLong(iso, lang: lang, faDigits: faDigits)
    }

    public func dateShort(_ iso: String) -> String {
        Formatters.formatDateShort(iso, lang: lang, faDigits: faDigits)
    }

    public func dayMonth(_ iso: String) -> String {
        Formatters.formatDayMonth(iso, lang: lang, faDigits: faDigits)
    }

    public func monthYear(year: Int, month: Int) -> String {
        Formatters.formatMonthYear(year: year, month: month, lang: lang, faDigits: faDigits)
    }

    public func relativeDay(_ iso: String) -> String {
        Formatters.formatRelativeDay(iso, lang: lang, faDigits: faDigits)
    }

    public func clock(_ date: Date) -> String {
        Formatters.formatClock(date, lang: lang, faDigits: faDigits)
    }

    // MARK: - Lifecycle & Timers

    public func onAppear() {
        guard !hasBooted else { return }
        hasBooted = true
        if db.assets().contains(where: { $0.isMarket }) {
            Task { await refreshMarket(showOfflineToast: false) }
        }
        if settings.notificationsEnabled {
            syncNotificationsInBackground()
        }
    }

    public func updateSystemColorScheme(_ colorScheme: ColorScheme) {
        let dark = (colorScheme == .dark)
        guard systemIsDark != dark else { return }
        systemIsDark = dark
        let resolved = AppSkin.resolve(saved: settings.themePreference, systemIsDark: dark)
        if settings.skin != resolved {
            settings.skin = resolved
        }
    }

    public func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background:
            backgroundedAt = Date()
            stopAutoRefresh()
        case .inactive:
            break
        case .active:
            if let bg = backgroundedAt, security.hasPIN, Date().timeIntervalSince(bg) > 30.0 {
                isLocked = true
                activeSheet = nil
                activeDialog = nil
            }
            backgroundedAt = nil
            bumpRevision()
            if assetsVisible && !isLocked {
                startAutoRefresh()
            }
        @unknown default:
            break
        }
    }

    public func setAssetsScreenVisible(_ visible: Bool) {
        assetsVisible = visible
        if visible && !isLocked {
            startAutoRefresh()
        } else {
            stopAutoRefresh()
        }
    }

    private func startAutoRefresh() {
        guard autoRefreshTask == nil else { return }
        autoRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if !self.assetsVisible || self.isLocked {
                    self.autoRefreshTask = nil
                    return
                }
                await self.refreshMarket(showOfflineToast: false)
                try? await Task.sleep(nanoseconds: 60_000_000_000)
            }
        }
    }

    private func stopAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = nil
    }

    public func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }

    private func bumpRevision() {
        revision &+= 1
    }

    // MARK: - Navigation & Modal Presenters

    public func selectTab(_ tab: RootTab) {
        selectedTab = tab
        navPath.removeAll()
    }

    public func push(_ route: SubRoute) {
        navPath.append(route)
    }

    public func pop() {
        if !navPath.isEmpty {
            navPath.removeLast()
        }
    }

    public func presentAddTransaction(mode: Int = 0, editing: Transaction? = nil, pendingQueue: Bool = false) {
        activeSheet = .addTransaction(initialMode: mode, editing: editing, pendingQueue: pendingQueue)
    }

    public func presentAssetForm(editing: Asset? = nil) {
        activeSheet = .assetForm(editing: editing)
    }

    public func presentConvertAsset(_ asset: Asset) {
        let hasVal = asset.isMarket ? asset.quantity > 0 : asset.amount > 0
        guard hasVal else { return }
        activeSheet = .assetConvert(asset)
    }

    public func presentAdjustAsset(_ asset: Asset, sign: Int) {
        activeDialog = .adjustAsset(asset, sign: sign)
    }

    public func presentStyleSheet() {
        activeSheet = .styleSheet
    }

    public func presentSmsCapture() {
        activeSheet = .smsCapture
    }

    public func presentBucketCapDialog(index: Int) {
        activeDialog = .bucketCap(index: index)
    }

    public func openPendingSmsQueue() {
        let pending = db.pendingSmsTransactions()
        guard let first = pending.first else {
            showToast(t("sms_none_pending"))
            return
        }
        activeSheet = .addTransaction(initialMode: 0, editing: first, pendingQueue: true)
    }

    public func openCategoryInTransactions(categoryId: Int64?) {
        txCategoryFilter = (categoryId != nil && categoryId! > 0) ? categoryId : nil
        txFilter = 0
        txYear = homeYear
        txMonth = homeMonth
        selectTab(.tx)
    }

    public func shiftHomeMonth(by delta: Int) {
        let (y, m) = JalaliCalendar.addMonths(year: homeYear, month: homeMonth, delta: delta)
        homeYear = y
        homeMonth = m
    }

    public func presentDebtForm(editing: Debt? = nil) {
        activeSheet = .debtForm(editing: editing)
    }

    public func presentSettleDebt(_ debt: Debt) {
        activeDialog = .settleDebt(debt)
    }

    public func presentLoanForm(editing: Loan? = nil) {
        activeSheet = .loanForm(editing: editing)
    }

    public func presentPayInstallment(_ inst: Installment) {
        activeDialog = .payInstallment(inst)
    }

    public func presentPayInstallment(id: Int64) {
        if let inst = db.installment(id: id) {
            activeDialog = .payInstallment(inst)
        }
    }

    public func presentPinSetup() {
        activeSheet = .pinSetup
    }

    // MARK: - Settings Persistence

    public func reloadSettings() {
        if !defaults.bool(forKey: DefaultsKey.v8BentoMigrated) {
            defaults.set(true, forKey: DefaultsKey.v8BentoMigrated)
            defaults.set(AppSkin.crystalGraphiteSteel.rawValue, forKey: DefaultsKey.theme)
            defaults.set(AppArch.bentoLaunchpad.rawValue, forKey: DefaultsKey.arch)
        }
        let map = db.allSettings()
        let lang = AppLanguage(rawValue: map["lang"] ?? "fa") ?? .fa
        let unit = CurrencyUnit(rawValue: map["unit"] ?? "toman") ?? .toman
        let faDigits = (map["fa_digits"] ?? "1") == "1"
        let reminderDays = max(1, min(15, Int(map["reminder_days"] ?? "3") ?? 3))
        let reminderOnStart = (map["reminder_on_start"] ?? "1") == "1"
        let animations = (map["animations"] ?? "1") == "1"
        let themePref = defaults.string(forKey: DefaultsKey.theme) ?? AppSkin.crystalGraphiteSteel.rawValue
        let resolvedSkin = AppSkin.resolve(saved: themePref, systemIsDark: systemIsDark)
        let arch = AppArch.resolve(saved: defaults.string(forKey: DefaultsKey.arch))
        let clarity = GlassClarity(rawValue: defaults.string(forKey: DefaultsKey.clarity) ?? "ultra") ?? .ultra
        let smsEnabled = (map["sms_enabled"] ?? "0") == "1"
        let smsUnit: CurrencyUnit = (map["sms_unit"] == "toman") ? .toman : .rial
        let bioEnabled = defaults.bool(forKey: DefaultsKey.bioEnabled)
        let notifEnabled = defaults.bool(forKey: DefaultsKey.notificationsEnabled)
        let lastBackup = defaults.double(forKey: DefaultsKey.lastBackup)

        settings = AppSettings(
            lang: lang,
            unit: unit,
            faDigits: faDigits,
            reminderDays: reminderDays,
            reminderOnStart: reminderOnStart,
            animations: animations,
            themePreference: themePref,
            skin: resolvedSkin,
            arch: arch,
            clarity: clarity,
            smsEnabled: smsEnabled,
            smsUnit: smsUnit,
            biometricLockEnabled: bioEnabled,
            notificationsEnabled: notifEnabled,
            lastBackupTimestamp: lastBackup
        )
    }

    public func setSkin(_ skin: AppSkin) {
        defaults.set(skin.rawValue, forKey: DefaultsKey.theme)
        settings.themePreference = skin.rawValue
        settings.skin = skin
    }

    public func setArch(_ arch: AppArch) {
        defaults.set(arch.rawValue, forKey: DefaultsKey.arch)
        settings.arch = arch
        bumpRevision()
    }

    public func setClarity(_ clarity: GlassClarity) {
        defaults.set(clarity.rawValue, forKey: DefaultsKey.clarity)
        settings.clarity = clarity
        bumpRevision()
    }

    public func setSmsEnabled(_ enabled: Bool) {
        db.setSetting("sms_enabled", value: enabled ? "1" : "0")
        settings.smsEnabled = enabled
        bumpRevision()
    }

    public func setSmsUnit(_ unit: CurrencyUnit) {
        db.setSetting("sms_unit", value: unit.rawValue)
        settings.smsUnit = unit
        bumpRevision()
    }

    public func bucketCaps() -> [Int: Int64] {
        guard let dict = defaults.dictionary(forKey: DefaultsKey.bucketCaps) else { return [:] }
        var out: [Int: Int64] = [:]
        for (k, v) in dict {
            if let idx = Int(k), let num = v as? NSNumber, num.int64Value > 0 {
                out[idx] = num.int64Value
            }
        }
        return out
    }

    public func setBucketCap(index: Int, toman: Int64) {
        var dict = defaults.dictionary(forKey: DefaultsKey.bucketCaps) ?? [:]
        if toman > 0 {
            dict[String(index)] = NSNumber(value: toman)
        } else {
            dict.removeValue(forKey: String(index))
        }
        defaults.set(dict, forKey: DefaultsKey.bucketCaps)
        bumpRevision()
    }

    public func setThemePreference(_ pref: String) {
        defaults.set(pref, forKey: DefaultsKey.theme)
        settings.themePreference = pref
        settings.skin = AppSkin.resolve(saved: pref, systemIsDark: systemIsDark)
    }

    public func setLanguage(_ lang: AppLanguage) {
        db.setSetting("lang", value: lang.rawValue)
        settings.lang = lang
        if settings.notificationsEnabled { syncNotificationsInBackground() }
        bumpRevision()
    }

    public func setUnit(_ unit: CurrencyUnit) {
        db.setSetting("unit", value: unit.rawValue)
        settings.unit = unit
        if settings.notificationsEnabled { syncNotificationsInBackground() }
        bumpRevision()
    }

    public func setFaDigits(_ enabled: Bool) {
        db.setSetting("fa_digits", value: enabled ? "1" : "0")
        settings.faDigits = enabled
        bumpRevision()
    }

    public func adjustReminderDays(by delta: Int) {
        let clamped = max(1, min(15, settings.reminderDays + delta))
        db.setSetting("reminder_days", value: String(clamped))
        settings.reminderDays = clamped
        if settings.notificationsEnabled { syncNotificationsInBackground() }
        bumpRevision()
    }

    public func setBiometricLock(_ enabled: Bool) {
        if enabled && availableBiometry == .none {
            showToast(t("bio_unavailable"))
            return
        }
        defaults.set(enabled, forKey: DefaultsKey.bioEnabled)
        settings.biometricLockEnabled = enabled
    }

    public func toggleNotifications() async {
        if settings.notificationsEnabled {
            defaults.set(false, forKey: DefaultsKey.notificationsEnabled)
            settings.notificationsEnabled = false
            await security.clearInstallmentReminders()
        } else {
            let granted = await security.requestNotificationAuthorization()
            if granted {
                defaults.set(true, forKey: DefaultsKey.notificationsEnabled)
                settings.notificationsEnabled = true
                await syncNotificationsNow()
                showToast(t("notifications_enabled"))
            } else {
                defaults.set(false, forKey: DefaultsKey.notificationsEnabled)
                settings.notificationsEnabled = false
                showToast(t("notifications_denied"))
            }
        }
    }

    private func syncNotificationsInBackground() {
        Task { await syncNotificationsNow() }
    }

    private func syncNotificationsNow() async {
        guard settings.notificationsEnabled else { return }
        let open = db.openInstallments()
        await security.scheduleInstallmentReminders(
            installments: open,
            reminderDays: settings.reminderDays,
            lang: lang,
            unit: unit,
            faDigits: faDigits
        )
    }

    // MARK: - Queries (Screen View Models)

    public func homeSummary() -> HomeSummary {
        let today = JalaliCalendar.today()
        let y = homeYear
        let m = homeMonth
        let (ms, me) = JalaliCalendar.monthRange(year: y, month: m)
        let (_, prevMonth) = JalaliCalendar.addMonths(year: y, month: m, delta: -1)
        let roll = db.rolloverBalance(year: y, month: m)
        let deltaPct: Int? = (roll.previousExpense > 0 && roll.current.expense > 0)
            ? Int((Double(roll.current.expense - roll.previousExpense) * 100.0 / Double(roll.previousExpense)).rounded())
            : nil
        return HomeSummary(
            today: JalaliDate(year: y, month: m, day: today.day),
            balance: roll.balance,
            carry: roll.carry,
            totals: roll.current,
            previousExpense: roll.previousExpense,
            expenseDeltaPercent: deltaPct,
            previousMonthName: JalaliCalendar.monthName(month: prevMonth, lang: lang),
            loanTotals: db.loanTotals(monthStart: ms, monthEnd: me),
            topExpenseSlices: db.topExpenseSlices(start: ms, end: me),
            upcomingInstallments: Array(db.upcomingInstallments(withinDays: 30).prefix(4)),
            needsBackupReminder: needsBackupReminder
        )
    }

    public func shiftTxMonth(by delta: Int) {
        let (y, m) = JalaliCalendar.addMonths(year: txYear, month: txMonth, delta: delta)
        txYear = y
        txMonth = m
    }

    public func transactionFeed() -> (groups: [TransactionDayGroup], totals: PeriodTotals) {
        let (start, end) = JalaliCalendar.monthRange(year: txYear, month: txMonth)
        let kind: TxKind? = txFilter == 1 ? .expense : (txFilter == 2 ? .income : nil)
        var entries: [TransactionFeedItem] = db.transactions(
            start: start,
            end: end,
            kind: kind,
            categoryId: txCategoryFilter
        ).map { .tx($0) }

        if txFilter == 0 && txCategoryFilter == nil {
            entries.append(contentsOf: db.savingsWithdrawals(start: start, end: end).map { .savingsWithdrawal($0) })
        }

        if txFilter != 2 && txCategoryFilter == nil {
            entries.append(contentsOf: db.paidInstallments(start: start, end: end).map { .installment($0) })
        }

        entries.sort { a, b in
            if a.date == b.date { return a.id > b.id }
            return a.date > b.date
        }

        let q = txSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            let ql = Formatters.toLatinDigits(q)
            let swTitle = t("savings_withdrawal")
            entries = entries.filter { item in
                switch item {
                case .tx(let tx):
                    return tx.note.localizedCaseInsensitiveContains(q)
                        || tx.categoryDisplayName(lang: lang).localizedCaseInsensitiveContains(q)
                        || String(tx.amount).contains(ql)
                case .savingsWithdrawal(let sw):
                    return sw.note.localizedCaseInsensitiveContains(q)
                        || swTitle.localizedCaseInsensitiveContains(q)
                        || String(sw.amount).contains(ql)
                case .installment(let inst):
                    return inst.lender.localizedCaseInsensitiveContains(q)
                }
            }
        }

        var groups: [TransactionDayGroup] = []
        var currentDate = ""
        var bucket: [TransactionFeedItem] = []
        for entry in entries {
            if entry.date != currentDate {
                if !bucket.isEmpty {
                    groups.append(TransactionDayGroup(
                        date: currentDate,
                        label: relativeDay(currentDate),
                        items: bucket
                    ))
                }
                currentDate = entry.date
                bucket = [entry]
            } else {
                bucket.append(entry)
            }
        }
        if !bucket.isEmpty {
            groups.append(TransactionDayGroup(
                date: currentDate,
                label: relativeDay(currentDate),
                items: bucket
            ))
        }

        return (groups, db.totals(start: start, end: end))
    }

    public func assets() -> [Asset] { db.assets() }
    public func assetsTotal() -> Int64 { db.assetsTotal() }
    public func marketPrices() -> [String: MarketPrice] { db.prices() }
    public func assetHistory(assetId: Int64) -> [AssetHistory] { db.assetHistory(assetId: assetId) }
    public func savingsWithdrawals(start: String, end: String) -> [SavingsWithdrawal] { db.savingsWithdrawals(start: start, end: end) }
    public func pendingSmsTransactions() -> [Transaction] { db.pendingSmsTransactions() }
    public func pendingSmsCount() -> Int { db.pendingSmsCount() }
    public func isPendingSmsTx(id: Int64) -> Bool { db.isPendingSmsTx(id: id) }

    public func assetValueSeries() -> AssetValueSeries {
        let idx = max(0, min(MarketService.periods.count - 1, assetsPeriodIndex))
        return db.valueSeries(days: MarketService.periods[idx])
    }

    public func loans() -> [Loan] { db.loans(includeArchived: showArchivedLoans) }
    public func installments(loanId: Int64) -> [Installment] { db.installments(loanId: loanId) }
    public func nextOpenInstallments() -> [Installment] { db.nextOpenInstallments() }

    public func loanTotalsCurrentMonth() -> LoanTotals {
        let today = JalaliCalendar.today()
        let (ms, me) = JalaliCalendar.monthRange(year: today.year, month: today.month)
        return db.loanTotals(monthStart: ms, monthEnd: me)
    }

    public func loanPlanSummary() -> LoanPlanSummary {
        let all = db.planInstallments()
        guard !all.isEmpty else {
            return LoanPlanSummary(
                isEmpty: true, buckets: [], total: 0, paid: 0, overdue: 0,
                upcoming: 0, count: 0, doneCount: 0, maxBucketTotal: 1
            )
        }

        let todayISO = JalaliCalendar.todayISO()
        let todayJ = JalaliCalendar.today()

        func aggregate(_ list: [Installment]) -> (total: Int64, paid: Int64, overdue: Int64, upcoming: Int64, done: Int) {
            var total: Int64 = 0
            var paid: Int64 = 0
            var overdue: Int64 = 0
            var upcoming: Int64 = 0
            var done = 0
            for i in list {
                let left = max(Int64(0), i.amount - i.paid)
                total += i.amount
                paid += min(i.paid, i.amount)
                if left == 0 {
                    done += 1
                } else if i.dueDate < todayISO {
                    overdue += left
                } else {
                    upcoming += left
                }
            }
            return (total, paid, overdue, upcoming, done)
        }

        var buckets: [LoanPlanBucket] = []
        let scopeList: [Installment]

        if loanPlanYearly {
            var byYear: [Int: [Installment]] = [:]
            var orderedYears: [Int] = []
            for i in all {
                let y = JalaliCalendar.toJalali(i.dueDate).year
                if byYear[y] == nil { orderedYears.append(y) }
                byYear[y, default: []].append(i)
            }
            orderedYears.sort()
            scopeList = all
            for y in orderedYears {
                let list = byYear[y] ?? []
                let agg = aggregate(list)
                buckets.append(LoanPlanBucket(
                    id: "\(y)",
                    year: y,
                    month: nil,
                    label: "\(t("year")) \(num(y))",
                    isCurrent: y == todayJ.year,
                    total: agg.total,
                    paid: agg.paid,
                    overdue: agg.overdue,
                    upcoming: agg.upcoming,
                    count: list.count,
                    doneCount: agg.done,
                    installments: list
                ))
            }
        } else {
            var byMonth = Array(repeating: [Installment](), count: 12)
            for i in all {
                let j = JalaliCalendar.toJalali(i.dueDate)
                if j.year == loanPlanYear && (1...12).contains(j.month) {
                    byMonth[j.month - 1].append(i)
                }
            }
            scopeList = byMonth.flatMap { $0 }
            for m in 1...12 {
                let list = byMonth[m - 1]
                let agg = aggregate(list)
                buckets.append(LoanPlanBucket(
                    id: "\(loanPlanYear)-\(m)",
                    year: loanPlanYear,
                    month: m,
                    label: JalaliCalendar.monthName(month: m, lang: lang),
                    isCurrent: loanPlanYear == todayJ.year && m == todayJ.month,
                    total: agg.total,
                    paid: agg.paid,
                    overdue: agg.overdue,
                    upcoming: agg.upcoming,
                    count: list.count,
                    doneCount: agg.done,
                    installments: list
                ))
            }
        }

        let scopeAgg = aggregate(scopeList)
        let maxBucket = max(Int64(1), buckets.map(\.total).max() ?? 1)
        return LoanPlanSummary(
            isEmpty: false,
            buckets: buckets,
            total: scopeAgg.total,
            paid: scopeAgg.paid,
            overdue: scopeAgg.overdue,
            upcoming: scopeAgg.upcoming,
            count: scopeList.count,
            doneCount: scopeAgg.done,
            maxBucketTotal: maxBucket
        )
    }

    public func debts(direction: DebtDirection) -> [Debt] { db.debts(direction: direction) }
    public func debtTotals() -> DebtTotals { db.debtTotals() }

    public func shiftReportPeriod(by delta: Int) {
        let monthsDelta = delta * (reportYearly ? 12 : 1)
        let (y, m) = JalaliCalendar.addMonths(year: reportYear, month: reportMonth, delta: monthsDelta)
        reportYear = y
        reportMonth = m
    }

    public func currentReportBundle() -> ReportBundle {
        let (start, end) = reportYearly
            ? JalaliCalendar.yearRange(year: reportYear)
            : JalaliCalendar.monthRange(year: reportYear, month: reportMonth)
        let label = reportYearly
            ? "\(t("year")) \(num(reportYear))"
            : monthYear(year: reportYear, month: reportMonth)
        return db.reportBundle(start: start, end: end, label: label)
    }

    public func categories(kind: TxKind? = nil, includeArchived: Bool = false) -> [Category] {
        db.categories(kind: kind, includeArchived: includeArchived)
    }

    /// Categories sorted by historical usage count DESC for Quick-Add.
    public func sortedCategoriesForQuickAdd(kind: TxKind) -> [Category] {
        let usage = db.categoryUse(kind: kind)
        return db.categories(kind: kind, includeArchived: false).sorted { a, b in
            let ua = usage[a.id] ?? 0
            let ub = usage[b.id] ?? 0
            if ua != ub { return ua > ub }
            return a.sort < b.sort
        }
    }

    public func accounts(includeArchived: Bool = false) -> [Account] {
        db.accounts(includeArchived: includeArchived)
    }

    // MARK: - Domain Mutations

    public func saveTransaction(
        editingId: Int64?,
        kind: TxKind,
        date: String,
        amountToman: Int64,
        categoryId: Int64?,
        accountId: Int64?,
        note: String
    ) {
        guard amountToman > 0 else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let id = editingId {
            db.updateTransaction(
                id: id, kind: kind, date: date, amount: amountToman,
                categoryId: categoryId, accountId: accountId, note: trimmedNote
            )
        } else {
            db.addTransaction(
                kind: kind, date: date, amount: amountToman,
                categoryId: categoryId, accountId: accountId, note: trimmedNote
            )
        }
        bumpRevision()
        showToast(t("saved"))
    }

    public func deleteTransaction(id: Int64) {
        db.deleteTransaction(id: id)
        bumpRevision()
        showToast(t("deleted"))
    }

    public func payInstallment(
        id: Int64,
        paidToman: Int64,
        date: String,
        accountId: Int64?,
        note: String = ""
    ) {
        guard let inst = db.installment(id: id) else { return }
        let clamped = max(Int64(0), min(paidToman, inst.amount))
        db.payInstallment(id: id, paid: clamped, date: date, accountId: accountId, note: note)
        bumpRevision()
        syncNotificationsInBackground()
        showToast(t("saved"))
    }

    public func addQuickInstallmentPayment(
        installmentId: Int64,
        additionalToman: Int64,
        date: String,
        accountId: Int64?
    ) {
        guard additionalToman > 0, let inst = db.installment(id: installmentId) else { return }
        let totalPaid = min(inst.paid + additionalToman, inst.amount)
        db.payInstallment(id: inst.id, paid: totalPaid, date: date, accountId: accountId, note: inst.note)
        bumpRevision()
        syncNotificationsInBackground()
        showToast(t("saved"))
    }

    public func undoInstallmentPayment(id: Int64) {
        guard let inst = db.installment(id: id) else { return }
        db.payInstallment(id: id, paid: 0, date: JalaliCalendar.todayISO(), accountId: nil, note: inst.note)
        bumpRevision()
        syncNotificationsInBackground()
    }

    public func saveLoan(
        editing: Loan?,
        lender: String,
        totalToman: Int64,
        count: Int,
        dueDay: Int,
        firstDue: String,
        taken: String,
        note: String,
        archived: Bool
    ) {
        let trimmedLender = lender.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedLender.isEmpty, totalToman > 0, (1...600).contains(count) else { return }
        let clampedDay = max(1, min(31, dueDay))
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        if let existing = editing {
            let rebuild = totalToman != existing.totalAmount
                || count != existing.installmentCount
                || clampedDay != existing.dueDay
                || firstDue != existing.firstDueDate
            db.updateLoan(
                id: existing.id, lender: trimmedLender, total: totalToman, count: count,
                dueDay: clampedDay, firstDue: firstDue, taken: taken, note: trimmedNote,
                archived: archived, rebuild: rebuild
            )
        } else {
            let newId = db.createLoan(
                lender: trimmedLender, total: totalToman, count: count,
                dueDay: clampedDay, firstDue: firstDue, taken: taken, note: trimmedNote
            )
            expandedLoanId = newId
        }
        bumpRevision()
        syncNotificationsInBackground()
        showToast(t("saved"))
    }

    public func deleteLoan(id: Int64) {
        db.deleteLoan(id: id)
        if expandedLoanId == id {
            expandedLoanId = db.loans(includeArchived: showArchivedLoans).first?.id
        }
        bumpRevision()
        syncNotificationsInBackground()
        showToast(t("deleted"))
    }

    public func saveMarketAsset(
        editing: Asset?,
        marketKey: String,
        quantity: Double,
        since: String,
        note: String
    ) {
        guard let meta = MarketService.item(for: marketKey), quantity > 0 else { return }
        let price = db.prices()[marketKey]?.toman ?? 0
        let value = Int64((quantity * Double(price)).rounded())
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = editing {
            db.updateAsset(
                id: existing.id, name: meta.nameFa, kind: meta.group.assetKind, amount: value,
                note: trimmedNote, marketKey: marketKey, quantity: quantity, since: since
            )
        } else {
            db.addAsset(
                name: meta.nameFa, kind: meta.group.assetKind, amount: value,
                note: trimmedNote, marketKey: marketKey, quantity: quantity, since: since
            )
        }
        bumpRevision()
        showToast(t("saved"))
        Task { await refreshMarket(showOfflineToast: false) }
    }

    public func saveManualAsset(
        editing: Asset?,
        name: String,
        kind: AssetKind,
        amountToman: Int64,
        note: String
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = editing {
            db.updateAsset(
                id: existing.id, name: trimmed, kind: kind, amount: amountToman,
                note: trimmedNote, marketKey: nil, quantity: 0, since: existing.since ?? existing.createdAt
            )
        } else {
            db.addAsset(name: trimmed, kind: kind, amount: amountToman, note: trimmedNote)
        }
        bumpRevision()
        showToast(t("saved"))
    }

    public func adjustAsset(id: Int64, signedDelta: Double, note: String) {
        guard signedDelta != 0, let a = db.asset(id: id) else { return }
        var resolvedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if resolvedNote.isEmpty, let key = a.marketKey, let meta = MarketService.item(for: key) {
            let prefix = signedDelta > 0 ? "+" : Formatters.unicodeMinus
            resolvedNote = "\(prefix)\(qty(abs(signedDelta))) \(meta.displayUnit(lang: lang))"
        }
        db.adjustAsset(id: id, delta: signedDelta, date: JalaliCalendar.todayISO(), note: resolvedNote)
        bumpRevision()
        showToast(t("saved"))
    }

    public func deleteAsset(id: Int64) {
        db.deleteAsset(id: id)
        bumpRevision()
        showToast(t("deleted"))
    }

    public func convertAssetToAccount(
        id: Int64,
        delta: Double,
        tomanAmount: Int64,
        date: String,
        accountId: Int64?,
        assetNote: String,
        txNote: String
    ) {
        guard delta > 0, tomanAmount > 0 else { return }
        _ = db.convertAssetToAccount(
            id: id,
            delta: delta,
            tomanAmount: tomanAmount,
            date: date,
            accountId: accountId,
            assetNote: assetNote,
            txNote: txNote
        )
        bumpRevision()
        showToast(t("converted_toast", money(tomanAmount, withUnit: true)))
    }

    public func deleteSavingsWithdrawal(id: Int64) {
        db.deleteSavingsWithdrawal(id: id)
        bumpRevision()
        showToast(t("deleted"))
    }

    @discardableResult
    public func importSmsText(_ rawText: String, respectEnabledSetting: Bool = false) -> SmsImportResult {
        let res = BankSmsService.importSmsText(rawText, into: db, respectEnabledSetting: respectEnabledSetting)
        if res.added > 0 {
            bumpRevision()
        }
        return res
    }

    public func handleIncomingURL(_ url: URL) {
        if url.scheme?.lowercased() == BankSmsService.customURLScheme {
            guard let smsPayload = BankSmsService.extractSmsPayload(from: url) else { return }
            let res = importSmsText(smsPayload, respectEnabledSetting: true)
            if res.disabled {
                showToast(t("sms_disabled_toast"))
            } else if res.added > 0 {
                showToast(t("sms_added_toast", num(res.added)))
            } else if res.duplicate > 0 {
                showToast(t("sms_duplicate_toast"))
            } else {
                showToast(t("sms_unrecognized_toast"))
            }
            return
        }
        stageImport(from: url)
    }

    public func refreshMarket(showOfflineToast: Bool = false) async {
        guard !isRefreshingMarket else { return }
        isRefreshingMarket = true
        let ok = await market.refreshAll(db: db)
        isRefreshingMarket = false
        isMarketOffline = !ok
        lastMarketUpdate = MarketService.lastUpdateDate(prices: db.prices())
        bumpRevision()
        if !ok && showOfflineToast {
            showToast(t("prices_never"))
        }
    }

    public func saveDebt(
        editing: Debt?,
        direction: DebtDirection,
        counterparty: String,
        amountToman: Int64,
        date: String,
        dueDate: String?,
        note: String
    ) {
        let trimmedWho = counterparty.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedWho.isEmpty, amountToman > 0 else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = editing {
            db.updateDebt(
                id: existing.id, direction: direction, counterparty: trimmedWho,
                amount: amountToman, date: date, dueDate: dueDate, note: trimmedNote
            )
        } else {
            db.addDebt(
                direction: direction, counterparty: trimmedWho, amount: amountToman,
                date: date, dueDate: dueDate, note: trimmedNote
            )
        }
        bumpRevision()
        showToast(t("saved"))
    }

    public func settleDebt(id: Int64, settledToman: Int64, maxAmount: Int64) {
        let clamped = max(Int64(0), min(settledToman, maxAmount))
        db.settleDebt(id: id, settled: clamped, date: JalaliCalendar.todayISO())
        bumpRevision()
        showToast(t("saved"))
    }

    public func deleteDebt(id: Int64) {
        db.deleteDebt(id: id)
        bumpRevision()
        showToast(t("deleted"))
    }

    public func addCategory(name: String, kind: TxKind) {
        db.addCategory(name: name, kind: kind, isFa: lang.isFa)
        bumpRevision()
    }

    public func renameCategory(id: Int64, name: String) {
        db.renameCategory(id: id, name: name, isFa: lang.isFa)
        bumpRevision()
    }

    public func setCategoryArchived(id: Int64, archived: Bool) {
        db.archiveCategory(id: id, archived: archived)
        bumpRevision()
    }

    public func addAccount(name: String) {
        db.addAccount(name: name, isFa: lang.isFa)
        bumpRevision()
    }

    public func renameAccount(id: Int64, name: String) {
        db.renameAccount(id: id, name: name, isFa: lang.isFa)
        bumpRevision()
    }

    public func setAccountArchived(id: Int64, archived: Bool) {
        db.archiveAccount(id: id, archived: archived)
        bumpRevision()
    }

    // MARK: - Security (PIN & Biometrics)

    @discardableResult
    public func saveNewPIN(_ pin: String) -> Bool {
        do {
            try security.setPIN(pin)
            bumpRevision()
            showToast(t("saved"))
            return true
        } catch {
            return false
        }
    }

    public func disablePIN() {
        security.clearPIN()
        defaults.set(false, forKey: DefaultsKey.bioEnabled)
        settings.biometricLockEnabled = false
        isLocked = false
        bumpRevision()
    }

    public func verifyAndUnlockPIN(_ pin: String) -> Bool {
        if security.verifyPIN(pin) {
            isLocked = false
            if assetsVisible { startAutoRefresh() }
            return true
        }
        return false
    }

    public func attemptBiometricUnlock() async -> Bool {
        guard settings.biometricLockEnabled, availableBiometry != .none else { return false }
        let ok = await security.authenticateBiometrics(reason: t("bio_reason"))
        if ok {
            isLocked = false
            if assetsVisible { startAutoRefresh() }
        }
        return ok
    }

    // MARK: - Backup, Import & Exports

    public func exportBackup() {
        do {
            let url = try db.exportDatabaseCopy()
            let now = Date().timeIntervalSince1970
            defaults.set(now, forKey: DefaultsKey.lastBackup)
            settings.lastBackupTimestamp = now
            shareURL = url
            bumpRevision()
        } catch {
            showToast(t("backup_failed"))
        }
    }

    public func stageImport(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        let data = try? Data(contentsOf: url)
        if scoped { url.stopAccessingSecurityScopedResource() }
        guard let data, FinanceDB.looksValid(data: data) else {
            showToast(t("import_invalid"))
            return
        }
        pendingImportURL = url
        pendingImportData = data
        showImportConfirmation = true
    }

    public func cancelImport() {
        pendingImportURL = nil
        pendingImportData = nil
        showImportConfirmation = false
    }

    public func confirmImport() {
        let data = pendingImportData
        let url = pendingImportURL
        pendingImportURL = nil
        pendingImportData = nil
        showImportConfirmation = false
        do {
            if let data {
                try db.importDatabase(data: data)
            } else if let url {
                try db.importDatabase(from: url)
            } else {
                return
            }
            reloadSettings()
            navPath.removeAll()
            selectedTab = .home
            expandedLoanId = db.loans(includeArchived: showArchivedLoans).first?.id
            lastMarketUpdate = MarketService.lastUpdateDate(prices: db.prices())
            bumpRevision()
            showToast(t("import_done"))
            if settings.notificationsEnabled { syncNotificationsInBackground() }
            if db.assets().contains(where: { $0.isMarket }) {
                Task { await refreshMarket(showOfflineToast: false) }
            }
        } catch {
            showToast(t("import_invalid"))
        }
    }

    public func exportReportExcel() {
        do {
            shareURL = try exporter.exportExcel(report: currentReportBundle(), lang: lang, unit: unit)
        } catch {
            showToast(t("export_failed"))
        }
    }

    public func exportReportPDF() {
        do {
            shareURL = try exporter.exportPDFReport(
                report: currentReportBundle(),
                lang: lang,
                unit: unit,
                faDigits: faDigits
            )
        } catch {
            showToast(t("export_failed"))
        }
    }

    public func exportReportHTML() {
        do {
            shareURL = try exporter.exportHTMLReport(
                report: currentReportBundle(),
                lang: lang,
                unit: unit,
                faDigits: faDigits
            )
        } catch {
            showToast(t("export_failed"))
        }
    }

    public func exportCalendarICS() {
        do {
            shareURL = try exporter.exportCalendar(
                openInstallments: db.openInstallments(),
                reminderDays: settings.reminderDays,
                lang: lang,
                unit: unit,
                faDigits: faDigits
            )
            showToast(t("calendar_done"))
        } catch {
            showToast(t("export_failed"))
        }
    }
}
