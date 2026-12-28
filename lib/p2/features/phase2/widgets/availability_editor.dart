// lib/features/phase2/widgets/availability_editor.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/p2/core/theme/tokens.dart';
import 'package:powerbunkhost/widgets/pb_slide_tabs.dart';
import 'package:powerbunkhost/widgets/pb_tip.dart';
import '../models/models.dart';

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "6 AM", "9:30 PM".
String fmtTime(TimeOfDay t) {
  final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  final m = t.minute == 0 ? '' : ':${t.minute.toString().padLeft(2, '0')}';
  return '$h$m ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
}

/// "Every day, 6 AM to 10 PM".
String availSummary(Availability a) {
  if (a.days.isEmpty) return 'No days picked yet';
  final String days = switch (a.days.length) {
    7 => 'Every day',
    5 when !a.days.contains(5) && !a.days.contains(6) => 'Weekdays',
    2 when a.days.contains(5) && a.days.contains(6) => 'Weekends',
    _ => (a.days.toList()..sort()).map((i) => _dayNames[i]).join(', '),
  };
  if (a.allDay) return '$days, all day';
  final over = a.to.hour * 60 + a.to.minute < a.from.hour * 60 + a.from.minute;
  return '$days, ${fmtTime(a.from)} to ${fmtTime(a.to)}'
      '${over ? ' the next day' : ''}';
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

  void _setDays(Set<int> t) => onChanged(
    value.copyWith(
      days: allowedDays == null ? t : t.intersection(allowedDays!),
    ),
  );

  void _toggle(int i) {
    final s = Set<int>.of(value.days);
    s.contains(i) ? s.remove(i) : s.add(i);
    onChanged(value.copyWith(days: s));
  }

  Future<void> _pick(BuildContext c, bool from) async {
    final t = await showTimePicker(
      context: c,
      initialTime: from ? value.from : value.to,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: avPurple),
        ),
        child: child!,
      ),
    );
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
    bool same(Set<int> a, Set<int> b) =>
        a.length == b.length && a.containsAll(b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Days', style: avText(18, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == 6 ? 0 : 6),
                  child: _DayPill(
                    label: _dayNames[i],
                    selected: value.days.contains(i),
                    enabled: _allowed(i),
                    onTap: () => _toggle(i),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in quick.entries)
              GestureDetector(
                onTap: () => _setDays(e.value),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color:
                        same(
                              value.days,
                              e.value.intersection(allowedDays ?? e.value),
                            ) &&
                            value.days.isNotEmpty
                        ? PbColors.mintTint
                        : PbColors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: PbColors.cardShadow,
                  ),
                  child: Text(
                    e.key,
                    style: avText(15, weight: FontWeight.w600),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Hours', style: avText(18, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        PbSlideTabs(
          tabs: const [PbSlideTab('All day'), PbSlideTab('Pick hours')],
          index: value.allDay ? 0 : 1,
          onChanged: (i) => onChanged(value.copyWith(allDay: i == 0)),
        ),
        if (!value.allDay) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _TimeField(
                  'From',
                  fmtTime(value.from),
                  () => _pick(context, true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TimeField(
                  'To',
                  fmtTime(value.to),
                  () => _pick(context, false),
                ),
              ),
            ],
          ),
          if (value.from == value.to)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Start and end time can’t be the same.',
                style: PbText.message,
              ),
            ),
        ],
        const SizedBox(height: 18),
        PbTip(availSummary(value), icon: LucideIcons.calendar300),
      ],
    );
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
    child: Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? avPurple : PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.thumb),
            boxShadow: PbColors.cardShadow,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: avText(
                14.5,
                weight: FontWeight.w600,
                color: selected ? PbColors.onBrand : avInk,
              ),
            ),
          ),
        ),
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.field),
        boxShadow: PbColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PbText.bodySmall),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(value, style: avText(17, weight: FontWeight.w600)),
              ),
              Icon(LucideIcons.clock300, size: 19, color: avMuted),
            ],
          ),
        ],
      ),
    ),
  );
}

Color get avInk => Tk.text;
Color get avMuted => Tk.text2;
Color get avPurple => Tk.primary;
Color get avBorder => Tk.border;
Color get avTint => Tk.surface2;
TextStyle avText(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
}) => TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: size,
  fontWeight: weight,
  color: color ?? avInk,
);
