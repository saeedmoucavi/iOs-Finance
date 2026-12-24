import Foundation
import SQLite3

public enum FinanceDBError: LocalizedError {
    case openFailed(String)
    case executionFailed(String)
    case invalidDatabaseFile
    case backupFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "SQLite open failed: \(msg)"
        case .executionFailed(let msg): return "SQLite execution failed: \(msg)"
        case .invalidDatabaseFile: return "The selected file is not a valid finance.db ledger."
        case .backupFailed(let msg): return "SQLite backup failed: \(msg)"
        }
    }
}

/// Thread-safe SQLite3 C API manager with 100% schema v3 compatibility with
/// FinanceWeb (`sql.js`), Windows, and Android `finance.db` files.
public final class FinanceDB: @unchecked Sendable {
    public static let schemaVersion = 3

    public static let categoryPalette: [String] = [
        "#E8A87C", "#7FB3D5", "#A9CCE3", "#F5CBA7",
        "#F1948A", "#D7BDE2", "#A3E4D7", "#F9E79F"
    ]

    private static let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private static let defaultCategories: [(fa: String, en: String, kind: String, color: String)] = [
        ("خوراک و خواربار", "Food & Groceries", "expense", "#E8A87C"),
        ("حمل و نقل", "Transport", "expense", "#7FB3D5"),
        ("اجاره و مسکن", "Rent & Housing", "expense", "#A9CCE3"),
        ("قبوض و شارژ", "Bills & Utilities", "expense", "#F5CBA7"),
        ("درمان و سلامت", "Health & Medical", "expense", "#F1948A"),
        ("پوشاک", "Clothing", "expense", "#D7BDE2"),
        ("آموزش", "Education", "expense", "#A3E4D7"),
        ("تفریح و سرگرمی", "Entertainment", "expense", "#F9E79F"),
        ("خانواده", "Family", "expense", "#FAD7A0"),
        ("موبایل و اینترنت", "Phone & Internet", "expense", "#AED6F1"),
        ("تعمیرات", "Repairs", "expense", "#CCD1D1"),
        ("متفرقه", "Other", "expense", "#BFC9CA"),
        ("حقوق", "Salary", "income", "#82C9A0"),
        ("درآمد آزاد", "Freelance", "income", "#7FCDBB"),
        ("پاداش", "Bonus", "income", "#A9DFBF"),
        ("سایر درآمد", "Other Income", "income", "#C5E1A5")
    ]

    private static let defaultSettings: [(String, String)] = [
        ("lang", "fa"),
        ("unit", "toman"),
        ("fa_digits", "1"),
        ("reminder_days", "3"),
        ("reminder_on_start", "1"),
        ("theme", "light"),
        ("animations", "1"),
        ("schema_version", "3"),
        ("sms_enabled", "0"),
        ("sms_unit", "rial")
    ]

    private static let schemaSQL = """
    CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS categories (id INTEGER PRIMARY KEY AUTOINCREMENT, name_fa TEXT NOT NULL, name_en TEXT NOT NULL,
      kind TEXT NOT NULL CHECK (kind IN ('expense','income')), color TEXT NOT NULL DEFAULT '#8AA4C8',
      archived INTEGER NOT NULL DEFAULT 0, sort INTEGER NOT NULL DEFAULT 0);
    CREATE TABLE IF NOT EXISTS accounts (id INTEGER PRIMARY KEY AUTOINCREMENT, name_fa TEXT NOT NULL, name_en TEXT NOT NULL,
      kind TEXT NOT NULL DEFAULT 'cash', archived INTEGER NOT NULL DEFAULT 0, sort INTEGER NOT NULL DEFAULT 0);
    CREATE TABLE IF NOT EXISTS transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT NOT NULL CHECK (kind IN ('expense','income')),
      date TEXT NOT NULL, amount INTEGER NOT NULL, category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
      account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL, note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS loans (id INTEGER PRIMARY KEY AUTOINCREMENT, lender TEXT NOT NULL, total_amount INTEGER NOT NULL,
      installment_count INTEGER NOT NULL, installment_amount INTEGER NOT NULL, due_day INTEGER NOT NULL DEFAULT 1,
      first_due_date TEXT NOT NULL, taken_date TEXT NOT NULL, account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
      note TEXT NOT NULL DEFAULT '', archived INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS installments (id INTEGER PRIMARY KEY AUTOINCREMENT, loan_id INTEGER NOT NULL REFERENCES loans(id) ON DELETE CASCADE,
      seq INTEGER NOT NULL, due_date TEXT NOT NULL, amount INTEGER NOT NULL, paid INTEGER NOT NULL DEFAULT 0, paid_date TEXT,
      account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL, note TEXT NOT NULL DEFAULT '');
    CREATE TABLE IF NOT EXISTS assets (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'savings',
      amount INTEGER NOT NULL DEFAULT 0, note TEXT NOT NULL DEFAULT '', archived INTEGER NOT NULL DEFAULT 0,
      sort INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, created_at TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS asset_history (id INTEGER PRIMARY KEY AUTOINCREMENT, asset_id INTEGER NOT NULL REFERENCES assets(id) ON DELETE CASCADE,
      date TEXT NOT NULL, old_amount INTEGER NOT NULL, new_amount INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '');
    CREATE TABLE IF NOT EXISTS debts (id INTEGER PRIMARY KEY AUTOINCREMENT, direction TEXT NOT NULL CHECK (direction IN ('receivable','payable')),
      counterparty TEXT NOT NULL, amount INTEGER NOT NULL, settled INTEGER NOT NULL DEFAULT 0, date TEXT NOT NULL, due_date TEXT,
      settled_date TEXT, account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL, note TEXT NOT NULL DEFAULT '',
      archived INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS prices (market_key TEXT PRIMARY KEY, title TEXT NOT NULL DEFAULT '', toman INTEGER NOT NULL,
      change_pct REAL NOT NULL DEFAULT 0, updated_at TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS price_history (market_key TEXT NOT NULL, date TEXT NOT NULL, toman INTEGER NOT NULL,
      PRIMARY KEY (market_key, date));
    CREATE TABLE IF NOT EXISTS savings_withdrawals (id INTEGER PRIMARY KEY AUTOINCREMENT,
      asset_id INTEGER REFERENCES assets(id) ON DELETE SET NULL, date TEXT NOT NULL, amount INTEGER NOT NULL,
      account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL, note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS sms_imports (id INTEGER PRIMARY KEY AUTOINCREMENT,
      tx_id INTEGER NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
      hash TEXT NOT NULL UNIQUE, raw_text TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL);
    CREATE INDEX IF NOT EXISTS idx_tx_date ON transactions(date);
    CREATE INDEX IF NOT EXISTS idx_tx_kind ON transactions(kind, date);
    CREATE INDEX IF NOT EXISTS idx_inst_due ON installments(due_date);
    CREATE INDEX IF NOT EXISTS idx_inst_loan ON installments(loan_id, seq);
    CREATE INDEX IF NOT EXISTS idx_debt_dir ON debts(direction, archived);
    CREATE INDEX IF NOT EXISTS idx_hist_asset ON asset_history(asset_id, date);
    CREATE INDEX IF NOT EXISTS idx_sw_date ON savings_withdrawals(date);
    CREATE INDEX IF NOT EXISTS idx_sms_tx ON sms_imports(tx_id);
    """

    public let databaseURL: URL?
    private let lock = NSRecursiveLock()
    private var db: OpaquePointer?

    // MARK: - Init & Lifecycle

    public static func defaultDatabaseURL() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = appSupport.appendingPathComponent("FinanceiOS", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("finance.db")
    }

    public convenience init() throws {
        let url = try Self.defaultDatabaseURL()
        try self.init(url: url)
    }

    public init(url: URL) throws {
        self.databaseURL = url
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try openConnection(path: url.path)
        try initSchema()
    }

    /// Creates an in-memory SQLite database (useful for previews and unit tests).
    public init(inMemory: Bool) throws {
        self.databaseURL = nil
        let path = inMemory ? ":memory:" : try Self.defaultDatabaseURL().path
        try openConnection(path: path)
        try initSchema()
    }

    deinit {
        lock.lock()
        if let db {
            sqlite3_close_v2(db)
            self.db = nil
        }
        lock.unlock()
    }

