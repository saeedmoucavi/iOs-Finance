import Foundation
import SwiftUI

// MARK: - Appearance & Preferences Enums

public enum AppSkin: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case crystalGraphiteSteel = "crystal-graphite-steel"
    case crystalNordicSlate = "crystal-nordic-slate"
    case crystalMonochromePlatinum = "crystal-monochrome-platinum"
    case crystalIOS26Pure = "crystal-ios26-pure"
    case crystalDiamondDaylight = "crystal-diamond-daylight"
    case crystalEmeraldLagoon = "crystal-emerald-lagoon"
    case crystalAuroraPrism = "crystal-aurora-prism"
    case crystalSapphireDepth = "crystal-sapphire-depth"
    case crystalArcticIce = "crystal-arctic-ice"
    case light = "light"
    case dark = "dark"
    case glassNight = "glass-night"
    case glassGraphite = "glass-graphite"
    case glassSnow = "glass-snow"
    case brutal = "brutal"
    case soft = "soft"

    public var id: String { rawValue }

    private static let legacyAliases: [String: AppSkin] = [
        "bento-graphite-steel": .crystalGraphiteSteel,
        "bento-nordic-slate": .crystalNordicSlate,
        "bento-monochrome-platinum": .crystalMonochromePlatinum
    ]

    /// Resolves a stored preference string ("auto" or a skin rawValue) using the current system color scheme.
    public static func resolve(saved: String?, systemIsDark: Bool) -> AppSkin {
        if let saved {
            if let aliased = legacyAliases[saved] { return aliased }
            if let skin = AppSkin(rawValue: saved) { return skin }
        }
        return systemIsDark ? .crystalGraphiteSteel : .crystalIOS26Pure
    }
}

public enum GlassClarity: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case ultra = "ultra"
    case silky = "silky"
    case reduced = "reduced"

    public var id: String { rawValue }
}

public enum AppArch: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case classic = "classic"
    case appleWalletStack = "arch-apple-wallet-stack"
    case chronicleStream = "arch-chronicle-stream"
    case activityRings = "arch-activity-rings"
    case treemapMosaic = "arch-treemap-mosaic"
    case bentoLaunchpad = "arch-bento-launchpad"
    case envelopeBuckets = "arch-envelope-buckets"
    case pulseComparator = "arch-pulse-comparator"

    public var id: String { rawValue }

    public var code: String {
        switch self {
        case .classic: return ""
        case .appleWalletStack: return "#33"
        case .chronicleStream: return "#39"
        case .activityRings: return "#41"
        case .treemapMosaic: return "#44"
        case .bentoLaunchpad: return "#45"
        case .envelopeBuckets: return "#49"
        case .pulseComparator: return "#52"
        }
    }

    public var iconName: String {
        switch self {
        case .classic: return "home"
        case .appleWalletStack: return "wallet"
        case .chronicleStream: return "list"
        case .activityRings: return "chart"
        case .treemapMosaic: return "other"
        case .bentoLaunchpad: return "layers"
        case .envelopeBuckets: return "safe"
        case .pulseComparator: return "up"
        }
    }

    public var usesCustomNav: Bool {
        self == .appleWalletStack
    }

    public var titleKey: String {
        self == .classic ? "arch_classic" : rawValue.replacingOccurrences(of: "-", with: "_")
    }

    public var subtitleKey: String {
        "\(titleKey)_sub"
    }

    public static func resolve(saved: String?) -> AppArch {
        if let saved, let arch = AppArch(rawValue: saved) {
            return arch
        }
        return .bentoLaunchpad
    }
}

public enum AppLanguage: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case fa = "fa"
    case en = "en"

    public var id: String { rawValue }
    public var isFa: Bool { self == .fa }
    public var isRTL: Bool { self == .fa }
    public var layoutDirection: LayoutDirection { isRTL ? .rightToLeft : .leftToRight }
    public var localeIdentifier: String { self == .fa ? "fa_IR" : "en_GB" }
}

