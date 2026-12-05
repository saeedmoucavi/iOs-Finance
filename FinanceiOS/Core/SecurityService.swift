import Foundation
import CryptoKit
import Security
import LocalAuthentication
import UserNotifications

public enum BiometryKind: String, Sendable {
    case none
    case faceID
    case touchID
}

public enum SecurityError: LocalizedError {
    case invalidPIN
    case keychainError(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .invalidPIN: return "PIN must be 4 digits."
        case .keychainError(let status): return "Keychain error: \(status)"
        }
    }
}

/// Manages 4-digit PIN (salted SHA-256 in Keychain), Face ID / Touch ID (`LocalAuthentication`),
/// and native local installment reminder notifications (`UNUserNotificationCenter`).
public final class SecurityService: @unchecked Sendable {
    private let serviceName: String
    private let pinHashAccount = "pin_hash"
    private let pinSaltAccount = "pin_salt"
    private let notificationPrefix = "pfd-inst-"

    public init(serviceName: String = "com.financeweb.ios.security") {
        self.serviceName = serviceName
    }

    // MARK: - Keychain Helpers

    private func keychainRead(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func keychainWrite(account: String, value: String) throws {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let statusUpdate = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if statusUpdate == errSecItemNotFound {
            var addQuery = query
            for (k, v) in attributes { addQuery[k] = v }
            let statusAdd = SecItemAdd(addQuery as CFDictionary, nil)
            guard statusAdd == errSecSuccess else {
                throw SecurityError.keychainError(statusAdd)
            }
        } else if statusUpdate != errSecSuccess {
            throw SecurityError.keychainError(statusUpdate)
        }
    }

    private func keychainDelete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    // MARK: - PIN Lock (Salted SHA-256)

    public var hasPIN: Bool {
        keychainRead(account: pinHashAccount) != nil
    }

    private static func randomSaltHex(byteCount: Int = 16) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let rc = SecRandomCopyBytes(kSecRandomDefault, byteCount, &bytes)
        if rc != errSecSuccess {
            for i in 0..<byteCount { bytes[i] = UInt8.random(in: 0...255) }
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    public static func sha256Hex(salt: String, pin: String) -> String {
        let digest = SHA256.hash(data: Data((salt + pin).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let ab = Array(a.utf8)
        let bb = Array(b.utf8)
        guard ab.count == bb.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<ab.count {
            diff |= ab[i] ^ bb[i]
        }
        return diff == 0
    }

    public func setPIN(_ pin: String) throws {
        let clean = Formatters.toLatinDigits(pin).filter { $0 >= "0" && $0 <= "9" }
        guard clean.count == 4 else { throw SecurityError.invalidPIN }
        let salt = Self.randomSaltHex(byteCount: 16)
        let hash = Self.sha256Hex(salt: salt, pin: clean)
        try keychainWrite(account: pinSaltAccount, value: salt)
        try keychainWrite(account: pinHashAccount, value: hash)
    }

    public func verifyPIN(_ pin: String) -> Bool {
        guard let salt = keychainRead(account: pinSaltAccount),
              let storedHash = keychainRead(account: pinHashAccount) else {
            return false
        }
        let clean = Formatters.toLatinDigits(pin)
        let candidate = Self.sha256Hex(salt: salt, pin: clean)
        return Self.constantTimeEquals(candidate, storedHash)
    }

    public func clearPIN() {
        keychainDelete(account: pinHashAccount)
        keychainDelete(account: pinSaltAccount)
    }

    // MARK: - Face ID / Touch ID

    public func availableBiometry() -> BiometryKind {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        default: return .none
        }
    }

    public func authenticateBiometrics(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = ""
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }

    // MARK: - Local Installment Notifications

    public func requestNotificationAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    public func notificationAuthorizationStatus() async -> UNAuthorizationStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus
    }

    public func clearInstallmentReminders() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(notificationPrefix) }
        if !ids.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    /// Schedules local 9:00 AM notifications `reminderDays` before due date AND on due date
    /// for open installments (respecting iOS's 64-pending-notification limit by capping at 60).
    public func scheduleInstallmentReminders(
        installments: [Installment],
        reminderDays: Int,
        lang: AppLanguage,
        unit: CurrencyUnit,
        faDigits: Bool
    ) async {
        await clearInstallmentReminders()
        let status = await notificationAuthorizationStatus()
        guard status == .authorized || status == .provisional else { return }

        let center = UNUserNotificationCenter.current()
        let daysBefore = max(1, min(15, reminderDays))
        let now = Date()
        let gregorian = Calendar(identifier: .gregorian)
        var scheduled = 0
        let maxPending = 60

        for inst in installments where !inst.isPaid {
            guard scheduled < maxPending else { break }

            let seqStr = Formatters.digits(inst.seq, lang: lang, faDigits: faDigits)
            let amtStr = Formatters.formatMoney(
                inst.remaining,
                unit: unit,
                lang: lang,
                faDigits: faDigits,
                withUnit: true
            )
            let title = L.t("notify_title", lang: lang)
            let baseBody = L.t("ics_title", lang: lang, seqStr, inst.lender) + " · " + amtStr

            let reminderISO = JalaliCalendar.shiftDays(inst.dueDate, by: -daysBefore)
            let targets: [(suffix: String, iso: String, body: String)] = [
                ("before", reminderISO, baseBody + " (\(L.t("days_left", lang: lang, Formatters.digits(daysBefore, lang: lang, faDigits: faDigits))))"),
                ("due", inst.dueDate, baseBody + " (\(L.t("due_today", lang: lang)))")
            ]

            for target in targets {
                guard scheduled < maxPending else { break }
                guard let fireDate = JalaliCalendar.localDate(fromISO: target.iso, hour: 9, minute: 0),
                      fireDate > now else {
                    continue
                }
                var comps = gregorian.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
                comps.calendar = gregorian
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = target.body
                content.sound = .default

                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let id = "\(notificationPrefix)\(inst.id)-\(target.suffix)"
                let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
                try? await center.add(request)
                scheduled += 1
            }
        }
    }
}
