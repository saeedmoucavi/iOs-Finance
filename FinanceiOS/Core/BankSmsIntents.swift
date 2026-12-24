import AppIntents
import Foundation

/// Native iOS 16+ Shortcuts AppIntent so Apple Shortcuts Message Automations can log Iranian
/// bank withdrawal SMS messages directly into `finance.db` in the background (even while locked)
/// as incomplete transactions awaiting category selection when the user opens FinanceiOS.
@available(iOS 16.0, *)
public struct ImportBankSmsIntent: AppIntent {
    public static var title: LocalizedStringResource = "ثبت پیامک برداشت بانکی"
    public static var description = IntentDescription(
        "پیامک برداشت بانک را به‌صورت تراکنش ناقص ثبت می‌کند تا هنگام باز کردن برنامه فقط دسته‌بندی آن را انتخاب کنید."
    )
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "متن پیامک")
    public var messageText: String

    public static var parameterSummary: some ParameterSummary {
        Summary("ثبت برداشت از \(\.$messageText)")
    }

    public init() {}

    public init(messageText: String) {
        self.messageText = messageText
    }

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let db = try FinanceDB()
        let result = BankSmsService.importSmsText(messageText, into: db, respectEnabledSetting: true)
        if result.disabled {
            return .result(dialog: "ابتدا «پیامک برداشت بانکی» را در بخش بیشتر فعال کنید.")
        }
        if result.added > 0 {
            return .result(dialog: "تراکنش پیامکی ناقص ثبت شد. هنگام باز کردن برنامه دسته را انتخاب کنید.")
        }
        if result.duplicate > 0 {
            return .result(dialog: "این پیامک قبلاً ثبت شده است.")
        }
        return .result(dialog: "پیامک برداشت بانکی معتبری شناسایی نشد.")
    }
}