public enum CurrencyUnit: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case toman = "toman"
    case rial = "rial"

    public var id: String { rawValue }

    public func label(lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.toman, .fa): return "تومان"
        case (.rial, .fa): return "ریال"
        case (.toman, .en): return "Toman"
        case (.rial, .en): return "Rial"
        }
    }

    public func toDisplay(_ toman: Int64) -> Int64 {
        self == .rial ? toman * 10 : toman
    }

    public func fromDisplay(_ displayValue: Int64) -> Int64 {
        if self == .rial {
            return Int64((Double(displayValue) / 10.0).rounded())
        }
        return displayValue
    }
}

// MARK: - Domain Enums

public enum TxKind: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case expense = "expense"
    case income = "income"

    public var id: String { rawValue }
}

public enum DebtDirection: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case receivable = "receivable"
    case payable = "payable"

    public var id: String { rawValue }
}

public enum AssetKind: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case savings = "savings"
    case bank = "bank"
    case cash = "cash"
    case property = "property"
    case investment = "investment"
    case other = "other"
    case gold = "gold"
    case coin = "coin"
    case currency = "currency"
    case crypto = "crypto"

    public var id: String { rawValue }

    public static let manualKinds: [AssetKind] = [
        .savings, .bank, .cash, .property, .investment, .other
    ]

    public var localizationKey: String {
        "kind_\(rawValue)"
    }
}

public enum MarketGroup: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case gold = "gold"
    case coin = "coin"
    case currency = "currency"
    case crypto = "crypto"

    public var id: String { rawValue }

    public var assetKind: AssetKind {
        switch self {
        case .gold: return .gold
        case .coin: return .coin
        case .currency: return .currency
        case .crypto: return .crypto
        }
    }

    public var localizationKey: String {
        "grp_\(rawValue)"
    }
}

// MARK: - Navigation Enums

public enum RootTab: String, CaseIterable, Identifiable, Hashable, Sendable {
    case home = "home"
    case tx = "tx"
    case assets = "assets"
    case more = "more"

    public var id: String { rawValue }
}

public enum SubRoute: String, Hashable, Identifiable, Sendable {
    case loans = "loans"
    case loanPlan = "loanplan"
    case debts = "debts"
    case reports = "reports"
    case lists = "lists"
    case settings = "settings"

    public var id: String { rawValue }
}

// MARK: - Database Entities

public struct Category: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let nameFa: String
    public let nameEn: String
    public let kind: TxKind
    public let color: String
    public let archived: Bool
    public let sort: Int

    public init(
        id: Int64,
        nameFa: String,
        nameEn: String,
        kind: TxKind,
        color: String,
        archived: Bool,
        sort: Int
    ) {
        self.id = id
        self.nameFa = nameFa
        self.nameEn = nameEn
        self.kind = kind
        self.color = color
        self.archived = archived
        self.sort = sort
    }

    public func displayName(lang: AppLanguage) -> String {
        let name = (lang == .fa || nameEn.isEmpty) ? nameFa : nameEn
        return name.isEmpty ? L.t("uncategorized", lang: lang) : name
    }
}

public struct Account: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let nameFa: String
    public let nameEn: String
    public let kind: String
    public let archived: Bool
    public let sort: Int

    public init(
        id: Int64,
        nameFa: String,
        nameEn: String,
        kind: String,
        archived: Bool,
        sort: Int
    ) {
        self.id = id
        self.nameFa = nameFa
        self.nameEn = nameEn
        self.kind = kind
        self.archived = archived
        self.sort = sort
    }

    public func displayName(lang: AppLanguage) -> String {
        (lang == .fa || nameEn.isEmpty) ? nameFa : nameEn
    }
}