    private func openConnection(path: String) throws {
        lock.lock()
        defer { lock.unlock() }
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let rc = sqlite3_open_v2(path, &handle, flags, nil)
        guard rc == SQLITE_OK, let handle else {
            let msg = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "code \(rc)"
            if let handle { sqlite3_close_v2(handle) }
            throw FinanceDBError.openFailed(msg)
        }
        self.db = handle
        sqlite3_busy_timeout(handle, 5000)
        try exec("PRAGMA foreign_keys = ON;")
    }

    private func closeConnection() {
        lock.lock()
        defer { lock.unlock() }
        if let db {
            sqlite3_close_v2(db)
            self.db = nil
        }
    }

    private func initSchema() throws {
        lock.lock()
        defer { lock.unlock() }
        try exec("PRAGMA foreign_keys = ON;")
        try exec(Self.schemaSQL)

        for (k, v) in Self.defaultSettings {
            try run("INSERT OR IGNORE INTO settings(key, value) VALUES(?, ?)", params: [.text(k), .text(v)])
        }

        if scalarInt64("SELECT COUNT(*) FROM categories") == 0 {
            for (idx, c) in Self.defaultCategories.enumerated() {
                try run(
                    "INSERT INTO categories(name_fa, name_en, kind, color, sort) VALUES(?,?,?,?,?)",
                    params: [.text(c.fa), .text(c.en), .text(c.kind), .text(c.color), .int(Int64(idx))]
                )
            }
        }

        try migrate()

        if scalarInt64("SELECT COUNT(*) FROM accounts") == 0 {
            try run(
                "INSERT INTO accounts(name_fa, name_en, kind, sort) VALUES(?,?,?,?)",
                params: [.text("نقدی"), .text("Cash"), .text("cash"), .int(0)]
            )
            try run(
                "INSERT INTO accounts(name_fa, name_en, kind, sort) VALUES(?,?,?,?)",
                params: [.text("کارت بانکی"), .text("Bank Card"), .text("card"), .int(1)]
            )
        }
    }

    private func migrate() throws {
        let cols: [String] = query("PRAGMA table_info(assets)") { stmt in
            self.colText(stmt, 1)
        }
        if !cols.contains("market_key") {
            try exec("ALTER TABLE assets ADD COLUMN market_key TEXT;")
        }
        if !cols.contains("quantity") {
            try exec("ALTER TABLE assets ADD COLUMN quantity REAL NOT NULL DEFAULT 0;")
        }
        if !cols.contains("since") {
            try exec("ALTER TABLE assets ADD COLUMN since TEXT;")
        }
        let currentVersion = Int(setting("schema_version") ?? "1") ?? 1
        if currentVersion < Self.schemaVersion {
            try run(
                "INSERT OR REPLACE INTO settings(key, value) VALUES('schema_version', ?)",
                params: [.text(String(Self.schemaVersion))]
            )
        }
    }

    // MARK: - WAL Compatibility, Backup Export & Safe Import

    /// Patches WAL header bytes `[18]` and `[19]` from `2` to `1` so rollback-journal readers
    /// (and cross-app `sql.js`) open single-file copies cleanly.
    public static func patchWALHeader(_ data: Data) -> Data {
        var copy = data
        if copy.count > 19 && copy[18] == 2 {
            copy[18] = 1
            copy[19] = 1
        }
        return copy
    }

