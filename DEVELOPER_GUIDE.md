# دليل المطوّر — Alerts

تطبيق **Alerts**: منبّهات وتذكيرات (Flutter / Android)، عربيّ أوّلًا، يعمل دون
إنترنت، ببوّابة اشتراك (تجربة 10 أيام) وتحديث ذاتيّ ونسخ احتياطي مشفّر.

---

## 1) المتطلّبات
- **Flutter** ≥ 3.22.0 و **Dart** SDK ≥ 3.4.0 (`environment` في `pubspec.yaml`).
- **JDK 17**.
- **Android SDK**: compileSdk 36 · targetSdk 35 · minSdk 26 (أندرويد 8.0+).
- منصّة الإصدار الحاليّة: **أندرويد فقط** (البنية تدعم iOS لاحقًا).

## 2) التشغيل السريع
```bash
flutter pub get
flutter run                # على جهاز/محاكي متصل
flutter analyze            # فحص ثابت
flutter test               # اختبارات (مجلّد test/)
```

## 3) البناء
```bash
# APK للتوزيع المباشر (لكل معماريّة على حدة)
flutter build apk --release --split-per-abi \
  --build-name=1.0.X --build-number=X

# App Bundle لقوقل بلاي (موقَّع)
flutter build appbundle --release --build-name=1.0.X --build-number=X
# الناتج: build/app/outputs/bundle/release/app-release.aab
```
> رقم النسخة يُمرَّر عبر `--build-name`/`--build-number`؛ في CI يُشتقّ من رقم التشغيل.

## 4) بنية المشروع
```
lib/
  main.dart                # الإقلاع: تهيئة الخدمات ثم runApp
  app.dart                 # MaterialApp + ترتيب البوّابات
  core/                    # l10n (app_strings.dart)، theme، time، إلخ
  data/
    database/app_database.dart   # إنشاء/ترقية SQLite المشفّرة (انظر DATABASE.md)
    models/                # النماذج + enums
    repositories/          # طبقة الوصول للبيانات
  features/                # الشاشات حسب الميزة
    reminders/ home/ editor/ meds/ backup/ sync/ security/
    subscription/          # بوّابة الاشتراك + شاشة الدفع + فتح المالك
    update/                # بوّابة التحديث الإلزاميّ
  services/                # notification, subscription, update, feedback, backup...
  widgets/                 # عناصر واجهة مشتركة
assets/  fonts/ sounds/
android/                   # إعداد أندرويد + التوقيع
store/                     # أصول ونصوص قوقل بلاي (انظر store/PLAY_CHECKLIST.md)
```

## 5) ترتيب البوّابات (app.dart)
```
ForceUpdateGate → SubscriptionGate → AppLockGate → RootScreen
```
- **ForceUpdateGate** (`features/update/`): يفحص `version.json`؛ إن وُجد إصدار أحدث
  مع إنترنت يحجب التطبيق ويطلب التحديث (مع حفظ البيانات).
- **SubscriptionGate** (`features/subscription/`): تجربة 10 أيام ثم اشتراك بلاي.
- **AppLockGate**: قفل بيومتري اختياريّ.

## 6) قاعدة البيانات
SQLite مشفّرة (SQLCipher) — التفاصيل الكاملة في **DATABASE.md** و**database_schema.sql**.
تُبنى تلقائيًّا عند أول تشغيل؛ الترقيات في `_onUpgrade`.

## 7) الاشتراك + التجربة + فتح المالك
ملفّ `lib/services/subscription_service.dart`:
- تجربة **10 أيام** محليّة من أول تشغيل (`sub_first_launch_ms` في SharedPreferences).
- بعدها اشتراك **قوقل بلاي** عبر `in_app_purchase` (منتجات:
  `alerts_sub_monthly` / `alerts_sub_semiannual` / `alerts_sub_yearly`).
- **فتح المالك**: ضغطة مطوّلة على شارة شاشة الاشتراك ← إدخال رمز ← وصول دائم.
  الرمز مخزَّن كبصمة **SHA-256** فقط في `_ownerHash`.
  - **الرمز الحاليّ:** لدى المالك فقط (لا يُكتب في المستودع لأنه عامّ).
  - **لتغييره:** احسب `sha256` للرمز الجديد وضعه مكان `_ownerHash`:
    ```bash
    python3 -c "import hashlib;print(hashlib.sha256('رمزك'.encode()).hexdigest())"
    ```

## 8) التحديث الذاتيّ
`lib/services/update_service.dart`: يقرأ `version.json` من إصدار GitHub `latest`،
يقارن **اسم النسخة** (لا رقم البناء)، وعند توفّر أحدث يحمّل الـAPK ويشغّل المثبّت.

## 9) النسخ الاحتياطي والمزامنة
`features/backup/` + `services/backup_service.dart`: نسخ محليّة مشفّرة (تصدير/استيراد
بكلمة مرور)، ومزامنة اختيارية مع **Google Drive** (`features/sync/`).

## 10) التوقيع (مهمّ — أمان)
إعداد التوقيع في `android/app/build.gradle.kts` (signingConfigs.release)،
والمفتاح `android/app/alaoufi-release.jks`.
> ⚠️ **تحذير:** المفتاح وكلمته مُودَعان داخل الكود/المستودع (مشروع شخصيّ لتثبيت
> التحديثات فوق بعضها). **قبل النشر على قوقل بلاي** يُنصح بشدّة بنقلهما إلى ملفّ
> `key.properties` خارج المستودع، وتفعيل **Play App Signing**. لا تشارك هذا
> الأرشيف علنًا وهو يحوي المفتاح.

## 11) التكامل المستمرّ (CI)
`.github/workflows/build-apk.yml`:
- يعمل عند الدفع إلى `main` أو يدويًّا.
- يبني APK (split-per-abi) + **AAB** موقَّعين، وينشرهما إلى إصدار `latest`
  مع `version.json` (يشتقّ النسخة من رقم التشغيل: `1.0.<run_number>`).
- روابط ثابتة: `.../releases/latest/download/Alerts.apk` و`Alerts.aab`.

## 12) قوقل بلاي
كل النصوص والصور والخطوات في مجلّد `store/` — خاصّةً `store/PLAY_CHECKLIST.md`
(إنشاء منتجات الاشتراك + تجربة 10 أيام + سياسة الخصوصية + رفع الـAAB).

## 13) اللغات
`lib/core/l10n/app_strings.dart`: خرائط ترجمة لكل لغة (14 لغة). لإضافة مفتاح:
أضِفه في **كل** خريطة لغة بالاسم نفسه (المفاتيح المكرّرة داخل الخريطة الواحدة
تُسبّب خطأ ترجمة). الوصول: `S.of(context).t('key')`.

## 14) ملفّات مرجعية إضافية
- `README.md` / `APP_GUIDE.md` — نظرة عامّة ودليل الاستخدام.
- `CHANGELOG.md` — سجلّ التغييرات.
- `LICENSING.md` — ملاحظات الترخيص/التفعيل (نظام قديم؛ الاعتماد الآن على اشتراك بلاي).
- `docs/privacy.html` — سياسة الخصوصية القابلة للاستضافة.