public struct Transaction: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let kind: TxKind
    public let date: String
    public let amount: Int64
    public let categoryId: Int64?
    public let accountId: Int64?
    public let note: String
    public let createdAt: String
    public let categoryNameFa: String?
    public let categoryNameEn: String?
    public let accountNameFa: String?
    public let accountNameEn: String?

    public init(
        id: Int64,
        kind: TxKind,
        date: String,
        amount: Int64,
        categoryId: Int64?,
        accountId: Int64?,
        note: String,
        createdAt: String,
        categoryNameFa: String? = nil,
        categoryNameEn: String? = nil,
        accountNameFa: String? = nil,
        accountNameEn: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.date = date
        self.amount = amount
        self.categoryId = categoryId
        self.accountId = accountId
        self.note = note
        self.createdAt = createdAt
        self.categoryNameFa = categoryNameFa
        self.categoryNameEn = categoryNameEn
        self.accountNameFa = accountNameFa
        self.accountNameEn = accountNameEn
    }

    public func categoryDisplayName(lang: AppLanguage) -> String {
        let fa = categoryNameFa ?? ""
        let en = categoryNameEn ?? ""
        return (lang == .fa || en.isEmpty) ? fa : en
    }

    public func accountDisplayName(lang: AppLanguage) -> String {
        let fa = accountNameFa ?? ""
        let en = accountNameEn ?? ""
        return (lang == .fa || en.isEmpty) ? fa : en
    }
}

public struct PaidInstallmentItem: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let loanId: Int64
    public let lender: String
    public let seq: Int
    public let dueDate: String
    public let amount: Int64
    public let paid: Int64
    public let paidDate: String
    public let accountId: Int64?
    public let note: String

    public init(
        id: Int64,
        loanId: Int64,
        lender: String,
        seq: Int,
        dueDate: String,
        amount: Int64,
        paid: Int64,
        paidDate: String,
        accountId: Int64?,
        note: String
    ) {
        self.id = id
        self.loanId = loanId
        self.lender = lender
        self.seq = seq
        self.dueDate = dueDate
        self.amount = amount
        self.paid = paid
        self.paidDate = paidDate
        self.accountId = accountId
        self.note = note
    }
}

public struct SavingsWithdrawal: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let assetId: Int64?
    public let date: String
    public let amount: Int64
    public let accountId: Int64?
    public let note: String
    public let createdAt: String
    public let accountNameFa: String?
    public let accountNameEn: String?
    public let assetName: String?

    public init(
        id: Int64,
        assetId: Int64?,
        date: String,
        amount: Int64,
        accountId: Int64?,
        note: String,
        createdAt: String,
        accountNameFa: String? = nil,
        accountNameEn: String? = nil,
        assetName: String? = nil
    ) {
        self.id = id
        self.assetId = assetId
        self.date = date
        self.amount = amount
        self.accountId = accountId
        self.note = note
        self.createdAt = createdAt
        self.accountNameFa = accountNameFa
        self.accountNameEn = accountNameEn
        self.assetName = assetName
    }

    public func accountDisplayName(lang: AppLanguage) -> String {
        let fa = accountNameFa ?? ""
        let en = accountNameEn ?? ""
        return (lang == .fa || en.isEmpty) ? fa : en
    }
}

public enum TransactionFeedItem: Identifiable, Hashable, Sendable {
    case tx(Transaction)
    case savingsWithdrawal(SavingsWithdrawal)
    case installment(PaidInstallmentItem)

    public var id: String {
        switch self {
        case .tx(let x): return "t\(x.id)"
        case .savingsWithdrawal(let s): return "s\(s.id)"
        case .installment(let i): return "i\(i.id)"
        }
    }

    public var date: String {
        switch self {
        case .tx(let x): return x.date
        case .savingsWithdrawal(let s): return s.date
        case .installment(let i): return i.paidDate
        }
    }
}

