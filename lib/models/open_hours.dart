/// A host's opening hours (Phase 2 "Availability"): which days, and either
/// all day or from–to (minutes after midnight). Mode "flex" = on request.
class OpenHours {
  const OpenHours({
    required this.mode,
    required this.days,
    required this.allDay,
    required this.from,
    required this.to,
  });

  final String mode; // 'set', 'flex' or 'none'
  final Set<int> days; // 0 = Monday … 6 = Sunday
  final bool allDay;
  final int from; // minutes after midnight
  final int to;

  static OpenHours? fromMap(Object? v) {
    if (v is! Map) return null;
    final String mode = (v['mode'] as String?) ?? 'none';
    if (mode == 'none') return null;
    int mins(Object? x, int fb) => x is num ? x.toInt() : fb;
    return OpenHours(
      mode: mode,
      days: {
        for (final Object? d in (v['days'] as List?) ?? const [])
          if (d is num) d.toInt(),
      },
      allDay: v['allDay'] != false,
      from: mins(v['from'], 6 * 60),
      to: mins(v['to'], 22 * 60),
    );
  }

  Map<String, Object> toMap() => {
        'mode': mode,
        'days': days.toList()..sort(),
        'allDay': allDay,
        'from': from,
        'to': to,
      };

  /// true / false, or null when the host takes requests any time (flex).
  bool? isOpenAt(DateTime t) {
    if (mode != 'set') return null;
    final int day = t.weekday - 1;
    if (days.isNotEmpty && !days.contains(day)) return false;
    if (allDay) return true;
    final int m = t.hour * 60 + t.minute;
    return to > from ? (m >= from && m < to) : (m >= from || m < to);
  }

  static String clock(int minutes) {
    final int h = minutes ~/ 60, m = minutes % 60;
    final String ap = h < 12 ? 'AM' : 'PM';
    final int h12 = h % 12 == 0 ? 12 : h % 12;
    return m == 0 ? '$h12 $ap' : '$h12:${m.toString().padLeft(2, '0')} $ap';
  }

  /// "Open until 9 PM", "Closed · opens 9 AM", "Open 24 hours", or null.
  String? label(DateTime t) {
    final bool? open = isOpenAt(t);
    if (open == null) return null;
    if (open) return allDay ? 'Open 24 hours' : 'Open until ${clock(to)}';
    return allDay ? 'Closed today' : 'Closed · opens ${clock(from)}';
  }
}
