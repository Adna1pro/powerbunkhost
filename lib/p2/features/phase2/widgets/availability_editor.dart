// lib/features/phase2/widgets/availability_editor.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/p2/core/theme/tokens.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../models/models.dart';

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String fmtTime(TimeOfDay t) {
  final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
}

String availSummary(Availability a) {
  if (a.days.isEmpty) return 'Select at least one day';
  final all = a.days.length == 7;
  if (all && a.allDay) return '24/7 · Every day';
  final d = all ? 'Every day' : (a.days.toList()..sort()).map((i) => _dayNames[i]).join(', ');
  if (a.allDay) return '$d · All day';
  final over = a.to.hour * 60 + a.to.minute < a.from.hour * 60 + a.from.minute;
  return '$d · ${fmtTime(a.from)} – ${fmtTime(a.to)}${over ? ' (overnight)' : ''}';
}

/// Days + hours controls. [allowedDays] (optional) disables days outside the set.
class AvailabilityEditor extends StatelessWidget {
  final Availability value;
  final ValueChanged<Availability> onChanged;
  final Set<int>? allowedDays;

  const AvailabilityEditor({
    super.key,
    required this.value,
    required this.onChanged,
    this.allowedDays,
  });

  bool _allowed(int i) => allowedDays == null || allowedDays!.contains(i);

  void _setDays(Set<int> t) =>
      onChanged(value.copyWith(days: allowedDays == null ? t : t.intersection(allowedDays!)));

  void _toggle(int i) {
    final s = Set<int>.of(value.days);
    s.contains(i) ? s.remove(i) : s.add(i);
    onChanged(value.copyWith(days: s));
  }

  Future<void> _pick(BuildContext c, bool from) async {
    final t = await showTimePicker(context: c, initialTime: from ? value.from : value.to,
      builder: (context, child) => Theme(data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme.copyWith(primary: avPurple),
        textTheme: GoogleFonts.poppinsTextTheme(Theme.of(context).textTheme),
      ), child: child!),);
    if (t == null) return;
    // Snap to 15-minute steps: no "9:07 PM" slots. (H15)
    final int m = ((t.hour * 60 + t.minute + 7) ~/ 15 * 15) % (24 * 60);
    final TimeOfDay q = TimeOfDay(hour: m ~/ 60, minute: m % 60);
    onChanged(from ? value.copyWith(from: q) : value.copyWith(to: q));
  }

  @override
  Widget build(BuildContext context) {
    final quick = <String, Set<int>>{
      'Weekdays': {0, 1, 2, 3, 4},
      'Weekends': {5, 6},
      'Every day': {0, 1, 2, 3, 4, 5, 6},
    };
    bool same(Set<int> a, Set<int> b) => a.length == b.length && a.containsAll(b);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('Available days', style: avText(16, weight: FontWeight.w600)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: PbColors.backdrop,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Text('Required',
              style: avText(12, color: avMuted).copyWith(color: avMuted, fontWeight: FontWeight.w500)),
        ),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == 6 ? 0 : 6),
              child: _DayPill(
                label: _dayNames[i][0],
                selected: value.days.contains(i),
                enabled: _allowed(i),
                onTap: () => _toggle(i),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in quick.entries)
          GestureDetector(
            onTap: () => _setDays(e.value),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: same(value.days, e.value.intersection(allowedDays ?? e.value)) &&
                    value.days.isNotEmpty
                    ? avPurple.withValues(alpha: 0.10)
                    : PbColors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: avBorder, width: 1.5),
              ),
              child: Text(e.key, style: avText(12, color: avMuted).copyWith(color: avInk, fontWeight: FontWeight.w600)),
            ),
          ),
      ]),
      const SizedBox(height: 24),
      Text('Hours', style: avText(16, weight: FontWeight.w600)),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: PbColors.backdrop,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: avBorder),
        ),
        child: Row(children: [
          Expanded(
            child: _Seg(
                label: 'All day',
                selected: value.allDay,
                onTap: () => onChanged(value.copyWith(allDay: true))),
          ),
          Expanded(
            child: _Seg(
                label: 'Set hours',
                selected: !value.allDay,
                onTap: () => onChanged(value.copyWith(allDay: false))),
          ),
        ]),
      ),
      if (!value.allDay) ...[
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _TimeField('From', fmtTime(value.from), () => _pick(context, true))),
          const SizedBox(width: 12),
          Expanded(child: _TimeField('To', fmtTime(value.to), () => _pick(context, false))),
        ]),
        if (value.from == value.to)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Start and end time can’t be the same.',
                style: avText(12, color: avMuted).copyWith(color: avPurple)),
          ),
      ],
      const SizedBox(height: 18),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: avPurple.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(Icons.calendar_month_outlined, color: avPurple),
          const SizedBox(width: 12),
          Expanded(
            child: Text(availSummary(value),
                style: avText(14).copyWith(fontWeight: FontWeight.w600, color: avInk)),
          ),
        ]),
      ),
    ]);
  }
}