public struct Loan: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let lender: String
    public let totalAmount: Int64
    public let installmentCount: Int
    public let installmentAmount: Int64
    public let dueDay: Int
    public let firstDueDate: String
    public let takenDate: String
    public let accountId: Int64?
    public let note: String
    public let archived: Bool
    public let createdAt: String
    public let scheduledTotal: Int64
    public let paidSum: Int64
    public let doneCount: Int
    public let totalCount: Int
    public let nextDueDate: String?

    public init(
        id: Int64,
        lender: String,
        totalAmount: Int64,
        installmentCount: Int,
        installmentAmount: Int64,
        dueDay: Int,
        firstDueDate: String,
        takenDate: String,
        accountId: Int64?,
        note: String,
        archived: Bool,
        createdAt: String,
        scheduledTotal: Int64,
        paidSum: Int64,
        doneCount: Int,
        totalCount: Int,
        nextDueDate: String?
    ) {
        self.id = id
        self.lender = lender
        self.totalAmount = totalAmount
        self.installmentCount = installmentCount
        self.installmentAmount = installmentAmount
        self.dueDay = dueDay
        self.firstDueDate = firstDueDate
        self.takenDate = takenDate
        self.accountId = accountId
        self.note = note
        self.archived = archived
        self.createdAt = createdAt
        self.scheduledTotal = scheduledTotal
        self.paidSum = paidSum
        self.doneCount = doneCount
        self.totalCount = totalCount
        self.nextDueDate = nextDueDate
    }

    public var remaining: Int64 { max(0, scheduledTotal - paidSum) }
    public var progress: Double { totalCount > 0 ? Double(doneCount) / Double(totalCount) : 0 }
}

public struct Installment: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let loanId: Int64
    public let lender: String
    public let seq: Int
    public let dueDate: String
    public let amount: Int64
    public let paid: Int64
    public let paidDate: String?
    public let accountId: Int64?
    public let note: String

    public init(
        id: Int64,
        loanId: Int64,
        lender: String,
        seq: Int,
        dueDate: String,
        amount: Int64,
        paid: Int64,
        paidDate: String?,
        accountId: Int64?,
        note: String
    ) {
        self.id = id
        self.loanId = loanId
        self.lender = lender
        self.seq = seq
        self.dueDate = dueDate
        self.amount = amount
        self.paid = paid
        self.paidDate = paidDate
        self.accountId = accountId
        self.note = note
    }

    public var remaining: Int64 { max(0, amount - paid) }
    public var isPaid: Bool { paid >= amount }
}

public struct UpcomingInstallment: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let loanId: Int64
    public let lender: String
    public let seq: Int
    public let dueDate: String
    public let amount: Int64
    public let paid: Int64
    public let paidDate: String?
    public let accountId: Int64?
    public let note: String
    public let daysUntilDue: Int

    public init(installment: Installment, daysUntilDue: Int) {
        self.id = installment.id
        self.loanId = installment.loanId
        self.lender = installment.lender
        self.seq = installment.seq
        self.dueDate = installment.dueDate
        self.amount = installment.amount
        self.paid = installment.paid
        self.paidDate = installment.paidDate
        self.accountId = installment.accountId
        self.note = installment.note
        self.daysUntilDue = daysUntilDue
    }

    public var remaining: Int64 { max(0, amount - paid) }
    public var isOverdue: Bool { daysUntilDue < 0 }
    public var isDueToday: Bool { daysUntilDue == 0 }
}

public struct Asset: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let name: String
    public let kind: AssetKind
    public let amount: Int64
    public let note: String
    public let archived: Bool
    public let sort: Int
    public let updatedAt: String
    public let createdAt: String
    public let marketKey: String?
    public let quantity: Double
    public let since: String?

    public init(
        id: Int64,
        name: String,
        kind: AssetKind,
        amount: Int64,
        note: String,
        archived: Bool,
        sort: Int,
        updatedAt: String,
        createdAt: String,
        marketKey: String?,
        quantity: Double,
        since: String?
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.amount = amount
        self.note = note
        self.archived = archived
        self.sort = sort
        self.updatedAt = updatedAt
        self.createdAt = createdAt
        self.marketKey = marketKey
        self.quantity = quantity
        self.since = since
    }

    public var isMarket: Bool {
        if let k = marketKey, !k.isEmpty { return true }
        return false
    }
}

public struct AssetHistory: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let assetId: Int64
    public let date: String
    public let oldAmount: Int64
    public let newAmount: Int64
    public let note: String

    public init(
        id: Int64,
        assetId: Int64,
        date: String,
        oldAmount: Int64,
        newAmount: Int64,
        note: String
    ) {
        self.id = id
        self.assetId = assetId
        self.date = date
        self.oldAmount = oldAmount
        self.newAmount = newAmount
        self.note = note
    }

    public var delta: Int64 { newAmount - oldAmount }
}

