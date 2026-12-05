import Foundation

/// Live market prices and daily history from TGJU (`api.tgju.org`), exact port of `FinanceWeb/js/market.js`.
public final class MarketService: @unchecked Sendable {
    public static let apiBase = "https://api.tgju.org/v1/widget"
    public static let dollarKey = "137203"
    public static let periods: [Int] = [7, 30, 182, 365]

    public static let catalog: [MarketCatalogItem] = [
        // Gold (4)
        MarketCatalogItem(key: "137121", group: .gold, nameFa: "طلای ۱۸ عیار", nameEn: "18k gold", unitFa: "گرم", unitEn: "g"),
        MarketCatalogItem(key: "137122", group: .gold, nameFa: "طلای ۲۴ عیار", nameEn: "24k gold", unitFa: "گرم", unitEn: "g"),
        MarketCatalogItem(key: "137120", group: .gold, nameFa: "مثقال طلا", nameEn: "Gold mesghal", unitFa: "مثقال", unitEn: "mesghal"),
        MarketCatalogItem(key: "391295", group: .gold, nameFa: "طلای دست دوم", nameEn: "Used gold", unitFa: "گرم", unitEn: "g"),
        // Coins (5)
        MarketCatalogItem(key: "137138", group: .coin, nameFa: "سکه امامی", nameEn: "Emami coin", unitFa: "عدد", unitEn: "pcs"),
        MarketCatalogItem(key: "137137", group: .coin, nameFa: "سکه بهار آزادی", nameEn: "Bahar Azadi coin", unitFa: "عدد", unitEn: "pcs"),
        MarketCatalogItem(key: "137139", group: .coin, nameFa: "نیم سکه", nameEn: "Half coin", unitFa: "عدد", unitEn: "pcs"),
        MarketCatalogItem(key: "137140", group: .coin, nameFa: "ربع سکه", nameEn: "Quarter coin", unitFa: "عدد", unitEn: "pcs"),
        MarketCatalogItem(key: "137141", group: .coin, nameFa: "سکه گرمی", nameEn: "Gram coin", unitFa: "عدد", unitEn: "pcs"),
        // Currencies (11)
        MarketCatalogItem(key: "137203", group: .currency, nameFa: "دلار آمریکا", nameEn: "US dollar", unitFa: "دلار", unitEn: "USD"),
        MarketCatalogItem(key: "137205", group: .currency, nameFa: "یورو", nameEn: "Euro", unitFa: "یورو", unitEn: "EUR"),
        MarketCatalogItem(key: "137207", group: .currency, nameFa: "پوند انگلیس", nameEn: "British pound", unitFa: "پوند", unitEn: "GBP"),
        MarketCatalogItem(key: "137206", group: .currency, nameFa: "درهم امارات", nameEn: "UAE dirham", unitFa: "درهم", unitEn: "AED"),
        MarketCatalogItem(key: "137225", group: .currency, nameFa: "لیر ترکیه", nameEn: "Turkish lira", unitFa: "لیر", unitEn: "TRY"),
        MarketCatalogItem(key: "137222", group: .currency, nameFa: "یوان چین", nameEn: "Chinese yuan", unitFa: "یوان", unitEn: "CNY"),
        MarketCatalogItem(key: "137221", group: .currency, nameFa: "دلار کانادا", nameEn: "Canadian dollar", unitFa: "دلار کانادا", unitEn: "CAD"),
        MarketCatalogItem(key: "137220", group: .currency, nameFa: "دلار استرالیا", nameEn: "Australian dollar", unitFa: "دلار استرالیا", unitEn: "AUD"),
        MarketCatalogItem(key: "137223", group: .currency, nameFa: "فرانک سوئیس", nameEn: "Swiss franc", unitFa: "فرانک", unitEn: "CHF"),
        MarketCatalogItem(key: "137217", group: .currency, nameFa: "دینار عراق", nameEn: "Iraqi dinar", unitFa: "دینار", unitEn: "IQD"),
        MarketCatalogItem(key: "137214", group: .currency, nameFa: "روبل روسیه", nameEn: "Russian ruble", unitFa: "روبل", unitEn: "RUB"),
        // Crypto (7, USD quoted with p_irr Rial field)
        MarketCatalogItem(key: "398096", group: .crypto, nameFa: "بیت‌کوین", nameEn: "Bitcoin", unitFa: "BTC", unitEn: "BTC", isUSD: true),
        MarketCatalogItem(key: "398097", group: .crypto, nameFa: "اتریوم", nameEn: "Ethereum", unitFa: "ETH", unitEn: "ETH", isUSD: true),
        MarketCatalogItem(key: "398110", group: .crypto, nameFa: "تتر", nameEn: "Tether", unitFa: "USDT", unitEn: "USDT", isUSD: true),
        MarketCatalogItem(key: "398115", group: .crypto, nameFa: "بایننس‌کوین", nameEn: "BNB", unitFa: "BNB", unitEn: "BNB", isUSD: true),
        MarketCatalogItem(key: "398098", group: .crypto, nameFa: "ریپل", nameEn: "XRP", unitFa: "XRP", unitEn: "XRP", isUSD: true),
        MarketCatalogItem(key: "535605", group: .crypto, nameFa: "سولانا", nameEn: "Solana", unitFa: "SOL", unitEn: "SOL", isUSD: true),
        MarketCatalogItem(key: "398109", group: .crypto, nameFa: "ترون", nameEn: "Tron", unitFa: "TRX", unitEn: "TRX", isUSD: true)
    ]

