# Clip — کلیپ‌بورد منو بار macOS (طرح تأییدشده ۲۰۲۶-۱۰-۲۹)

اپ منو بار برای macOS، شبیه Maccy، فقط‌متن. مسیر پروژه: `00-Personal/clip/` (خارج از گیت، مثل flow و flag-input).

## دامنه

- **در دامنه:** رصد کلیپ‌بورد متنی، تاریخچه با dedupe و سقف ۲۰۰، پنجره پاپ‌اور با جستجو و ناوبری کیبورد، Paste خودکار در برنامه قبلی، حذف مورد، پاک کردن کل تاریخچه.
- **خارج از دامنه:** ذخیره تصویر/فایل، سنجاق، میانبر جهانی، همگام‌سازی iCloud، رمزنگاری، رد برنامه‌های رمزعبور.

## رصد کلیپ‌بورد (تصمیم: Polling)

Timer هر ۰.۵ ثانیه `NSPasteboard.general.changeCount` را می‌خواند؛ اگر عوض شده بود و نوع `public.utf8-plain-text` (یا `NSString` fallback) داشت، متن خوانده و ثبت می‌شود.

دلایل رد گزینه‌های دیگر: نوتیفیکیشن pasteboard فقط به اپ خودی می‌رسد؛ CGEventTap نیازمند Accessibility و پیچیدگی بی‌مورد است.

## فایل‌ها و مرزها

| فایل | نقش | وابستگی |
|---|---|---|
| `Sources/Core.swift` | `ClipboardItem` (id, text, date, sourceBundleId) و `Store` — خواندن/نوشتن JSON اتمی | Foundation فقط |
| `Sources/PasteEngine.swift` | polling، dedupe، به‌دست‌آوردن `frontmostApplication`، بازگرداندن تمرکز، تزریق ⌘V، حذف/پاک‌سازی | Core، AppKit |
| `Sources/Views.swift` | SwiftUI: نوار جستجو + لیست تاریخچه + پیش‌نمایش تک‌خطی + زمان نسبی | Core |
| `Sources/main.swift` | `NSStatusItem` + `NSPopover`، `AppDelegate`، حلقه RunLoop | همه |
| `Info.plist` | `LSUIElement=true`، bundle id `dev.mehdi.clip` | — |
| `build.sh` | swiftc universal (arm64 + x86_64)، نصب در /Applications یا ~/Applications | — |
| `test.sh` | کامپایل و اجرای تست‌های واحد با swiftc | Core |

منطق خالص (Store، dedupe، فیلتر جستجو) در `Core.swift` بدون AppKit می‌نشیند تا قابل تست باشد؛ PasteEngine و Views لایه نازک system-facing هستند.

## مدل داده و ذخیره‌سازی

`~/Library/Application Support/Clip/history.json`:

```json
{ "items": [ { "id": "uuid", "text": "...", "date": 1793000000, "sourceBundleId": "com.apple.Safari" } ] }
```

- نوشتن اتمی: encode به `history.json.tmp` سپس `FileManager.replaceItem`.
- رمزعبور/توکن‌های طولی در دیسک روشن ذخیره می‌شوند (کاربر امنیت را اولویت ندانسته). برای کاهش ریسک، متن ۲۰۰۰ کاراکتر به بالا بریده می‌شود.
- فایل خراب یا غیرقابل‌decode ⇒ تاریخچه خالی شروع می‌شود و نسخه بکاپ `history.json.corrupt-<ts>` نگه داشته می‌شود.

## جریان Paste

1. Poller تغییر را ثبت می‌کند و نام/پید‌آی‌دی برنامه‌ای که در لحظه کپی frontmost بود را یادداشت می‌کند.
2. کاربر آیکون منو را می‌زند ⇒ `NSPopover` باز می‌شود؛ focus روی فیلد جستجو.
3. تایپ ⇒ فیلتر case-insensitive روی substring. ↑/↓ حرکت، Enter یا کلیک ⇒ انتخاب. ⌘Delete ⇒ حذف مورد. Esc ⇒ بستن.
4. بعد از انتخاب: popover بسته، متن روی pasteboard (با preserveChangeCount صحیح)، `previousApp.activate(options: [.activateIgnoringOtherApps])`، ۱۵۰ms صبر، سپس `CGEvent(keyDown/keyUp V + command)` به `cghidEventTap`.
5. Failure mode: اگر activate نشد یا event ارسال نشد، متن روی کلیپ‌بورد می‌ماند و popover بسته شده است — کاربر خودتان Paste می‌کند. هیچ مسیری وجود ندارد که محتوای انتخاب‌شده گم شود.

## dedupe و سقف

- اگر محتوای یکسانی از قبل هست، آیتم قدیمی حذف و نسخه جدید با timestamp تازه به ابتدای لیست می‌آید.
- بعد از درج، اگر تعداد > ۲۰۰ شد، انتهای لیست بریده می‌شود.
- متن خالی یا فقط‌whitespace ثبت نمی‌شود.

## UI

سلیقه ثبت‌شده کاربر: شیشه‌ای translucent، حاشیه کم. پاپ‌اور عرض ثابت ۳۶۰pt، ارتفاع متغیر تا ۴۸۰pt. ردیف‌ها: پیش‌نمایش تک‌خطی (truncation میانی)، زمان نسبی فارسی-سازگار با RTL. لیست LTR چون متن‌های کپی‌شده مخلوط است؛ فونت سیستمی. آیتم منو: باز کردن، پاک کردن تاریخچه، خروج.

## خطاها

| حالت | رفتار |
|---|---|
| JSON خراب | بکاپ corrupt + شروع خالی، بدون crash |
| متن خیلی بلند | برش ۲۰۰۰ کاراکتر، برچسب «بریده‌شده» در UI |
| برنامه مقصد بسته شده | فقط کپی روی pasteboard + notification کوتاه، بدون ⌘V |
| pasteboard دسترسی نداشت (نوع نامشخص) | نادیده‌گرفتن، بدون ثبت |

## تست

`test.sh` با swiftc روی `Core` (بدون AppKit):
- dedupe: درج متن یکسان ⇒ یک آیتم با timestamp جدید در ابتدا.
- سقف: ۲۰۱ درج ⇒ ۲۰۰، قدیمی‌ترین حذف.
- جستجو: فیلتر case-insensitive و substring، ترتیب جدیدترین اول.
- encode/decode: round-trip با newline، emoji، کاراکترهای فارسی.
- متن whitespace-only ثبت نمی‌شود.

بخش‌های system-facing (polling، CGEvent، popover) در دستگاه واقعی دستی بررسی می‌شوند: کپی از Safari/Terminal/iMessage، جستجو، Enter، و تأیید paste در برنامه قبلی.