public struct Debt: Identifiable, Hashable, Codable, Sendable {
    public let id: Int64
    public let direction: DebtDirection
    public let counterparty: String
    public let amount: Int64
    public let settled: Int64
    public let date: String
    public let dueDate: String?
    public let settledDate: String?
    public let accountId: Int64?
    public let note: String
    public let archived: Bool
    public let createdAt: String

    public init(
        id: Int64,
        direction: DebtDirection,
        counterparty: String,
        amount: Int64,
        settled: Int64,
        date: String,
        dueDate: String?,
        settledDate: String?,
        accountId: Int64?,
        note: String,
        archived: Bool,
        createdAt: String
    ) {
        self.id = id
        self.direction = direction
        self.counterparty = counterparty
        self.amount = amount
        self.settled = settled
        self.date = date
        self.dueDate = dueDate
        self.settledDate = settledDate
        self.accountId = accountId
        self.note = note
        self.archived = archived
        self.createdAt = createdAt
    }

    public var remaining: Int64 { max(0, amount - settled) }
    public var isSettled: Bool { settled >= amount }
    public var settledFraction: Double {
        amount > 0 ? min(1.0, max(0.0, Double(settled) / Double(amount))) : 0
    }
}

public struct MarketPrice: Identifiable, Hashable, Codable, Sendable {
    public let marketKey: String
    public let title: String
    public let toman: Int64
    public let changePct: Double
    public let updatedAt: String

    public var id: String { marketKey }

    public init(marketKey: String, title: String, toman: Int64, changePct: Double, updatedAt: String) {
        self.marketKey = marketKey
        self.title = title
        self.toman = toman
        self.changePct = changePct
        self.updatedAt = updatedAt
    }
}

public struct MarketCatalogItem: Identifiable, Hashable, Codable, Sendable {
    public let key: String
    public let group: MarketGroup
    public let nameFa: String
    public let nameEn: String
    public let unitFa: String
    public let unitEn: String
    public let isUSD: Bool

    public var id: String { key }

    public init(
        key: String,
        group: MarketGroup,
        nameFa: String,
        nameEn: String,
        unitFa: String,
        unitEn: String,
        isUSD: Bool = false
    ) {
        self.key = key
        self.group = group
        self.nameFa = nameFa
        self.nameEn = nameEn
        self.unitFa = unitFa
        self.unitEn = unitEn
        self.isUSD = isUSD
    }

    public func displayName(lang: AppLanguage) -> String {
        lang == .fa ? nameFa : nameEn
    }

    public func displayUnit(lang: AppLanguage) -> String {
        lang == .fa ? unitFa : unitEn
    }
}

public struct PriceHistoryPoint: Hashable, Codable, Sendable {
    public let date: String
    public let toman: Int64

    public init(date: String, toman: Int64) {
        self.date = date
        self.toman = toman
    }
}

// MARK: - Analytics & Aggregates

public struct PeriodTotals: Hashable, Codable, Sendable {
    public let income: Int64
    public let savingsWithdrawal: Int64
    public let expense: Int64
    public let installments: Int64

    public var net: Int64 { income + savingsWithdrawal - expense - installments }

    public init(income: Int64, savingsWithdrawal: Int64 = 0, expense: Int64, installments: Int64) {
        self.income = income
        self.savingsWithdrawal = savingsWithdrawal
        self.expense = expense
        self.installments = installments
    }

    public static let zero = PeriodTotals(income: 0, savingsWithdrawal: 0, expense: 0, installments: 0)
}

public struct ReportTotals: Hashable, Codable, Sendable {
    public let income: Int64
    public let savingsWithdrawal: Int64
    public let expense: Int64
    public let paidInstallments: Int64
    public let dueInstallments: Int64

    public var totalInstallments: Int64 { paidInstallments + dueInstallments }
    public var net: Int64 { income + savingsWithdrawal - expense - totalInstallments }

