import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../data/models/enums.dart';
import 'reminders_provider.dart';

/// نافذة «تذكير متقدّم»: نمطان لا يغطّيهما التكرار العاديّ —
/// 1) **تكرار محدود**: كرّر يوميًّا/أسبوعيًّا/شهريًّا لعددٍ محدّد من المرّات
///    (مثل: علاج أسبوعيّ ٤ أسابيع).
/// 2) **مواعيد مخصّصة**: عدّة مواعيد، كل موعد بتاريخه ووقته، يرنّ في كلٍّ ثم ينتهي.
Future<void> showAdvancedReminderSheet(BuildContext context) async {
  final provider = context.read<RemindersProvider>();
  final titleCtrl = TextEditingController();

  int mode = 0; // 0 = تكرار محدود · 1 = مواعيد مخصّصة
  ReminderRepeat repeat = ReminderRepeat.weekly;
  int count = 4;
  DateTime start = DateTime.now().add(const Duration(hours: 1));
  final List<DateTime> customTimes = [];
  ReminderImportance importance = ReminderImportance.critical;

  final fmtDate = DateFormat('EEE d MMM', 'ar');
  final fmtTime = DateFormat('h:mm a', 'ar');

  Future<DateTime?> pickDateTime(BuildContext ctx, DateTime initial) async {
    final d = await showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (d == null || !ctx.mounted) return null;
    final t = await showTimePicker(
        context: ctx, initialTime: TimeOfDay.fromDateTime(initial));
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          final scheme = Theme.of(context).colorScheme;
          Widget label(String t) => Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 8),
                child: Text(t,
                    style: TextStyle(
                        color: scheme.primary, fontWeight: FontWeight.bold)),
              );

          String repeatWord(ReminderRepeat r) => switch (r) {
                ReminderRepeat.daily => 'يوميًّا',
                ReminderRepeat.weekly => 'أسبوعيًّا',
                ReminderRepeat.monthly => 'شهريًّا',
                _ => 'أسبوعيًّا',
              };

          return Padding(
            padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 4,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Text('تذكير متقدّم',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'العنوان',
                      hintText: 'مثال: دواء الضغط',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  // اختيار النمط
                  label('النمط'),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('تكرار محدود')),
                      ButtonSegment(value: 1, label: Text('مواعيد مخصّصة')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => setState(() => mode = s.first),
                  ),

                  // ===== النمط 1: تكرار محدود =====
                  if (mode == 0) ...[
                    label('التكرار'),
                    Wrap(
                      spacing: 8,
                      children: [
                        ReminderRepeat.daily,
                        ReminderRepeat.weekly,
                        ReminderRepeat.monthly,
                      ].map((r) {
                        return ChoiceChip(
                          label: Text(repeatWord(r)),
                          selected: repeat == r,
                          onSelected: (_) => setState(() => repeat = r),
                        );
                      }).toList(),
                    ),
                    label('عدد المرّات'),
                    Row(
                      children: [
                        IconButton.filledTonal(
                          onPressed:
                              count > 2 ? () => setState(() => count--) : null,
                          icon: const Icon(Icons.remove),
                        ),
                        Expanded(
                          child: Text('$count ${repeatWord(repeat)}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                        IconButton.filledTonal(
                          onPressed:
                              count < 60 ? () => setState(() => count++) : null,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    label('أوّل موعد'),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await pickDateTime(context, start);
                        if (picked != null) setState(() => start = picked);
                      },
                      icon: const Icon(Icons.event),
                      label: Text('${fmtDate.format(start)} • '
                          '${fmtTime.format(start)}'),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'يرنّ ${repeatWord(repeat)} لمدّة $count مرّات ثم يتوقّف.',
                        style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurface.withOpacity(0.6)),
                      ),
                    ),
                  ],

                  // ===== النمط 2: مواعيد مخصّصة =====
                  if (mode == 1) ...[
                    label('المواعيد (كل موعد بتاريخه ووقته)'),
                    ...customTimes.asMap().entries.map((e) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          dense: true,
                          leading: CircleAvatar(
                              radius: 14,
                              child: Text('${e.key + 1}',
                                  style: const TextStyle(fontSize: 12))),
                          title: Text('${fmtDate.format(e.value)} • '
                              '${fmtTime.format(e.value)}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () =>
                                setState(() => customTimes.removeAt(e.key)),
                          ),
                        ),
                      );
                    }),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final init = customTimes.isNotEmpty
                            ? customTimes.last.add(const Duration(days: 1))
                            : start;
                        final picked = await pickDateTime(context, init);
                        if (picked != null) {
                          setState(() => customTimes
                            ..add(picked)
                            ..sort());
                        }
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة موعد'),
                    ),
                    if (customTimes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'يرنّ في ${customTimes.length} موعدًا ثم يتوقّف.',
                          style: TextStyle(
                              fontSize: 12.5,
                              color: scheme.onSurface.withOpacity(0.6)),
                        ),
                      ),
                  ],

                  // مستوى الأهمية
                  label('الأهمية'),
                  Wrap(
                    spacing: 8,
                    children: [
                      (ReminderImportance.critical, 'لا يُفوَّت'),
                      (ReminderImportance.high, 'عالية'),
                      (ReminderImportance.medium, 'متوسّطة'),
                    ].map((e) {
                      return ChoiceChip(
                        label: Text(e.$2),
                        selected: importance == e.$1,
                        onSelected: (_) => setState(() => importance = e.$1),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 20),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52)),
                    onPressed: () async {
                      final title = titleCtrl.text.trim().isEmpty
                          ? 'تذكير'
                          : titleCtrl.text.trim();
                      final now = DateTime.now();
                      try {
                        if (mode == 0) {
                          // تكرار محدود: repeat + عدد مرّات (doseCount).
                          await provider.setStandalone(
                            start,
                            repeat,
                            title,
                            importance: importance,
                            doseCount: count,
                          );
                        } else {
                          final valid = customTimes
                              .where((t) => t.isAfter(now))
                              .toList()
                            ..sort();
                          if (valid.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('أضِف موعدًا واحدًا مستقبليًّا على الأقلّ')),
                            );
                            return;
                          }
                          await provider.setStandalone(
                            valid.first,
                            ReminderRepeat.once,
                            title,
                            importance: importance,
                            customTimes: valid,
                          );
                        }
                        if (context.mounted) Navigator.pop(context);
                      } catch (_) {
                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تعذّر الحفظ')),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.check),
                    label: const Text('حفظ'),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  titleCtrl.dispose();
}