    /// Checks whether `data` is a valid SQLite database containing all 4 core Finance tables.
    public static func looksValid(data: Data) -> Bool {
        guard data.count >= 100 else { return false }
        let patched = patchWALHeader(data)
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("pfd-validate-\(UUID().uuidString).db")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        do {
            try patched.write(to: tempURL, options: .atomic)
        } catch {
            return false
        }
        var handle: OpaquePointer?
        let rc = sqlite3_open_v2(tempURL.path, &handle, SQLITE_OPEN_READONLY, nil)
        defer { if let handle { sqlite3_close_v2(handle) } }
        guard rc == SQLITE_OK, let handle else { return false }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(handle, "SELECT name FROM sqlite_master WHERE type='table'", -1, &stmt, nil) == SQLITE_OK,
              let stmt else {
            return false
        }
        defer { sqlite3_finalize(stmt) }

        var names = Set<String>()
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let ptr = sqlite3_column_text(stmt, 0) {
                names.insert(String(cString: ptr))
            }
        }
        let required = ["transactions", "loans", "installments", "categories"]
        return required.allSatisfy { names.contains($0) }
    }

    /// Exports a self-contained single-file `DELETE`-journal SQLite copy via `sqlite3_backup_*`
    /// named `finance-<JalaliYYYYMMDD>.db` for sharing to FinanceWeb, Windows, Android, or iOS Files.
    public func exportDatabaseCopy(to customURL: URL? = nil) throws -> URL {
        lock.lock()
        defer { lock.unlock() }
        guard let srcDB = db else {
            throw FinanceDBError.backupFailed("Database is closed")
        }

        let targetURL: URL
        if let customURL {
            targetURL = customURL
        } else {
            let j = JalaliCalendar.today()
            let filename = String(format: "finance-%d%02d%02d.db", j.year, j.month, j.day)
            targetURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        }

        let fm = FileManager.default
        try? fm.removeItem(at: targetURL)
        try? fm.removeItem(atPath: targetURL.path + "-wal")
        try? fm.removeItem(atPath: targetURL.path + "-shm")

        var destDB: OpaquePointer?
        let rcOpen = sqlite3_open_v2(targetURL.path, &destDB, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil)
        guard rcOpen == SQLITE_OK, let destDB else {
            let msg = destDB.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "code \(rcOpen)"
            if let destDB { sqlite3_close_v2(destDB) }
            throw FinanceDBError.backupFailed(msg)
        }
        defer { sqlite3_close_v2(destDB) }

        guard let backup = sqlite3_backup_init(destDB, "main", srcDB, "main") else {
            let msg = String(cString: sqlite3_errmsg(destDB))
            throw FinanceDBError.backupFailed(msg)
        }
        let rcStep = sqlite3_backup_step(backup, -1)
        let rcFinish = sqlite3_backup_finish(backup)
        guard (rcStep == SQLITE_DONE || rcStep == SQLITE_OK) && rcFinish == SQLITE_OK else {
            let msg = String(cString: sqlite3_errmsg(destDB))
            throw FinanceDBError.backupFailed(msg)
        }

        // Guarantee rollback-journal mode (DELETE) so the exported single .db file works in sql.js without WAL sidecars.
        sqlite3_exec(destDB, "PRAGMA journal_mode = DELETE;", nil, nil, nil)
        return targetURL
    }

    /// Safely validates, backs up current DB to `finance.before-import.db`, replaces `finance.db`,
    /// and runs schema initialization & v3 migration.
    public func importDatabase(from url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let rawData = try Data(contentsOf: url)
        try importDatabase(data: rawData)
    }

    public func importDatabase(data rawData: Data) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let targetURL = databaseURL else {
            throw FinanceDBError.executionFailed("Cannot replace an in-memory database on disk")
        }
        let patched = Self.patchWALHeader(rawData)
        guard Self.looksValid(data: patched) else {
            throw FinanceDBError.invalidDatabaseFile
        }

        let backupURL = targetURL.deletingLastPathComponent().appendingPathComponent("finance.before-import.db")
        _ = try? exportDatabaseCopy(to: backupURL)

        closeConnection()

        let fm = FileManager.default
        try? fm.removeItem(atPath: targetURL.path + "-wal")
        try? fm.removeItem(atPath: targetURL.path + "-shm")
        try patched.write(to: targetURL, options: .atomic)

        try openConnection(path: targetURL.path)
        try initSchema()
    }

    // MARK: - Low-Level SQLite Helpers

    private enum BindValue {
        case text(String)
        case optionalText(String?)
        case int(Int64)
        case optionalInt(Int64?)
        case double(Double)
        case null
    }

    private func exec(_ sql: String) throws {
        guard let db else { throw FinanceDBError.executionFailed("Database not open") }
        var errPtr: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &errPtr)
        if rc != SQLITE_OK {
            let msg = errPtr.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
            if let errPtr { sqlite3_free(errPtr) }
            throw FinanceDBError.executionFailed(msg)
        }
    }

    private func bind(_ stmt: OpaquePointer, params: [BindValue]) {
        for (i, p) in params.enumerated() {
            let idx = Int32(i + 1)
            switch p {
            case .text(let s):
                sqlite3_bind_text(stmt, idx, s, -1, Self.sqliteTransient)
            case .optionalText(let s):
                if let s {
                    sqlite3_bind_text(stmt, idx, s, -1, Self.sqliteTransient)
                } else {
                    sqlite3_bind_null(stmt, idx)
                }
            case .int(let v):
                sqlite3_bind_int64(stmt, idx, v)
            case .optionalInt(let v):
                if let v {
                    sqlite3_bind_int64(stmt, idx, v)
                } else {
                    sqlite3_bind_null(stmt, idx)
                }
            case .double(let d):
                sqlite3_bind_double(stmt, idx, d)
            case .null:
                sqlite3_bind_null(stmt, idx)
            }
        }
    }

    @discardableResult
    private func run(_ sql: String, params: [BindValue] = []) throws -> Int64 {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { throw FinanceDBError.executionFailed("Database not open") }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            throw FinanceDBError.executionFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }
        bind(stmt, params: params)
        let rc = sqlite3_step(stmt)
        guard rc == SQLITE_DONE || rc == SQLITE_ROW else {
            throw FinanceDBError.executionFailed(String(cString: sqlite3_errmsg(db)))
        }
        return sqlite3_last_insert_rowid(db)
    }

    private func query<T>(_ sql: String, params: [BindValue] = [], map: (OpaquePointer) -> T) -> [T] {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return [] }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return []
        }
        defer { sqlite3_finalize(stmt) }
        bind(stmt, params: params)
        var rows: [T] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            rows.append(map(stmt))
        }
        return rows
    }

    private func scalarInt64(_ sql: String, params: [BindValue] = []) -> Int64 {
        query(sql, params: params) { stmt in
            sqlite3_column_type(stmt, 0) == SQLITE_NULL ? 0 : sqlite3_column_int64(stmt, 0)
        }.first ?? 0
    }

    private func scalarString(_ sql: String, params: [BindValue] = []) -> String? {
        query(sql, params: params) { stmt in
            self.colOptionalText(stmt, 0)
        }.first ?? nil
    }

    @discardableResult
    private func inTransaction<T>(_ body: () throws -> T) throws -> T {
        lock.lock()
        defer { lock.unlock() }
        try exec("BEGIN IMMEDIATE;")
        do {
            let result = try body()
            try exec("COMMIT;")
            return result
        } catch {
            try? exec("ROLLBACK;")
            throw error
        }
    }

    private func colText(_ stmt: OpaquePointer, _ idx: Int32) -> String {
        guard let ptr = sqlite3_column_text(stmt, idx) else { return "" }
        return String(cString: ptr)
    }

    private func colOptionalText(_ stmt: OpaquePointer, _ idx: Int32) -> String? {
        sqlite3_column_type(stmt, idx) == SQLITE_NULL ? nil : colText(stmt, idx)
    }

    private func colInt64(_ stmt: OpaquePointer, _ idx: Int32) -> Int64 {
        sqlite3_column_int64(stmt, idx)
    }

    private func colOptionalInt64(_ stmt: OpaquePointer, _ idx: Int32) -> Int64? {
        sqlite3_column_type(stmt, idx) == SQLITE_NULL ? nil : sqlite3_column_int64(stmt, idx)
    }

    private func colDouble(_ stmt: OpaquePointer, _ idx: Int32) -> Double {
        sqlite3_column_double(stmt, idx)
    }

    // MARK: - Settings

    public func allSettings() -> [String: String] {
        let pairs: [(String, String)] = query("SELECT key, value FROM settings") { stmt in
            (self.colText(stmt, 0), self.colText(stmt, 1))
        }
        return Dictionary(uniqueKeysWithValues: pairs)
    }

    public func setting(_ key: String) -> String? {
        scalarString("SELECT value FROM settings WHERE key = ?", params: [.text(key)])
    }

    public func setSetting(_ key: String, value: String) {
        _ = try? run("INSERT OR REPLACE INTO settings(key, value) VALUES(?, ?)", params: [.text(key), .text(value)])
    }

    // MARK: - Categories & Accounts

    public func categories(kind: TxKind? = nil, includeArchived: Bool = false) -> [Category] {
        var sql = "SELECT id, name_fa, name_en, kind, color, archived, sort FROM categories WHERE 1=1"
        var params: [BindValue] = []
        if let kind {
            sql += " AND kind = ?"
            params.append(.text(kind.rawValue))
        }
        if !includeArchived {
            sql += " AND archived = 0"
        }
        sql += " ORDER BY sort, id"
        return query(sql, params: params) { stmt in
            Category(
                id: self.colInt64(stmt, 0),
                nameFa: self.colText(stmt, 1),
                nameEn: self.colText(stmt, 2),
                kind: TxKind(rawValue: self.colText(stmt, 3)) ?? .expense,
                color: self.colText(stmt, 4),
                archived: self.colInt64(stmt, 5) != 0,
                sort: Int(self.colInt64(stmt, 6))
            )
        }
    }

    public func addCategory(name: String, kind: TxKind, isFa: Bool) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let sort = Int(scalarInt64("SELECT COALESCE(MAX(sort), 0) + 1 FROM categories"))
        let color = Self.categoryPalette[sort % Self.categoryPalette.count]
        _ = try? run(
            "INSERT INTO categories(name_fa, name_en, kind, color, sort) VALUES(?,?,?,?,?)",
            params: [.text(trimmed), .text(isFa ? "" : trimmed), .text(kind.rawValue), .text(color), .int(Int64(sort))]
        )
    }

    public func renameCategory(id: Int64, name: String, isFa: Bool) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let sql = isFa
            ? "UPDATE categories SET name_fa = ? WHERE id = ?"
            : "UPDATE categories SET name_en = ? WHERE id = ?"
        _ = try? run(sql, params: [.text(trimmed), .int(id)])
    }

    public func archiveCategory(id: Int64, archived: Bool) {
        _ = try? run("UPDATE categories SET archived = ? WHERE id = ?", params: [.int(archived ? 1 : 0), .int(id)])
    }

    public func categoryUse(kind: TxKind) -> [Int64: Int] {
        let pairs: [(Int64, Int)] = query(
            "SELECT category_id, COUNT(*) FROM transactions WHERE kind = ? AND category_id IS NOT NULL GROUP BY category_id",
            params: [.text(kind.rawValue)]
        ) { stmt in
            (self.colInt64(stmt, 0), Int(self.colInt64(stmt, 1)))
        }
        return Dictionary(uniqueKeysWithValues: pairs)
    }

    public func accounts(includeArchived: Bool = false) -> [Account] {
        let sql = "SELECT id, name_fa, name_en, kind, archived, sort FROM accounts"
            + (includeArchived ? "" : " WHERE archived = 0")
            + " ORDER BY sort, id"
        return query(sql) { stmt in
            Account(
                id: self.colInt64(stmt, 0),
                nameFa: self.colText(stmt, 1),
                nameEn: self.colText(stmt, 2),
                kind: self.colText(stmt, 3),
                archived: self.colInt64(stmt, 4) != 0,
                sort: Int(self.colInt64(stmt, 5))
            )
        }
    }

    public func addAccount(name: String, isFa: Bool) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let sort = scalarInt64("SELECT COALESCE(MAX(sort), 0) + 1 FROM accounts")
        _ = try? run(
            "INSERT INTO accounts(name_fa, name_en, kind, sort) VALUES(?,?,'card',?)",
            params: [.text(trimmed), .text(isFa ? "" : trimmed), .int(sort)]
        )
    }

    public func renameAccount(id: Int64, name: String, isFa: Bool) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let sql = isFa
            ? "UPDATE accounts SET name_fa = ? WHERE id = ?"
            : "UPDATE accounts SET name_en = ? WHERE id = ?"
        _ = try? run(sql, params: [.text(trimmed), .int(id)])
    }

    public func archiveAccount(id: Int64, archived: Bool) {
        _ = try? run("UPDATE accounts SET archived = ? WHERE id = ?", params: [.int(archived ? 1 : 0), .int(id)])
    }

    // MARK: - Transactions

    private func mapTransaction(_ stmt: OpaquePointer) -> Transaction {
        Transaction(
            id: colInt64(stmt, 0),
            kind: TxKind(rawValue: colText(stmt, 1)) ?? .expense,
            date: colText(stmt, 2),
            amount: colInt64(stmt, 3),
            categoryId: colOptionalInt64(stmt, 4),
            accountId: colOptionalInt64(stmt, 5),
            note: colText(stmt, 6),
            createdAt: colText(stmt, 7),
            categoryNameFa: colOptionalText(stmt, 8),
            categoryNameEn: colOptionalText(stmt, 9),
            accountNameFa: colOptionalText(stmt, 10),
            accountNameEn: colOptionalText(stmt, 11)
        )
    }

    public func transactions(
        start: String,
        end: String,
        kind: TxKind? = nil,
        categoryId: Int64? = nil
    ) -> [Transaction] {
        var sql = """
        SELECT t.id, t.kind, t.date, t.amount, t.category_id, t.account_id, t.note, t.created_at,
               c.name_fa, c.name_en, a.name_fa, a.name_en
        FROM transactions t
        LEFT JOIN categories c ON c.id = t.category_id
        LEFT JOIN accounts a ON a.id = t.account_id
        WHERE t.date BETWEEN ? AND ?
        """
        var params: [BindValue] = [.text(start), .text(end)]
        if let kind {
            sql += " AND t.kind = ?"
            params.append(.text(kind.rawValue))
        }
        if let categoryId {
            sql += " AND t.category_id = ?"
            params.append(.int(categoryId))
        }
        sql += " ORDER BY t.date DESC, t.id DESC"
        return query(sql, params: params, map: mapTransaction)
    }

    public func transaction(id: Int64) -> Transaction? {
        let sql = """
        SELECT t.id, t.kind, t.date, t.amount, t.category_id, t.account_id, t.note, t.created_at,
               c.name_fa, c.name_en, a.name_fa, a.name_en
        FROM transactions t
        LEFT JOIN categories c ON c.id = t.category_id
        LEFT JOIN accounts a ON a.id = t.account_id
        WHERE t.id = ?
        """
        return query(sql, params: [.int(id)], map: mapTransaction).first
    }

    public func hasAnyTransactions() -> Bool {
        scalarInt64("SELECT COUNT(*) FROM transactions") > 0
    }

    @discardableResult
    public func addTransaction(
        kind: TxKind,
        date: String,
        amount: Int64,
        categoryId: Int64?,
        accountId: Int64?,
        note: String
    ) -> Int64 {
        (try? run(
            "INSERT INTO transactions(kind, date, amount, category_id, account_id, note, created_at) VALUES(?,?,?,?,?,?,?)",
            params: [
                .text(kind.rawValue),
                .text(date),
                .int(amount),
                .optionalInt(categoryId),
                .optionalInt(accountId),
                .text(note),
                .text(JalaliCalendar.todayISO())
            ]
        )) ?? 0
    }

    public func updateTransaction(
        id: Int64,
        kind: TxKind,
        date: String,
        amount: Int64,
        categoryId: Int64?,
        accountId: Int64?,
        note: String
    ) {
        _ = try? run(
            "UPDATE transactions SET kind=?, date=?, amount=?, category_id=?, account_id=?, note=? WHERE id=?",
            params: [
                .text(kind.rawValue),
                .text(date),
                .int(amount),
                .optionalInt(categoryId),
                .optionalInt(accountId),
                .text(note),
                .int(id)
            ]
        )
    }

    public func deleteTransaction(id: Int64) {
        _ = try? run("DELETE FROM transactions WHERE id = ?", params: [.int(id)])
    }

    // MARK: - Bank SMS Incomplete Transactions

    /// Inserts a bank withdrawal parsed from SMS as an incomplete (uncategorized) expense transaction.
    /// Returns the new transaction id, or `nil` if an entry with the same `hash` already exists.
    @discardableResult
    public func addIncompleteSmsTransaction(
        date: String,
        amount: Int64,
        accountId: Int64?,
        note: String,
        hash: String,
        rawText: String = ""
    ) -> Int64? {
        guard amount > 0 else { return nil }
        return (try? inTransaction {
            if !hash.isEmpty,
               scalarInt64("SELECT COUNT(*) FROM sms_imports WHERE hash = ?", params: [.text(hash)]) > 0 {
                return nil
            }
            let today = JalaliCalendar.todayISO()
            let txId = try run(
                "INSERT INTO transactions(kind, date, amount, category_id, account_id, note, created_at) VALUES(?,?,?,?,?,?,?)",
                params: [
                    .text("expense"),
                    .text(date),
                    .int(amount),
                    .null,
                    .optionalInt(accountId),
                    .text(note),
                    .text(today)
                ]
            )
            _ = try run(
                "INSERT INTO sms_imports(tx_id, hash, raw_text, created_at) VALUES(?,?,?,?)",
                params: [.int(txId), .text(hash), .text(rawText), .text(today)]
            )
            return txId
        }) ?? nil
    }

    public func pendingSmsTransactions() -> [Transaction] {
        let sql = """
        SELECT t.id, t.kind, t.date, t.amount, t.category_id, t.account_id, t.note, t.created_at,
               c.name_fa, c.name_en, a.name_fa, a.name_en
        FROM sms_imports s
        JOIN transactions t ON t.id = s.tx_id
        LEFT JOIN categories c ON c.id = t.category_id
        LEFT JOIN accounts a ON a.id = t.account_id
        WHERE t.category_id IS NULL
        ORDER BY t.date DESC, t.id DESC
        """
        return query(sql, map: mapTransaction)
    }

    public func pendingSmsCount() -> Int {
        Int(scalarInt64(
            "SELECT COUNT(*) FROM sms_imports s JOIN transactions t ON t.id = s.tx_id WHERE t.category_id IS NULL"
        ))
    }

    public func isPendingSmsTx(id: Int64) -> Bool {
        scalarInt64(
            "SELECT COUNT(*) FROM sms_imports s JOIN transactions t ON t.id = s.tx_id WHERE t.id = ? AND t.category_id IS NULL",
            params: [.int(id)]
        ) > 0
    }

    // MARK: - Totals, Rollover & Reports

    public func totals(start: String, end: String) -> PeriodTotals {
        let income = scalarInt64(
            "SELECT COALESCE(SUM(amount), 0) FROM transactions WHERE kind='income' AND date BETWEEN ? AND ?",
            params: [.text(start), .text(end)]
        )
        let savingsWithdrawal = scalarInt64(
            "SELECT COALESCE(SUM(amount), 0) FROM savings_withdrawals WHERE date BETWEEN ? AND ?",
            params: [.text(start), .text(end)]
        )
        let expense = scalarInt64(
            "SELECT COALESCE(SUM(amount), 0) FROM transactions WHERE kind='expense' AND date BETWEEN ? AND ?",
            params: [.text(start), .text(end)]
        )
        let installments = scalarInt64(
            "SELECT COALESCE(SUM(paid), 0) FROM installments WHERE paid > 0 AND paid_date BETWEEN ? AND ?",
            params: [.text(start), .text(end)]
        )
        return PeriodTotals(
            income: income,
            savingsWithdrawal: savingsWithdrawal,
            expense: expense,
            installments: installments
        )
    }

    /// Computes Home rollover balance starting from 1 Mehr 1405 (`JalaliCalendar.balanceStartISO`),
    /// exact parity with `FinanceWeb/js/screens/home.js`.
    public func rolloverBalance(year: Int, month: Int) -> (
        balance: Int64,
        carry: Int64,
        current: PeriodTotals,
        previousExpense: Int64
    ) {
        let (ms, me) = JalaliCalendar.monthRange(year: year, month: month)
        let (py, pm) = JalaliCalendar.addMonths(year: year, month: month, delta: -1)
        let (ps, pe) = JalaliCalendar.monthRange(year: py, month: pm)
        let current = totals(start: ms, end: me)
        let carry: Int64 = ms > JalaliCalendar.balanceStartISO
            ? totals(start: JalaliCalendar.balanceStartISO, end: pe).net
            : 0
        let prevExpense = totals(start: ps, end: pe).expense
        return (carry + current.net, carry, current, prevExpense)
    }

    /// Report totals: installments paid in the period PLUS unpaid portions of installments due in the period.
    public func reportTotals(start: String, end: String) -> ReportTotals {
        let t = totals(start: start, end: end)
        let due = scalarInt64(
            "SELECT COALESCE(SUM(amount - paid), 0) FROM installments WHERE paid < amount AND due_date BETWEEN ? AND ?",
            params: [.text(start), .text(end)]
        )
        return ReportTotals(
            income: t.income,
            savingsWithdrawal: t.savingsWithdrawal,
            expense: t.expense,
            paidInstallments: t.installments,
            dueInstallments: due
        )
    }

    public func overallPosition(
        periodNet: Int64,
        today: JalaliDate = JalaliCalendar.today()
    ) -> OverallPosition {
        let (ms, me) = JalaliCalendar.monthRange(year: today.year, month: today.month)
        return OverallPosition(
            assets: assetsTotal(),
            periodNet: periodNet,
            receivable: debtsOutstanding(direction: .receivable),
            payable: debtsOutstanding(direction: .payable),
            loanDebt: loanTotals(monthStart: ms, monthEnd: me).remaining
        )
    }

    public func categoryBreakdown(start: String, end: String, kind: TxKind = .expense) -> [CategorySlice] {
        let sql = """
        SELECT c.id, COALESCE(c.name_fa, ''), COALESCE(c.name_en, ''), COALESCE(c.color, '#BFC9CA'), COALESCE(SUM(t.amount), 0) AS total
        FROM transactions t
        LEFT JOIN categories c ON c.id = t.category_id
        WHERE t.kind = ? AND t.date BETWEEN ? AND ?
        GROUP BY c.id
        ORDER BY total DESC
        """
        return query(sql, params: [.text(kind.rawValue), .text(start), .text(end)]) { stmt in
            CategorySlice(
                categoryId: self.colOptionalInt64(stmt, 0),
                nameFa: self.colText(stmt, 1),
                nameEn: self.colText(stmt, 2),
                color: self.colText(stmt, 3),
                total: self.colInt64(stmt, 4)
            )
        }
    }

    /// Top 5 slices rule from `home.js`: returns all if `<= 5`, else top 4 + synthetic "Others" (`cid = -1`).
    public func topExpenseSlices(start: String, end: String) -> [CategorySlice] {
        let list = categoryBreakdown(start: start, end: end, kind: .expense).filter { $0.total > 0 }
        guard list.count > 5 else { return list }
        let rest = list.dropFirst(4).reduce(Int64(0)) { $0 + $1.total }
        let others = CategorySlice(
            categoryId: -1,
            nameFa: "سایر",
            nameEn: "Others",
            color: "#9AA3AE",
            total: rest
        )
        return Array(list.prefix(4)) + [others]
    }

    public func reportBundle(start: String, end: String, label: String) -> ReportBundle {
        let totals = reportTotals(start: start, end: end)
        let position = overallPosition(periodNet: totals.net)
        return ReportBundle(
            label: label,
            startISO: start,
            endISO: end,
            totals: totals,
            position: position,
            expenseCategories: categoryBreakdown(start: start, end: end, kind: .expense),
            incomeCategories: categoryBreakdown(start: start, end: end, kind: .income),
            transactions: Array(transactions(start: start, end: end).reversed()),
            savingsWithdrawals: Array(savingsWithdrawals(start: start, end: end).reversed()),
            dueInstallments: dueInstallments(start: start, end: end),
            loans: loans(includeArchived: false)
        )
    }

    // MARK: - Loans & Installments

    private func mapLoan(_ stmt: OpaquePointer) -> Loan {
        Loan(
            id: colInt64(stmt, 0),
            lender: colText(stmt, 1),
            totalAmount: colInt64(stmt, 2),
            installmentCount: Int(colInt64(stmt, 3)),
            installmentAmount: colInt64(stmt, 4),
            dueDay: Int(colInt64(stmt, 5)),
            firstDueDate: colText(stmt, 6),
            takenDate: colText(stmt, 7),
            accountId: colOptionalInt64(stmt, 8),
            note: colText(stmt, 9),
            archived: colInt64(stmt, 10) != 0,
            createdAt: colText(stmt, 11),
            scheduledTotal: colInt64(stmt, 12),
            paidSum: colInt64(stmt, 13),
            doneCount: Int(colInt64(stmt, 14)),
            totalCount: Int(colInt64(stmt, 15)),
            nextDueDate: colOptionalText(stmt, 16)
        )
    }

    private func mapInstallment(_ stmt: OpaquePointer) -> Installment {
        Installment(
            id: colInt64(stmt, 0),
            loanId: colInt64(stmt, 1),
            lender: colText(stmt, 9),
            seq: Int(colInt64(stmt, 2)),
            dueDate: colText(stmt, 3),
            amount: colInt64(stmt, 4),
            paid: colInt64(stmt, 5),
            paidDate: colOptionalText(stmt, 6),
            accountId: colOptionalInt64(stmt, 7),
            note: colText(stmt, 8)
        )
    }

    private static let instSelectSQL = """
    SELECT i.id, i.loan_id, i.seq, i.due_date, i.amount, i.paid, i.paid_date, i.account_id, i.note, l.lender
    FROM installments i JOIN loans l ON l.id = i.loan_id
    """

    public func loans(includeArchived: Bool = false) -> [Loan] {
        let sql = """
        SELECT l.id, l.lender, l.total_amount, l.installment_count, l.installment_amount,
               l.due_day, l.first_due_date, l.taken_date, l.account_id, l.note, l.archived, l.created_at,
               COALESCE((SELECT SUM(amount) FROM installments WHERE loan_id = l.id), 0) AS sched,
               COALESCE((SELECT SUM(paid) FROM installments WHERE loan_id = l.id), 0) AS paid_sum,
               (SELECT COUNT(*) FROM installments WHERE loan_id = l.id AND paid >= amount) AS done,
               (SELECT COUNT(*) FROM installments WHERE loan_id = l.id) AS cnt,
               (SELECT MIN(due_date) FROM installments WHERE loan_id = l.id AND paid < amount) AS next_due
        FROM loans l
        \(includeArchived ? "" : "WHERE l.archived = 0")
        ORDER BY l.archived, l.id DESC
        """
        return query(sql, map: mapLoan)
    }

    public func loan(id: Int64) -> Loan? {
        loans(includeArchived: true).first { $0.id == id }
    }

    public func installments(loanId: Int64) -> [Installment] {
        query("\(Self.instSelectSQL) WHERE i.loan_id = ? ORDER BY i.seq", params: [.int(loanId)], map: mapInstallment)
    }

    public func installment(id: Int64) -> Installment? {
        query("\(Self.instSelectSQL) WHERE i.id = ?", params: [.int(id)], map: mapInstallment).first
    }

    public func upcomingInstallments(
        withinDays days: Int,
        todayISO: String = JalaliCalendar.todayISO()
    ) -> [UpcomingInstallment] {
        let cutoff = JalaliCalendar.shiftDays(todayISO, by: days)
        let items = query(
            "\(Self.instSelectSQL) WHERE i.paid < i.amount AND l.archived = 0 AND i.due_date <= ? ORDER BY i.due_date",
            params: [.text(cutoff)],
            map: mapInstallment
        )
        return items.map { inst in
            UpcomingInstallment(
                installment: inst,
                daysUntilDue: JalaliCalendar.daysBetween(from: todayISO, to: inst.dueDate)
            )
        }
    }

    public func openInstallments() -> [Installment] {
        query(
            "\(Self.instSelectSQL) WHERE l.archived = 0 AND i.paid < i.amount ORDER BY i.due_date, l.lender",
            map: mapInstallment
        )
    }

    public func nextOpenInstallments() -> [Installment] {
        let sql = """
        \(Self.instSelectSQL)
        WHERE l.archived = 0 AND i.paid < i.amount
          AND i.seq = (SELECT MIN(seq) FROM installments WHERE loan_id = i.loan_id AND paid < amount)
        ORDER BY i.due_date
        """
        return query(sql, map: mapInstallment)
    }

    public func paidInstallments(start: String, end: String) -> [PaidInstallmentItem] {
        let items = query(
            "\(Self.instSelectSQL) WHERE i.paid > 0 AND i.paid_date BETWEEN ? AND ? ORDER BY i.paid_date DESC, i.id DESC",
            params: [.text(start), .text(end)],
            map: mapInstallment
        )
        return items.compactMap { i in
            guard let pd = i.paidDate else { return nil }
            return PaidInstallmentItem(
                id: i.id,
                loanId: i.loanId,
                lender: i.lender,
                seq: i.seq,
                dueDate: i.dueDate,
                amount: i.amount,
                paid: i.paid,
                paidDate: pd,
                accountId: i.accountId,
                note: i.note
            )
        }
    }

    public func dueInstallments(start: String, end: String) -> [Installment] {
        query(
            "\(Self.instSelectSQL) WHERE i.due_date BETWEEN ? AND ? ORDER BY i.due_date, l.lender",
            params: [.text(start), .text(end)],
            map: mapInstallment
        )
    }

    /// All installments across all loans (including archived) for the Payment Plan screen.
    public func planInstallments() -> [Installment] {
        query("\(Self.instSelectSQL) ORDER BY i.due_date, l.id", map: mapInstallment)
    }

    public func loanTotals(monthStart: String, monthEnd: String) -> LoanTotals {
        let base = "FROM installments i JOIN loans l ON l.id = i.loan_id WHERE l.archived = 0"
        return LoanTotals(
            remaining: scalarInt64("SELECT COALESCE(SUM(i.amount - i.paid), 0) \(base) AND i.paid < i.amount"),
            doneCount: Int(scalarInt64("SELECT COUNT(*) \(base) AND i.paid >= i.amount")),
            totalCount: Int(scalarInt64("SELECT COUNT(*) \(base)")),
            dueThisMonth: scalarInt64(
                "SELECT COALESCE(SUM(i.amount), 0) \(base) AND i.due_date BETWEEN ? AND ?",
                params: [.text(monthStart), .text(monthEnd)]
            ),
            activeCount: Int(scalarInt64("SELECT COUNT(*) FROM loans WHERE archived = 0"))
        )
    }

    /// Monthly installment schedule: floored average per installment, remainder added to the final installment,
    /// due day clamped to each Jalali month's real length.
    public static func buildSchedule(
        total: Int64,
        count: Int,
        firstDueISO: String,
        dueDay: Int
    ) -> [(seq: Int, dueDate: String, amount: Int64)] {
        let n = max(1, count)
        let per = total / Int64(n)
        let first = JalaliCalendar.toJalali(firstDueISO)
        var out: [(Int, String, Int64)] = []
        out.reserveCapacity(n)
        for i in 0..<n {
            let (y, m) = JalaliCalendar.addMonths(year: first.year, month: first.month, delta: i)
            let day = JalaliCalendar.clampDay(year: y, month: m, day: dueDay)
            let dueISO = JalaliCalendar.toGregorian(year: y, month: m, day: day)
            let amt = (i < n - 1) ? per : (total - per * Int64(n - 1))
            out.append((i + 1, dueISO, amt))
        }
        return out
    }

    @discardableResult
    public func createLoan(
        lender: String,
        total: Int64,
        count: Int,
        dueDay: Int,
        firstDue: String,
        taken: String,
        note: String
    ) -> Int64 {
        (try? inTransaction {
            let sched = Self.buildSchedule(total: total, count: count, firstDueISO: firstDue, dueDay: dueDay)
            let instAmount = sched.first?.amount ?? total
            let loanId = try run(
                """
                INSERT INTO loans(lender, total_amount, installment_count, installment_amount, due_day,
                                  first_due_date, taken_date, note, created_at)
                VALUES(?,?,?,?,?,?,?,?,?)
                """,
                params: [
                    .text(lender),
                    .int(total),
                    .int(Int64(count)),
                    .int(instAmount),
                    .int(Int64(dueDay)),
                    .text(firstDue),
                    .text(taken),
                    .text(note),
                    .text(JalaliCalendar.todayISO())
                ]
            )
            for item in sched {
                try run(
                    "INSERT INTO installments(loan_id, seq, due_date, amount) VALUES(?,?,?,?)",
                    params: [.int(loanId), .int(Int64(item.seq)), .text(item.dueDate), .int(item.amount)]
                )
            }
            return loanId
        }) ?? 0
    }

    public func updateLoan(
        id: Int64,
        lender: String,
        total: Int64,
        count: Int,
        dueDay: Int,
        firstDue: String,
        taken: String,
        note: String,
        archived: Bool,
        rebuild: Bool
    ) {
        _ = try? inTransaction {
            var instAmount = scalarInt64("SELECT installment_amount FROM loans WHERE id = ?", params: [.int(id)])
            if rebuild {
                let existingPaid = Dictionary(
                    installments(loanId: id)
                        .filter { $0.paid > 0 }
                        .map { ($0.seq, $0) },
                    uniquingKeysWith: { first, _ in first }
                )
                let sched = Self.buildSchedule(total: total, count: count, firstDueISO: firstDue, dueDay: dueDay)
                try run("DELETE FROM installments WHERE loan_id = ?", params: [.int(id)])
                for item in sched {
                    let prev = existingPaid[item.seq]
                    let preservedPaid = min(prev?.paid ?? 0, item.amount)
                    try run(
                        """
                        INSERT INTO installments(loan_id, seq, due_date, amount, paid, paid_date, account_id, note)
                        VALUES(?,?,?,?,?,?,?,?)
                        """,
                        params: [
                            .int(id),
                            .int(Int64(item.seq)),
                            .text(item.dueDate),
                            .int(item.amount),
                            .int(preservedPaid),
                            .optionalText(prev?.paidDate),
                            .optionalInt(prev?.accountId),
                            .text(prev?.note ?? "")
                        ]
                    )
                }
                instAmount = sched.first?.amount ?? total
            }
            try run(
                """
                UPDATE loans SET lender=?, total_amount=?, installment_count=?, installment_amount=?,
                       due_day=?, first_due_date=?, taken_date=?, note=?, archived=?
                WHERE id=?
                """,
                params: [
                    .text(lender),
                    .int(total),
                    .int(Int64(count)),
                    .int(instAmount),
                    .int(Int64(dueDay)),
                    .text(firstDue),
                    .text(taken),
                    .text(note),
                    .int(archived ? 1 : 0),
                    .int(id)
                ]
            )
        }
    }

    public func deleteLoan(id: Int64) {
        _ = try? inTransaction {
            try run("DELETE FROM installments WHERE loan_id = ?", params: [.int(id)])
            try run("DELETE FROM loans WHERE id = ?", params: [.int(id)])
        }
    }

    public func payInstallment(
        id: Int64,
        paid: Int64,
        date: String,
        accountId: Int64?,
        note: String = ""
    ) {
        _ = try? run(
            "UPDATE installments SET paid = ?, paid_date = ?, account_id = ?, note = ? WHERE id = ?",
            params: [
                .int(paid),
                .optionalText(paid > 0 ? date : nil),
                .optionalInt(paid > 0 ? accountId : nil),
                .text(note),
                .int(id)
            ]
        )
    }

    // MARK: - Assets & Valuation

    private func mapAsset(_ stmt: OpaquePointer) -> Asset {
        Asset(
            id: colInt64(stmt, 0),
            name: colText(stmt, 1),
            kind: AssetKind(rawValue: colText(stmt, 2)) ?? .other,
            amount: colInt64(stmt, 3),
            note: colText(stmt, 4),
            archived: colInt64(stmt, 5) != 0,
            sort: Int(colInt64(stmt, 6)),
            updatedAt: colText(stmt, 7),
            createdAt: colText(stmt, 8),
            marketKey: colOptionalText(stmt, 9),
            quantity: colDouble(stmt, 10),
            since: colOptionalText(stmt, 11)
        )
    }

    private static let assetSelectSQL = """
    SELECT id, name, kind, amount, note, archived, sort, updated_at, created_at, market_key, quantity, since
    FROM assets
    """

    public func assets(includeArchived: Bool = false) -> [Asset] {
        let sql = Self.assetSelectSQL
            + (includeArchived ? "" : " WHERE archived = 0")
            + " ORDER BY sort, id"
        return query(sql, map: mapAsset)
    }

    public func asset(id: Int64) -> Asset? {
        query("\(Self.assetSelectSQL) WHERE id = ?", params: [.int(id)], map: mapAsset).first
    }

    public func assetsTotal() -> Int64 {
        scalarInt64("SELECT COALESCE(SUM(amount), 0) FROM assets WHERE archived = 0")
    }

    @discardableResult
    public func addAsset(
        name: String,
        kind: AssetKind,
        amount: Int64,
        note: String,
        marketKey: String? = nil,
        quantity: Double = 0,
        since: String? = nil
    ) -> Int64 {
        (try? inTransaction {
            let today = JalaliCalendar.todayISO()
            let sinceDate = (since?.isEmpty == false) ? since! : today
            let sort = scalarInt64("SELECT COALESCE(MAX(sort), 0) + 1 FROM assets")
            let id = try run(
                """
                INSERT INTO assets(name, kind, amount, note, sort, updated_at, created_at, market_key, quantity, since)
                VALUES(?,?,?,?,?,?,?,?,?,?)
                """,
                params: [
                    .text(name),
                    .text(kind.rawValue),
                    .int(amount),
                    .text(note),
                    .int(sort),
                    .text(today),
                    .text(today),
                    .optionalText(marketKey),
                    .double(quantity),
                    .text(sinceDate)
                ]
            )
            if amount != 0 {
                try run(
                    "INSERT INTO asset_history(asset_id, date, old_amount, new_amount, note) VALUES(?,?,?,?,?)",
                    params: [.int(id), .text(sinceDate), .int(0), .int(amount), .text(note)]
                )
            }
            return id
        }) ?? 0
    }

    public func updateAsset(
        id: Int64,
        name: String,
        kind: AssetKind,
        amount: Int64,
        note: String,
        marketKey: String? = nil,
        quantity: Double = 0,
        since: String? = nil
    ) {
        _ = try? inTransaction {
            let today = JalaliCalendar.todayISO()
            let oldAmount = scalarInt64("SELECT amount FROM assets WHERE id = ?", params: [.int(id)])
            try run(
                """
                UPDATE assets SET name=?, kind=?, amount=?, note=?, updated_at=?, market_key=?, quantity=?, since=?
                WHERE id=?
                """,
                params: [
                    .text(name),
                    .text(kind.rawValue),
                    .int(amount),
                    .text(note),
                    .text(today),
                    .optionalText(marketKey),
                    .double(quantity),
                    .optionalText(since),
                    .int(id)
                ]
            )
            if oldAmount != amount && (marketKey == nil || marketKey?.isEmpty == true) {
                try run(
                    "INSERT INTO asset_history(asset_id, date, old_amount, new_amount, note) VALUES(?,?,?,?,?)",
                    params: [.int(id), .text(today), .int(oldAmount), .int(amount), .text(note)]
                )
            }
        }
    }

    /// Manual asset: `delta` is Toman (+/-). Market holding: `delta` is quantity (+/-).
    public func adjustAsset(id: Int64, delta: Double, date: String, note: String) {
        _ = try? inTransaction {
            guard let a = asset(id: id) else { return }
            if let key = a.marketKey, !key.isEmpty {
                let newQty = max(0.0, a.quantity + delta)
                let storedPrice = scalarInt64("SELECT toman FROM prices WHERE market_key = ?", params: [.text(key)])
                let unitPrice: Double = storedPrice > 0
                    ? Double(storedPrice)
                    : (a.quantity > 0 ? Double(a.amount) / a.quantity : 0)
                let newAmount = Int64((newQty * unitPrice).rounded())
                try run(
                    "UPDATE assets SET quantity = ?, amount = ?, updated_at = ? WHERE id = ?",
                    params: [.double(newQty), .int(newAmount), .text(date), .int(id)]
                )
                try run(
                    "INSERT INTO asset_history(asset_id, date, old_amount, new_amount, note) VALUES(?,?,?,?,?)",
                    params: [.int(id), .text(date), .int(a.amount), .int(newAmount), .text(note)]
                )
            } else {
                let newAmount = a.amount + Int64(delta.rounded())
                try run(
                    "UPDATE assets SET amount = ?, updated_at = ? WHERE id = ?",
                    params: [.int(newAmount), .text(date), .int(id)]
                )
                try run(
                    "INSERT INTO asset_history(asset_id, date, old_amount, new_amount, note) VALUES(?,?,?,?,?)",
                    params: [.int(id), .text(date), .int(a.amount), .int(newAmount), .text(note)]
                )
            }
        }
    }

    public func deleteAsset(id: Int64) {
        _ = try? inTransaction {
            try run("DELETE FROM asset_history WHERE asset_id = ?", params: [.int(id)])
            try run("DELETE FROM assets WHERE id = ?", params: [.int(id)])
        }
    }

    // MARK: - Savings Withdrawals (Asset -> Bank Account Balance)

    public func savingsWithdrawals(start: String, end: String) -> [SavingsWithdrawal] {
        let sql = """
        SELECT s.id, s.asset_id, s.date, s.amount, s.account_id, s.note, s.created_at,
               a.name_fa, a.name_en, ast.name
        FROM savings_withdrawals s
        LEFT JOIN accounts a ON a.id = s.account_id
        LEFT JOIN assets ast ON ast.id = s.asset_id
        WHERE s.date BETWEEN ? AND ?
        ORDER BY s.date DESC, s.id DESC
        """
        return query(sql, params: [.text(start), .text(end)]) { stmt in
            SavingsWithdrawal(
                id: self.colInt64(stmt, 0),
                assetId: self.colOptionalInt64(stmt, 1),
                date: self.colText(stmt, 2),
                amount: self.colInt64(stmt, 3),
                accountId: self.colOptionalInt64(stmt, 4),
                note: self.colText(stmt, 5),
                createdAt: self.colText(stmt, 6),
                accountNameFa: self.colOptionalText(stmt, 7),
                accountNameEn: self.colOptionalText(stmt, 8),
                assetName: self.colOptionalText(stmt, 9)
            )
        }
    }

    public func deleteSavingsWithdrawal(id: Int64) {
        _ = try? run("DELETE FROM savings_withdrawals WHERE id = ?", params: [.int(id)])
    }

    /// Converts part or all of an asset into Toman in a bank account:
    /// reduces the asset (logging `asset_history`) and inserts a `savings_withdrawals` row so
    /// the account balance increases WITHOUT counting toward income.
    @discardableResult
    public func convertAssetToAccount(
        id: Int64,
        delta: Double,
        tomanAmount: Int64,
        date: String,
        accountId: Int64?,
        assetNote: String = "",
        txNote: String = ""
    ) -> Int64? {
        guard delta > 0, tomanAmount > 0 else { return nil }
        return (try? inTransaction {
            guard let a = asset(id: id) else { return nil }
            if let key = a.marketKey, !key.isEmpty {
                let rem = a.quantity - delta
                let newQty = rem <= 1e-9 ? 0.0 : (rem * 1e8).rounded() / 1e8
                let storedPrice = scalarInt64("SELECT toman FROM prices WHERE market_key = ?", params: [.text(key)])
                let unitPrice: Double = storedPrice > 0
                    ? Double(storedPrice)
                    : (a.quantity > 0 ? Double(a.amount) / a.quantity : 0)
                let newAmount = Int64((newQty * unitPrice).rounded())
                try run(
                    "UPDATE assets SET quantity = ?, amount = ?, updated_at = ? WHERE id = ?",
                    params: [.double(newQty), .int(newAmount), .text(date), .int(id)]
                )
                try run(
                    "INSERT INTO asset_history(asset_id, date, old_amount, new_amount, note) VALUES(?,?,?,?,?)",
                    params: [.int(id), .text(date), .int(a.amount), .int(newAmount), .text(assetNote)]
                )
            } else {
                let newAmount = max(Int64(0), a.amount - Int64(delta.rounded()))
                try run(
                    "UPDATE assets SET amount = ?, updated_at = ? WHERE id = ?",
                    params: [.int(newAmount), .text(date), .int(id)]
                )
                try run(
                    "INSERT INTO asset_history(asset_id, date, old_amount, new_amount, note) VALUES(?,?,?,?,?)",
                    params: [.int(id), .text(date), .int(a.amount), .int(newAmount), .text(assetNote)]
                )
            }
            let swId = try run(
                "INSERT INTO savings_withdrawals(asset_id, date, amount, account_id, note, created_at) VALUES(?,?,?,?,?,?)",
                params: [
                    .int(id),
                    .text(date),
                    .int(tomanAmount),
                    .optionalInt(accountId),
                    .text(txNote),
                    .text(JalaliCalendar.todayISO())
                ]
            )
            return swId
        }) ?? nil
    }

    public func assetHistory(assetId: Int64) -> [AssetHistory] {
        query(
            "SELECT id, asset_id, date, old_amount, new_amount, note FROM asset_history WHERE asset_id = ? ORDER BY date DESC, id DESC LIMIT 30",
            params: [.int(assetId)]
        ) { stmt in
            AssetHistory(
                id: self.colInt64(stmt, 0),
                assetId: self.colInt64(stmt, 1),
                date: self.colText(stmt, 2),
                oldAmount: self.colInt64(stmt, 3),
                newAmount: self.colInt64(stmt, 4),
                note: self.colText(stmt, 5)
            )
        }
    }

    public func assetHistoryAll() -> [AssetHistory] {
        query("SELECT id, asset_id, date, old_amount, new_amount, note FROM asset_history ORDER BY date, id") { stmt in
            AssetHistory(
                id: self.colInt64(stmt, 0),
                assetId: self.colInt64(stmt, 1),
                date: self.colText(stmt, 2),
                oldAmount: self.colInt64(stmt, 3),
                newAmount: self.colInt64(stmt, 4),
                note: self.colText(stmt, 5)
            )
        }
    }

    // MARK: - Market Prices & Value Series

    public func prices() -> [String: MarketPrice] {
        let rows: [MarketPrice] = query(
            "SELECT market_key, title, toman, change_pct, updated_at FROM prices"
        ) { stmt in
            MarketPrice(
                marketKey: self.colText(stmt, 0),
                title: self.colText(stmt, 1),
                toman: self.colInt64(stmt, 2),
                changePct: self.colDouble(stmt, 3),
                updatedAt: self.colText(stmt, 4)
            )
        }
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.marketKey, $0) })
    }

    public func savePrices(_ rows: [MarketPrice]) {
        _ = try? inTransaction {
            for r in rows {
                try run(
                    "INSERT OR REPLACE INTO prices(market_key, title, toman, change_pct, updated_at) VALUES(?,?,?,?,?)",
                    params: [
                        .text(r.marketKey),
                        .text(r.title),
                        .int(r.toman),
                        .double(r.changePct),
                        .text(r.updatedAt)
                    ]
                )
            }
        }
    }

    public func revalueAssets() {
        _ = try? inTransaction {
            try exec("""
            UPDATE assets
            SET amount = CAST(ROUND(quantity * (SELECT toman FROM prices p WHERE p.market_key = assets.market_key)) AS INTEGER)
            WHERE market_key IS NOT NULL AND EXISTS (SELECT 1 FROM prices p WHERE p.market_key = assets.market_key);
            """)
        }
    }

    public func savePriceHistory(marketKey: String, points: [PriceHistoryPoint]) {
        _ = try? inTransaction {
            for pt in points {
                try run(
                    "INSERT OR REPLACE INTO price_history(market_key, date, toman) VALUES(?,?,?)",
                    params: [.text(marketKey), .text(pt.date), .int(pt.toman)]
                )
            }
        }
    }

    public func priceHistory(marketKey: String) -> [PriceHistoryPoint] {
        query(
            "SELECT date, toman FROM price_history WHERE market_key = ? ORDER BY date",
            params: [.text(marketKey)]
        ) { stmt in
            PriceHistoryPoint(date: self.colText(stmt, 0), toman: self.colInt64(stmt, 1))
        }
    }

    public func priceHistoryLastDate(marketKey: String) -> String? {
        scalarString("SELECT MAX(date) FROM price_history WHERE market_key = ?", params: [.text(marketKey)])
    }

    /// Daily portfolio value series over the last `days` days (`7`, `30`, `182`, `365`),
    /// matching `FinanceWeb/js/market.js` `valueSeries(days)`.
    public func valueSeries(days: Int, todayISO: String = JalaliCalendar.todayISO()) -> AssetValueSeries {
        let count = max(1, days)
        var dates: [String] = []
        dates.reserveCapacity(count)
        for i in stride(from: count - 1, through: 0, by: -1) {
            dates.append(JalaliCalendar.shiftDays(todayISO, by: -i))
        }

        var totals = Array(repeating: 0.0, count: count)
        let live = prices()
        let histAll = assetHistoryAll()
        let histByAsset = Dictionary(grouping: histAll, by: { $0.assetId })

        for a in assets() {
            let start = (a.since?.isEmpty == false) ? a.since! : a.createdAt
            if let key = a.marketKey, !key.isEmpty {
                let hist = priceHistory(marketKey: key)
                let currentPrice: Double = live[key].map { Double($0.toman) }
                    ?? (a.quantity > 0 ? Double(a.amount) / a.quantity : 0)
                var h = 0
                var price: Double = hist.first.map { Double($0.toman) } ?? currentPrice
                for (i, d) in dates.enumerated() {
                    while h < hist.count && hist[h].date <= d {
                        price = Double(hist[h].toman)
                        h += 1
                    }
                    if d < start { continue }
                    totals[i] += a.quantity * (d == todayISO ? currentPrice : price)
                }
            } else {
                let changes = histByAsset[a.id] ?? []
                for (i, d) in dates.enumerated() {
                    if d < start && !changes.contains(where: { $0.date <= d }) { continue }
                    var v: Int64 = changes.first?.oldAmount ?? a.amount
                    for c in changes where c.date <= d {
                        v = c.newAmount
                    }
                    if d == todayISO { v = a.amount }
                    totals[i] += Double(v)
                }
            }
        }

        let points = zip(dates, totals).map { date, val in
            AssetSeriesPoint(date: date, value: Int64(val.rounded()))
        }
        let firstNonZero = points.first(where: { $0.value > 0 })?.value ?? 0
        let lastVal = points.last?.value ?? 0
        let changePct: Double? = firstNonZero > 0
            ? (Double(lastVal - firstNonZero) * 100.0) / Double(firstNonZero)
            : nil
        return AssetValueSeries(points: points, changePercent: changePct)
    }

    // MARK: - Debts

    private func mapDebt(_ stmt: OpaquePointer) -> Debt {
        Debt(
            id: colInt64(stmt, 0),
            direction: DebtDirection(rawValue: colText(stmt, 1)) ?? .receivable,
            counterparty: colText(stmt, 2),
            amount: colInt64(stmt, 3),
            settled: colInt64(stmt, 4),
            date: colText(stmt, 5),
            dueDate: colOptionalText(stmt, 6),
            settledDate: colOptionalText(stmt, 7),
            accountId: colOptionalInt64(stmt, 8),
            note: colText(stmt, 9),
            archived: colInt64(stmt, 10) != 0,
            createdAt: colText(stmt, 11)
        )
    }

    public func debts(direction: DebtDirection) -> [Debt] {
        let sql = """
        SELECT id, direction, counterparty, amount, settled, date, due_date, settled_date,
               account_id, note, archived, created_at
        FROM debts
        WHERE archived = 0 AND direction = ?
        ORDER BY (settled >= amount), COALESCE(due_date, date), id DESC
        """
        return query(sql, params: [.text(direction.rawValue)], map: mapDebt)
    }

    public func debtsOutstanding(direction: DebtDirection) -> Int64 {
        scalarInt64(
            "SELECT COALESCE(SUM(amount - settled), 0) FROM debts WHERE direction = ? AND archived = 0",
            params: [.text(direction.rawValue)]
        )
    }

    public func debtTotals() -> DebtTotals {
        DebtTotals(
            receivableOutstanding: debtsOutstanding(direction: .receivable),
            payableOutstanding: debtsOutstanding(direction: .payable)
        )
    }

    @discardableResult
    public func addDebt(
        direction: DebtDirection,
        counterparty: String,
        amount: Int64,
        date: String,
        dueDate: String?,
        note: String
    ) -> Int64 {
        (try? run(
            "INSERT INTO debts(direction, counterparty, amount, date, due_date, note, created_at) VALUES(?,?,?,?,?,?,?)",
            params: [
                .text(direction.rawValue),
                .text(counterparty),
                .int(amount),
                .text(date),
                .optionalText(dueDate?.isEmpty == true ? nil : dueDate),
                .text(note),
                .text(JalaliCalendar.todayISO())
            ]
        )) ?? 0
    }

    public func updateDebt(
        id: Int64,
        direction: DebtDirection,
        counterparty: String,
        amount: Int64,
        date: String,
        dueDate: String?,
        note: String
    ) {
        _ = try? run(
            "UPDATE debts SET direction=?, counterparty=?, amount=?, date=?, due_date=?, note=? WHERE id=?",
            params: [
                .text(direction.rawValue),
                .text(counterparty),
                .int(amount),
                .text(date),
                .optionalText(dueDate?.isEmpty == true ? nil : dueDate),
                .text(note),
                .int(id)
            ]
        )
    }

    public func settleDebt(id: Int64, settled: Int64, date: String) {
        let maxAmount = scalarInt64("SELECT amount FROM debts WHERE id = ?", params: [.int(id)])
        let clamped = max(Int64(0), min(settled, maxAmount))
        _ = try? run(
            "UPDATE debts SET settled=?, settled_date=? WHERE id=?",
            params: [.int(clamped), .optionalText(clamped > 0 ? date : nil), .int(id)]
        )
    }

    public func deleteDebt(id: Int64) {
        _ = try? run("DELETE FROM debts WHERE id = ?", params: [.int(id)])
    }
}
