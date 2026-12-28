import 'package:powerbunkhost/models/charger.dart';

/// The first half of a charger's answers: what it is and where it is.
class ChargerBasics {
  const ChargerBasics({
    required this.kind,
    required this.property,
    required this.lat,
    required this.lng,
    required this.addressTitle,
    required this.addressSubtitle,
    required this.locality,
  });

  final ChargerKind kind;
  final String property; // "individual" | "commercial"
  final double lat;
  final double lng;
  final String addressTitle;
  final String addressSubtitle;
  final String locality;

  Map<String, dynamic> toMap() => {
    'kind': kind.name,
    'property': property,
    'lat': lat,
    'lng': lng,
    'addressTitle': addressTitle,
    'addressSubtitle': addressSubtitle,
    'locality': locality,
  };

  /// Null when [raw] is not a complete set of basics.
  static ChargerBasics? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final Object? lat = raw['lat'];
    final Object? lng = raw['lng'];
    final ChargerKind? kind = ChargerKind.values
        .where((k) => k.name == raw['kind'])
        .firstOrNull;
    if (kind == null || lat is! num || lng is! num) return null;
    return ChargerBasics(
      kind: kind,
      property: (raw['property'] as String?) ?? 'individual',
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      addressTitle: (raw['addressTitle'] as String?) ?? '',
      addressSubtitle: (raw['addressSubtitle'] as String?) ?? '',
      locality: (raw['locality'] as String?) ?? '',
    );
  }
}

/// The Phase 2 answers a change starts with. Null = start empty.
///
/// Home or business, or the type of charger, decides the price range, the
/// plugs, the photos and the hours. When one of those changed, nothing old
/// can be trusted and every question is asked again. Otherwise the host
/// sees the old answers and only confirms them.
///
/// [draft] is an unfinished change (its basics plus "details"); it wins
/// over [details], the answers drivers see now, when it still fits.
Map<String, dynamic>? detailsForChange({
  required ChargerBasics next,
  required ChargerKind currentKind,
  required String currentProperty,
  Object? details,
  Object? draft,
}) {
  final ChargerBasics? before = ChargerBasics.fromMap(draft);
  if (before != null &&
      before.kind == next.kind &&
      before.property == next.property) {
    return _fitting((draft as Map)['details'], next.kind);
  }
  if (currentKind == next.kind && currentProperty == next.property) {
    return _fitting(details, next.kind);
  }
  return null;
}

/// Answers given for another type of charger are dropped: older versions of
/// the app kept them when the type was changed.
Map<String, dynamic>? _fitting(Object? details, ChargerKind kind) {
  if (details is! Map || details.isEmpty) return null;
  final Object? list = details['chargers'];
  final Object? first = list is List && list.isNotEmpty ? list.first : null;
  final Object? type = first is Map ? first['p1'] : null;
  final List<String> fits = switch (kind) {
    ChargerKind.homeSocket => const ['socket'],
    ChargerKind.acCharger => const ['wallbox', 'acfast'],
    ChargerKind.portable => const ['portable'],
    ChargerKind.dcFast => const ['dc'],
    ChargerKind.evCharger => const ['unknown'],
  };
  return fits.contains(type) ? Map<String, dynamic>.from(details) : null;
}
