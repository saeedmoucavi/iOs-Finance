# داشبورد مالی iOS — FinanceiOS

نسخهٔ بومی آیفون (SwiftUI / iOS 16+) از اپلیکیشن مدیریت مالی شخصی **FinanceWeb** — کاملاً آفلاین، بدون هیچ وابستگی خارجی (Zero Third-Party Dependencies)، با پشتیبانی کامل از تقویم جلالی، فونت فارسی وزیرمتن (Vazirmatn)، ۷ پوستهٔ گرافیکی، قیمت لحظه‌ای طلا/ارز/رمزارز و سازگاری صددرصدی با فایل پایگاه‌دادهٔ `finance.db`.

Native SwiftUI iOS 16+ port of **FinanceWeb** (Personal Finance Dashboard) — 100% offline-first, zero third-party dependencies, full Jalali (Persian) calendar, Vazirmatn typography, 7 visual skins, live TGJU market pricing, Face ID / Touch ID + PIN lock, and seamless `finance.db` compatibility with FinanceWeb, Windows, and Android.

---

## ویژگی‌ها | Key Features

- **رابط کاربری بومی و دوزبانه (فارسی راست‌به‌چپ + انگلیسی):** با فونت رسمی `Vazirmatn` و نمایش استاندارد اعداد فارسی/لاتین و واحد تومان/ریال.
- **۷ پوستهٔ گرافیکی کامل (7 Skins):** Platinum Light، Platinum Dark، Glass Night، Glass Graphite، Glass Snow، Brutal و Soft (Neumorphism).
- **مدیریت کامل مالی:** تراکنش‌ها (هزینه و درآمد)، دسته‌بندی‌ها و کارت‌ها/حساب‌ها، دارایی‌ها (بانک، نقد، طلا، سکه، ارز، رمزارز با قیمت لحظه‌ای TGJU)، بدهی‌ها و طلب‌ها، وام‌ها و برنامهٔ اقساط، و گزارش‌های تحلیلی ماهانه/سالانه.
- **امنیت و یادآور بومی iOS:** قفل پین ۴ رقمی ذخیره در iOS Keychain + ورود با **Face ID / Touch ID** + اعلان‌های محلی روزانه برای سررسید اقساط.
- **خروجی و پشتیبان‌گیری کامل:** خروجی Excel (`.xlsx`) پنج‌صفحه‌ای، فایل تقویم اقساط (`.ics`)، گزارش چاپی HTML و PDF (A4)، و پشتیبان‌گیری/بازیابی مستقیم فایل `finance.db`.
- **حریم خصوصی کامل:** هیچ ردیابی یا سروری وجود ندارد؛ تمامی داده‌ها فقط روی دستگاه شما ذخیره می‌شوند (`PrivacyInfo.xcprivacy` شامل اعلامیه رسمی اپل).

---

## معماری پروژه | Project Architecture

```text
FinanceiOS/
├── project.yml                         # مشخصات XcodeGen (iOS 16+, Swift 5.9, libsqlite3)
├── FinanceiOS.xcodeproj/               # پروژهٔ آمادهٔ Xcode (تولیدشده با اسکریپت یا XcodeGen)
├── scripts/
│   └── generate_xcodeproj.py           # اسکریپت پایتون بدون وابستگی برای بازسازی FinanceiOS.xcodeproj
├── .github/workflows/
│   └── build-ios.yml                   # ساخت خودکار تست + فایل بدون امضای FinanceiOS.ipa روی macos-latest
├── FinanceiOS/
│   ├── App/                            # نقطهٔ ورود اپلیکیشن (@main) و ساختار ناوبری اصلی
│   ├── Models/                         # مدل‌های داده، enumها و ساختارهای دامنه
│   ├── Core/                           # SQLite (FinanceDB)، تقویم جلالی، فرمت‌ها، بازار TGJU، امنیت، خروجی و AppStore
│   ├── Theme/                          # سیستم رنگ ۷ پوسته، تایپوگرافی وزیرمتن و استایل کارت‌ها
│   ├── Components/                     # نمودارهای اختصاصی، آیکون‌ها، تقویم جلالی، صفحه‌کلید مبلغ/پین و کنترل‌ها
│   ├── Views/                          # تمامی صفحات (خانه، تراکنش‌ها، دارایی‌ها، وام‌ها، بدهی‌ها، گزارش‌ها، تنظیمات و شیت‌ها)
│   └── Resources/
│       ├── Assets.xcassets/            # آیکون ۱۰۲۴×۱۰۲۴ بدون شفافیت (RGB)، رنگ Accent و LaunchBackground
│       ├── Fonts/                      # Vazirmatn-Regular.ttf, Vazirmatn-Medium.ttf, Vazirmatn-Bold.ttf
│       ├── Info.plist                  # تنظیمات فارسی/انگلیسی، Face ID، فونت‌ها و ثبت پسوند .db/.sqlite
│       └── PrivacyInfo.xcprivacy       # مانیفست حریم خصوصی اپل (UserDefaults CA92.1)
└── FinanceiOSTests/                    # تست‌های واحد (تقویم جلالی، فرمت‌ها، دیتابیس، اقساط و بازار)
```