    public init(
        income: Int64,
        savingsWithdrawal: Int64 = 0,
        expense: Int64,
        paidInstallments: Int64,
        dueInstallments: Int64
    ) {
        self.income = income
        self.savingsWithdrawal = savingsWithdrawal
        self.expense = expense
        self.paidInstallments = paidInstallments
        self.dueInstallments = dueInstallments
    }

    public static let zero = ReportTotals(income: 0, savingsWithdrawal: 0, expense: 0, paidInstallments: 0, dueInstallments: 0)
}

public struct LoanTotals: Hashable, Codable, Sendable {
    public let remaining: Int64
    public let doneCount: Int
    public let totalCount: Int
    public let dueThisMonth: Int64
    public let activeCount: Int

    public var progress: Double {
        totalCount > 0 ? Double(doneCount) / Double(totalCount) : 0
    }

    public init(remaining: Int64, doneCount: Int, totalCount: Int, dueThisMonth: Int64, activeCount: Int) {
        self.remaining = remaining
        self.doneCount = doneCount
        self.totalCount = totalCount
        self.dueThisMonth = dueThisMonth
        self.activeCount = activeCount
    }

    public static let zero = LoanTotals(remaining: 0, doneCount: 0, totalCount: 0, dueThisMonth: 0, activeCount: 0)
}

public struct CategorySlice: Identifiable, Hashable, Codable, Sendable {
    public let categoryId: Int64?
    public let nameFa: String
    public let nameEn: String
    public let color: String
    public let total: Int64

    public var id: String {
        if let cid = categoryId { return String(cid) }
        return "uncategorized"
    }

    public var isOthers: Bool { categoryId == -1 }

    public init(categoryId: Int64?, nameFa: String, nameEn: String, color: String, total: Int64) {
        self.categoryId = categoryId
        self.nameFa = nameFa
        self.nameEn = nameEn
        self.color = color
        self.total = total
    }

    public func displayName(lang: AppLanguage) -> String {
        let name = (lang == .fa || nameEn.isEmpty) ? nameFa : nameEn
        return name.isEmpty ? L.t("uncategorized", lang: lang) : name
    }
}

public struct AssetSeriesPoint: Identifiable, Hashable, Codable, Sendable {
    public let date: String
    public let value: Int64

    public var id: String { date }

    public init(date: String, value: Int64) {
        self.date = date
        self.value = value
    }
}

public struct AssetValueSeries: Hashable, Codable, Sendable {
    public let points: [AssetSeriesPoint]
    public let changePercent: Double?

    public init(points: [AssetSeriesPoint], changePercent: Double?) {
        self.points = points
        self.changePercent = changePercent
    }

    public static let empty = AssetValueSeries(points: [], changePercent: nil)
}

public struct LoanPlanBucket: Identifiable, Hashable, Sendable {
    public let id: String
    public let year: Int
    public let month: Int?
    public let label: String
    public let isCurrent: Bool
    public let total: Int64
    public let paid: Int64
    public let overdue: Int64
    public let upcoming: Int64
    public let count: Int
    public let doneCount: Int
    public let installments: [Installment]

    public var left: Int64 { overdue + upcoming }
    public var paidFraction: Double { total > 0 ? Double(paid) / Double(total) : 0 }

    public init(
        id: String,
        year: Int,
        month: Int?,
        label: String,
        isCurrent: Bool,
        total: Int64,
        paid: Int64,
        overdue: Int64,
        upcoming: Int64,
        count: Int,
        doneCount: Int,
        installments: [Installment]
    ) {
        self.id = id
        self.year = year
        self.month = month
        self.label = label
        self.isCurrent = isCurrent
        self.total = total
        self.paid = paid
        self.overdue = overdue
        self.upcoming = upcoming
        self.count = count
        self.doneCount = doneCount
        self.installments = installments
    }
}

public struct OverallPosition: Hashable, Codable, Sendable {
    public let assets: Int64
    public let periodNet: Int64
    public let finalTotal: Int64
    public let receivable: Int64
    public let payable: Int64
    public let loanDebt: Int64
    public let netWorth: Int64