class _DayPill extends StatelessWidget {
  final String label;
  final bool selected, enabled;
  final VoidCallback onTap;
  const _DayPill({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : 0.35,
    child: GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(

          color: selected ? avPurple : PbColors.white,
          borderRadius: BorderRadius.circular(24),
          border: selected ? null : Border.all(color: avBorder, width: 1.5),
        ),
        child: Text(label,
            maxLines: 1,
            style: TextStyle(fontFamily: 'PlusJakartaSans', 
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? PbColors.white : avInk,
            )),
      ),
    ),
  );
}

class _Seg extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Seg({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(

        color: selected ? avPurple : Colors.transparent,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(label,
          style: avText(14).copyWith(
            fontWeight: FontWeight.w600,
            color: selected ? PbColors.white : avMuted,
          )),
    ),
  );
}

class _TimeField extends StatelessWidget {
  final String label, value;
  final VoidCallback onTap;
  const _TimeField(this.label, this.value, this.onTap);

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: avBorder, width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: avText(12, color: avMuted)),
        const SizedBox(height: 2),
        Row(children: [
          Expanded(child: Text(value, style: avText(13, weight: FontWeight.w500))),
          Icon(Icons.access_time, size: 18, color: avMuted),
        ]),
      ]),
    ),
  );
}

Color get avInk => Tk.text;
Color get avMuted => Tk.text2;
Color get avPurple => Tk.text;
Color get avBorder => Tk.border;
Color get avTint => Tk.surface2;
TextStyle avText(double size, {FontWeight weight = FontWeight.w400, Color? color}) =>
    TextStyle(fontFamily: 'PlusJakartaSans', fontSize: size, fontWeight: weight, color: color ?? avInk);

class AvailabilityAction extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onPressed;
  const AvailabilityAction({super.key, required this.label, this.enabled = true, required this.onPressed});
  @override
  Widget build(BuildContext context) => Semantics(button: true, enabled: enabled,
      child: Container(height: 52, width: double.infinity,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
              color: enabled ? null : PbColors.faint,
              gradient: enabled ? LinearGradient(colors: [PbColors.ink, PbColors.ink, PbColors.ink]) : null),
          child: Material(color: Colors.transparent, borderRadius: BorderRadius.circular(12), clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: enabled ? onPressed : null,
                  child: Center(child: Text(label, style: avText(16, weight: FontWeight.w500, color: PbColors.white)))))));
}

class AvailabilityLayout extends StatelessWidget {
  final String title, desc;
  final Widget child;
  final bool enabled;
  final VoidCallback next;
  const AvailabilityLayout({super.key, required this.title, required this.desc, required this.child, this.enabled = true, required this.next});
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: PbColors.white,
      body: SafeArea(child: Column(children: [
        SizedBox(height: 56, child: Stack(alignment: Alignment.center, children: [
          Text('Powerbunk', style: avText(20, weight: FontWeight.w600)),
          Align(alignment: Alignment.centerLeft, child: IconButton(tooltip: 'Back', icon: Icon(Icons.arrow_back, color: avInk), onPressed: () { if (context.canPop()) context.pop(); })),
        ])),
        Divider(height: 1, color: avBorder),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Step 5 of 7', style: avText(12, color: avMuted)),
          const SizedBox(height: 7),
          ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: 5/7, minHeight: 5, backgroundColor: PbColors.line, color: avInk)),
          const SizedBox(height: 20), Text(title, style: avText(24, weight: FontWeight.w600).copyWith(height: 1.25)),
          const SizedBox(height: 6), Text(desc, style: avText(13, color: avMuted)),
          const SizedBox(height: 20), child,
        ]))),
        Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 16), child: AvailabilityAction(label: 'Continue', enabled: enabled, onPressed: next)),
      ])));
}