---

## سازگاری کامل با `finance.db` (FinanceWeb / ویندوز / اندروید)

### `finance.db` Compatibility

این نسخه دقیقاً از **همان اسکیمای SQLite نسخهٔ ۳** (۱۱ جدول + ۶ ایندکس، ذخیرهٔ مبالغ به‌صورت عدد صحیح تومان) استفاده می‌کند که در نسخهٔ وب (`FinanceWeb`)، ویندوز و اندروید به کار رفته است:

- **ورود فایل (Import):** هنگام ورود هر فایل `finance.db` یا `.sqlite`، اپلیکیشن به‌صورت خودکار بایت‌های هدر WAL را بررسی و در صورت نیاز اصلاح می‌کند، سلامت جداول اصلی (`transactions`, `loans`, `installments`, `categories`) را تأیید می‌کند، پیش از جایگزینی یک بکاپ ایمن (`finance.before-import.db`) می‌گیرد و مهاجرت‌های لازم را اجرا می‌کند.
- **خروجی تک‌فایلی (Export):** هنگام گرفتن پشتیبان، از API بومی `sqlite3_backup` برای ساخت یک فایل تمیز با حالت ژورنال `DELETE` (با نام `finance-<تاریخ‌جلالی>.db`) استفاده می‌شود تا بدون هیچ فایل جانبی `-wal`/`-shm` مستقیماً در **FinanceWeb (`sql.js`)، ویندوز و اندروید** باز شود.

### نحوهٔ انتقال دیتابیس به آیفون | How to Transfer `finance.db`

1. در FinanceWeb / ویندوز / اندروید از بخش تنظیمات گزینهٔ **پشتیبان‌گیری (`finance.db`)** را بزنید.
2. فایل `finance.db` را از طریق iCloud Drive، AirDrop، تلگرام/ایمیل یا کابل به برنامهٔ **Files** آیفون منتقل کنید.
3. یکی از دو روش زیر را انجام دهید:
   - در **FinanceiOS** به **بیشتر ← تنظیمات ← بازیابی پشتیبان** بروید و فایل `finance.db` را انتخاب کنید؛ **یا**
   - در برنامهٔ **Files** روی فایل `.db` / `.sqlite` بزنید و از منوی اشتراک‌گذاری گزینهٔ **داشبورد مالی** را انتخاب کنید.

---

## دریافت `FinanceiOS.ipa` از طریق GitHub Actions (بدون نیاز به مک)

### Building `FinanceiOS.ipa` via GitHub Actions (No Mac Needed)

به دلیل وجود فایل `.github/workflows/build-ios.yml`، نیازی به داشتن سیستم مک برای ساخت فایل `.ipa` ندارید:

1. پوشهٔ `FinanceiOS` را به یک مخزن GitHub (خصوصی یا عمومی) پوش (`git push`) کنید.
2. در گیت‌هاب وارد تب **Actions** شوید و ورک‌فلو **Build iOS IPA** را باز کنید:
   - هر `push` به شاخهٔ `main` به‌صورت خودکار پروژه را با `XcodeGen` می‌سازد، تست‌های واحد را روی شبیه‌ساز آیفون اجرا می‌کند و فایل `FinanceiOS.ipa` را در بخش **Artifacts** قرار می‌دهد.
   - برای انتشار مستقیم در صفحهٔ **Releases**، یا دکمهٔ **Run workflow** را بزنید، یا یک تگ نسخه ایجاد و پوش کنید:
     ```bash
     git tag v1.0.0
     git push origin v1.0.0
     ```
3. فایل **`FinanceiOS.ipa`** را از بخش **Artifacts** یا **Releases** دانلود کنید.

---

## نصب `FinanceiOS.ipa` روی آیفون | Installing on iPhone

از آنجا که فایل خروجی GitHub Actions بدون امضا (Unsigned) است، می‌توانید با هر یک از روش‌های زیر آن را روی آیفون نصب کنید:

### ۱. Sideloadly (توصیه‌شده برای کاربران ویندوز و مک)
1. نرم‌افزار رایگان [Sideloadly](https://sideloadly.io/) را روی ویندوز یا مک نصب کنید (در ویندوز نسخهٔ غیرمایکروسافت‌استور iTunes و iCloud نیز باید نصب باشد).
2. آیفون را با کابل USB به کامپیوتر وصل کنید و روی آیفون گزینهٔ **Trust** را بزنید.
3. فایل `FinanceiOS.ipa` را داخل پنجرهٔ Sideloadly بکشید، Apple ID خود را وارد کنید و روی **Start** بزنید.
4. پس از نصب، در آیفون به مسیر زیر بروید و پروفایل توسعه‌دهنده را تأیید (Trust) کنید:
   `Settings → General → VPN & Device Management → <Your Apple ID> → Trust`
5. در iOS 16 و بالاتر، در صورت درخواست سیستم، **Developer Mode** را از `Settings → Privacy & Security → Developer Mode` فعال کنید.

> **نکته:** با Apple ID رایگان، اپلیکیشن هر ۷ روز نیاز به تمدید امضا دارد؛ Sideloadly قابلیت تمدید خودکار از طریق Wi-Fi را نیز دارد.

### ۲. AltStore (تمدید خودکار با Wi-Fi از طریق کامپیوتر)
1. **AltServer** را روی ویندوز یا مک نصب کرده و اپلیکیشن **AltStore** را روی آیفون نصب کنید.
2. فایل `FinanceiOS.ipa` را به برنامهٔ **Files** آیفون منتقل کنید.
3. وارد **AltStore ← My Apps ← +** شوید و فایل `FinanceiOS.ipa` را انتخاب کنید.
4. هر زمان کامپیوتر و آیفون روی یک Wi-Fi باشند، AltStore به‌صورت خودکار اپلیکیشن را قبل از پایان ۷ روز تمدید می‌کند.

### ۳. SideStore (تمدید مستقیم روی خود آیفون بدون نیاز به کامپیوتر)
1. **SideStore** را طبق راهنمای رسمی آن (همراه با فایل pairing و WireGuard VPN) یک‌بار با کامپیوتر روی آیفون راه‌اندازی کنید.
2. فایل `FinanceiOS.ipa` را داخل **SideStore** انتخاب و نصب کنید.
3. از آن پس می‌توانید مستقیماً روی خود آیفون (بدون نیاز به ویندوز یا مک) اپلیکیشن را تمدید کنید.

### ۴. TrollStore (نصب دائمی بدون محدودیت ۷ روزه)
- اگر نسخهٔ iOS دستگاه شما از **TrollStore** پشتیبانی می‌کند (مثلاً iOS 16.0 تا 16.6.1 / 17.0 در مدل‌های سازگار)، کافی است فایل `FinanceiOS.ipa` را در Files باز کرده و با **TrollStore** به اشتراک بگذارید تا به‌صورت دائمی و بدون نیاز به Apple ID نصب شود.

---

## باز کردن و ساخت مستقیم در Xcode روی macOS

### Building Locally in Xcode (macOS)

پیش‌نیازها: **macOS** با **Xcode 15.0 یا جدیدتر** (پشتیبانی از iOS 16.0+ و Swift 5.9).

1. **باز کردن مستقیم پروژه:**
   فایل `FinanceiOS.xcodeproj` به‌صورت آماده در مخزن قرار دارد؛ کافی است آن را مستقیم با Xcode باز کنید:
   ```bash
   open FinanceiOS.xcodeproj
   ```
2. **بازسازی پروژه در صورت افزودن یا حذف فایل‌ها:**
   - با **XcodeGen** (توصیه‌شده):
     ```bash
     brew install xcodegen
     xcodegen generate
     ```
   - یا با اسکریپت پایتون بدون وابستگی (قابل اجرا در ویندوز، مک و لینوکس):
     ```bash
     python3 scripts/generate_xcodeproj.py
     ```
3. **تنظیم امضا و اجرا روی آیفون واقعی:**
   - در Xcode روی پروژهٔ `FinanceiOS` کلیک کنید، تارگت `FinanceiOS` را انتخاب کرده و به تب **Signing & Capabilities** بروید.
   - در بخش **Team** حساب Apple ID خود را انتخاب کنید (در صورت تداخل نام، `Bundle Identifier` را مثلاً به `com.yourname.financeios` تغییر دهید).
   - آیفون یا یک iPhone Simulator را انتخاب کرده و **`Cmd + R`** (اجرا) یا **`Cmd + U`** (اجرای تست‌های واحد) را بزنید.

4. **ساخت فایل IPA بدون امضا از خط فرمان مک:**
   ```bash
   xcodebuild build \
     -project FinanceiOS.xcodeproj \
     -scheme FinanceiOS \
     -configuration Release \
     -sdk iphoneos \
     -destination "generic/platform=iOS" \
     -derivedDataPath build/DerivedData \
     CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""

   mkdir -p build/ipa/Payload
   cp -R build/DerivedData/Build/Products/Release-iphoneos/FinanceiOS.app build/ipa/Payload/
   (cd build/ipa && zip -qry ../../FinanceiOS.ipa Payload)
   ```

---

## مجوز و حریم خصوصی | Privacy & License

تمامی داده‌های مالی شما به‌صورت محلی در حافظهٔ دستگاه (SQLite در Application Support و PIN هش‌شده در Keychain) نگهداری می‌شوند. تنها ارتباط شبکه‌ای اپلیکیشن دریافت نرخ‌های عمومی طلا، سکه، ارز و رمزارز از API عمومی `api.tgju.org` هنگام مشاهده یا تازه‌سازی صفحهٔ دارایی‌هاست.