    public static func item(for key: String) -> MarketCatalogItem? {
        catalog.first { $0.key == key }
    }

    public static func items(in group: MarketGroup) -> [MarketCatalogItem] {
        catalog.filter { $0.group == group }
    }

    /// Best catalog match for converting a legacy manual asset name ("ربع سکه" -> Quarter coin, "دلار" -> USD).
    public static func guessKey(from name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lowered = trimmed.lowercased()
        if let exact = catalog.first(where: { $0.nameFa == trimmed || $0.nameEn.lowercased() == lowered }) {
            return exact.key
        }
        if let fuzzy = catalog.first(where: { item in
            let firstWord = item.nameFa.split(separator: " ").first.map(String.init) ?? item.nameFa
            return item.nameFa.contains(trimmed) || trimmed.contains(firstWord)
        }) {
            return fuzzy.key
        }
        return nil
    }

    public static func lastUpdateDate(prices: [String: MarketPrice]) -> Date? {
        guard let latest = prices.values.map(\.updatedAt).sorted().last, !latest.isEmpty else {
            return nil
        }
        let withFrac = ISO8601DateFormatter()
        withFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFrac.date(from: latest) { return d }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: latest)
    }

    private let session: URLSession
    private let fetchLock = NSLock()
    private var historyFetchedDay: [String: String] = [:]

    public init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 15
            config.timeoutIntervalForResource = 20
            config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            self.session = URLSession(configuration: config)
        }
    }

    // MARK: - Network Requests

    private func getJSONObject(urlString: String) async throws -> Any {
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 15)
        request.httpMethod = "GET"
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONSerialization.jsonObject(with: data, options: [])
    }

    private static func parseNumber(_ any: Any?) -> Double {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let i64 = any as? Int64 { return Double(i64) }
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String {
            let cleaned = s.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            return Double(cleaned) ?? 0
        }
        return 0
    }

    private static func parseString(_ any: Any?) -> String {
        if let s = any as? String { return s }
        if let i = any as? Int { return String(i) }
        if let i64 = any as? Int64 { return String(i64) }
        if let n = any as? NSNumber { return n.stringValue }
        return ""
    }

    /// Fetches live prices for all catalog keys (or a subset), stores them in SQLite, and revalues holdings.
    @discardableResult
    public func fetchLive(keys: [String] = MarketService.catalog.map(\.key), db: FinanceDB) async throws -> Int {
        let joined = keys.joined(separator: ",")
        let json = try await getJSONObject(urlString: "\(Self.apiBase)/tmp?keys=\(joined)")
        guard let dict = json as? [String: Any],
              let response = dict["response"] as? [String: Any],
              let indicators = response["indicators"] as? [[String: Any]] else {
            throw URLError(.cannotParseResponse)
        }

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let nowISO = isoFormatter.string(from: Date())

        var rows: [MarketPrice] = []
        rows.reserveCapacity(indicators.count)
        for ind in indicators {
            let key = Self.parseString(ind["item_id"])
            guard !key.isEmpty else { continue }
            let meta = Self.item(for: key)
            let rial = (meta?.isUSD == true) ? Self.parseNumber(ind["p_irr"]) : Self.parseNumber(ind["p"])
            let toman = Int64((rial / 10.0).rounded())
            guard toman > 0 else { continue }
            let dp = Self.parseNumber(ind["dp"])
            let dt = (ind["dt"] as? String) ?? ""
            let changePct = dp * (dt == "low" ? -1.0 : 1.0)
            let title = ((ind["title"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            rows.append(MarketPrice(
                marketKey: key,
                title: title,
                toman: toman,
                changePct: changePct,
                updatedAt: nowISO
            ))
        }

        guard !rows.isEmpty else {
            throw URLError(.cannotParseResponse)
        }

        db.savePrices(rows)
        db.revalueAssets()
        return rows.count
    }

    /// Fetches daily history (~1000 days) for a key at most once per day.
    public func fetchHistory(for key: String, db: FinanceDB) async throws {
        let today = JalaliCalendar.todayISO()
        let yesterday = JalaliCalendar.shiftDays(today, by: -1)
        if let lastDate = db.priceHistoryLastDate(marketKey: key), lastDate >= yesterday {
            return
        }
        let alreadyFetchedToday: Bool = fetchLock.withLock {
            if historyFetchedDay[key] == today { return true }
            historyFetchedDay[key] = today
            return false
        }
        if alreadyFetchedToday { return }

        let json: Any
        do {
            json = try await getJSONObject(urlString: "\(Self.apiBase)/history/\(key)")
        } catch {
            fetchLock.withLock { _ = historyFetchedDay.removeValue(forKey: key) }
            throw error
        }
        guard let raw = json as? [[Any]] else {
            fetchLock.withLock { _ = historyFetchedDay.removeValue(forKey: key) }
            throw URLError(.cannotParseResponse)
        }

        var points: [PriceHistoryPoint] = []
        points.reserveCapacity(raw.count)

        if Self.item(for: key)?.isUSD == true {
            try await fetchHistory(for: Self.dollarKey, db: db)
            let usdPoints = db.priceHistory(marketKey: Self.dollarKey)
            let usdMap = Dictionary(uniqueKeysWithValues: usdPoints.map { ($0.date, $0.toman) })
            var lastRate: Int64 = usdPoints.first?.toman ?? 0

            for entry in raw {
                guard entry.count >= 2 else { continue }
                let ms = Self.parseNumber(entry[0])
                let usdPrice = Self.parseNumber(entry[1])
                let dateISO = JalaliCalendar.tehranDateISO(milliseconds: ms)
                if let exact = usdMap[dateISO] {
                    lastRate = exact
                }
                let toman = Int64((usdPrice * Double(lastRate)).rounded())
                if toman > 0 {
                    points.append(PriceHistoryPoint(date: dateISO, toman: toman))
                }
            }
        } else {
            for entry in raw {
                guard entry.count >= 2 else { continue }
                let ms = Self.parseNumber(entry[0])
                let rial = Self.parseNumber(entry[1])
                let dateISO = JalaliCalendar.tehranDateISO(milliseconds: ms)
                let toman = Int64((rial / 10.0).rounded())
                if toman > 0 {
                    points.append(PriceHistoryPoint(date: dateISO, toman: toman))
                }
            }
        }

        if !points.isEmpty {
            db.savePriceHistory(marketKey: key, points: points)
        }
    }

    /// Refreshes all live prices and daily history for held market keys. Returns `false` offline (never throws).
    public func refreshAll(db: FinanceDB) async -> Bool {
        let heldKeys = Set(db.assets().compactMap { a -> String? in
            guard let k = a.marketKey, !k.isEmpty else { return nil }
            return k
        })
        do {
            _ = try await fetchLive(db: db)
            for key in heldKeys {
                try? await fetchHistory(for: key, db: db)
            }
            return true
        } catch {
            return false
        }
    }
}
