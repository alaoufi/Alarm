# قاعدة بيانات Alerts — البنية وكيفية البناء

## نظرة عامة
- المحرّك: **SQLite** عبر حزمة `sqflite_sqlcipher` (مشفّرة بـ **SQLCipher**).
- اسم الملفّ: `mudhakkarati.db` (في مجلّد قواعد البيانات الخاصّ بالتطبيق).
- إصدار المخطّط (schema version): **20** وقت كتابة هذا الملف (2026-08-06)؛ الكود الحاليّ على **21** (`_dbVersion` في `app_database.dart`)، فراجع `_onUpgrade` للفرق.
- الإنشاء والترقية في: `lib/data/database/app_database.dart` (الدالّتان `_onCreate` و`_onUpgrade`).
- التشفير: مفتاح يُدار عبر `DbKeyManager` (يُنشأ ويُخزَّن في التخزين الآمن `flutter_secure_storage`). القواعد النصّية القديمة تُرحَّل تلقائيًّا إلى مشفّرة عند أول فتح.

## البناء التلقائيّ
لا حاجة لأي خطوة يدويّة: عند أول تشغيل يُنشئ التطبيق القاعدة كاملةً مشفّرةً،
ويزرع التصنيفات الافتراضية. عند ترقية التطبيق تعمل `_onUpgrade` تدريجيًّا حسب
`oldVersion` للحفاظ على البيانات.

## الجداول

### categories — التصنيفات
| العمود | النوع | ملاحظات |
|---|---|---|
| id | INTEGER PK AUTOINCREMENT | |
| name | TEXT NOT NULL | |
| color | INTEGER NOT NULL | لون ARGB |
| icon_code | INTEGER NOT NULL | فهرس الأيقونة في kCategoryIcons |
| position | INTEGER NOT NULL DEFAULT 0 | الترتيب |

بذور افتراضية: شخصي، عمل، مهم، مواعيد، أفكار.

### notes — الملاحظات
الأعمدة: `id, uuid, title, content, type('text'), color, is_pinned, is_favorite,
is_archived, is_locked, is_deleted, deleted_at, category_id, image_path,
audio_path, pdf_path, drawing_path, bg_style, gradient, rule_on_line,
rule_thickness, rule_opacity, rule_line_height, created_at, updated_at`.
مفتاح خارجيّ: `category_id → categories(id) ON DELETE SET NULL`.

### checklist_items — عناصر قوائم المهام
`id, note_id(FK→notes ON DELETE CASCADE), text, is_done, position, is_task`.

### tags — الوسوم
`id, name UNIQUE, color`.

### note_tags — ربط الملاحظات بالوسوم (كثير-لكثير)
`note_id, tag_id` مفتاح مركّب، وكلاهما FK بحذف تعاقبيّ.

### reminders — التذكيرات/المنبّهات
الأعمدة: `id, note_id(FK→notes CASCADE), title, time(ms), repeat('once'),
is_active, notification_id, importance('high'), pre_alerts, location,
attachment, interval_days, interval_hours, dose_count, course_days, color`.

### info_entries — قاعدة المعلومات الداخلية
`id, main_specialty, sub_specialty, topic, brief, detail, notes, source, created_at`.
فهرس على (main_specialty, sub_specialty).

### med_doses — سجلّ جرعات الدواء
`id, name, dose, status('taken'), at(ms)`.

### reminder_log — سجلّ التنبيهات المنفّذة
`id, reminder_id, title, at(ms)`.

## الفهارس
`idx_notes_uuid, idx_notes_category, idx_notes_flags(is_deleted,is_archived),
idx_checklist_note, idx_reminders_note, idx_info_specialty`.

## ملفّ SQL جاهز
انظر `database_schema.sql` في هذا الأرشيف — يحتوي عبارات `CREATE TABLE`/`CREATE INDEX`
كاملةً كما يبنيها التطبيق (للرجوع أو لإنشاء قاعدة يدويًّا للاختبار).

## المستودعات (طبقة الوصول)
`lib/data/repositories/`: `note_repository`, `category_repository`,
`reminder_repository`, `reminder_log_repository`, `med_repository`,
`info_repository` — كلّها تعمل فوق `AppDatabase.instance`.