    public init(
        assets: Int64,
        periodNet: Int64,
        receivable: Int64,
        payable: Int64,
        loanDebt: Int64
    ) {
        self.assets = assets
        self.periodNet = periodNet
        self.finalTotal = assets + periodNet
        self.receivable = receivable
        self.payable = payable
        self.loanDebt = loanDebt
        self.netWorth = (assets + periodNet) + receivable - payable - loanDebt
    }
}

public struct DebtTotals: Hashable, Codable, Sendable {
    public let receivableOutstanding: Int64
    public let payableOutstanding: Int64

    public var net: Int64 { receivableOutstanding - payableOutstanding }

    public init(receivableOutstanding: Int64, payableOutstanding: Int64) {
        self.receivableOutstanding = receivableOutstanding
        self.payableOutstanding = payableOutstanding
    }

    public static let zero = DebtTotals(receivableOutstanding: 0, payableOutstanding: 0)
}

public struct ReportBundle: Hashable, Sendable {
    public let label: String
    public let startISO: String
    public let endISO: String
    public let totals: ReportTotals
    public let position: OverallPosition
    public let expenseCategories: [CategorySlice]
    public let incomeCategories: [CategorySlice]
    public let transactions: [Transaction]
    public let savingsWithdrawals: [SavingsWithdrawal]
    public let dueInstallments: [Installment]
    public let loans: [Loan]

    public init(
        label: String,
        startISO: String,
        endISO: String,
        totals: ReportTotals,
        position: OverallPosition,
        expenseCategories: [CategorySlice],
        incomeCategories: [CategorySlice],
        transactions: [Transaction],
        savingsWithdrawals: [SavingsWithdrawal] = [],
        dueInstallments: [Installment],
        loans: [Loan]
    ) {
        self.label = label
        self.startISO = startISO
        self.endISO = endISO
        self.totals = totals
        self.position = position
        self.expenseCategories = expenseCategories
        self.incomeCategories = incomeCategories
        self.transactions = transactions
        self.savingsWithdrawals = savingsWithdrawals
        self.dueInstallments = dueInstallments
        self.loans = loans
    }
}

public struct AppSettings: Hashable, Codable, Sendable {
    public var lang: AppLanguage
    public var unit: CurrencyUnit
    public var faDigits: Bool
    public var reminderDays: Int
    public var reminderOnStart: Bool
    public var animations: Bool
    public var themePreference: String
    public var skin: AppSkin
    public var arch: AppArch
    public var clarity: GlassClarity
    public var smsEnabled: Bool
    public var smsUnit: CurrencyUnit
    public var biometricLockEnabled: Bool
    public var notificationsEnabled: Bool
    public var lastBackupTimestamp: TimeInterval

    public init(
        lang: AppLanguage = .fa,
        unit: CurrencyUnit = .toman,
        faDigits: Bool = true,
        reminderDays: Int = 3,
        reminderOnStart: Bool = true,
        animations: Bool = true,
        themePreference: String = AppSkin.crystalGraphiteSteel.rawValue,
        skin: AppSkin = .crystalGraphiteSteel,
        arch: AppArch = .bentoLaunchpad,
        clarity: GlassClarity = .ultra,
        smsEnabled: Bool = false,
        smsUnit: CurrencyUnit = .rial,
        biometricLockEnabled: Bool = false,
        notificationsEnabled: Bool = false,
        lastBackupTimestamp: TimeInterval = 0
    ) {
        self.lang = lang
        self.unit = unit
        self.faDigits = faDigits
        self.reminderDays = reminderDays
        self.reminderOnStart = reminderOnStart
        self.animations = animations
        self.themePreference = themePreference
        self.skin = skin
        self.arch = arch
        self.clarity = clarity
        self.smsEnabled = smsEnabled
        self.smsUnit = smsUnit
        self.biometricLockEnabled = biometricLockEnabled
        self.notificationsEnabled = notificationsEnabled
        self.lastBackupTimestamp = lastBackupTimestamp
    }
}
