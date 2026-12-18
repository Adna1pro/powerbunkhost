import 'tokens.dart';

/// Google Maps style for dark mode (Google's own "Night" style, in greys to
/// match the app). Null = the normal light map.
String? get pbMapStyle => PbPalette.isDark ? _dark : null;

const String _dark = '''
[
  {"elementType": "geometry", "stylers": [{"color": "#1d1d1f"}]},
  {"elementType": "labels.icon", "stylers": [{"visibility": "off"}]},
  {"elementType": "labels.text.fill", "stylers": [{"color": "#8a8a8e"}]},
  {"elementType": "labels.text.stroke", "stylers": [{"color": "#1d1d1f"}]},
  {"featureType": "administrative", "elementType": "geometry", "stylers": [{"color": "#3a3a3c"}]},
  {"featureType": "administrative.locality", "elementType": "labels.text.fill", "stylers": [{"color": "#c7c7cc"}]},
  {"featureType": "poi", "elementType": "labels.text.fill", "stylers": [{"color": "#8a8a8e"}]},
  {"featureType": "poi.park", "elementType": "geometry", "stylers": [{"color": "#1f2a22"}]},
  {"featureType": "road", "elementType": "geometry.fill", "stylers": [{"color": "#2c2c2e"}]},
  {"featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#1d1d1f"}]},
  {"featureType": "road", "elementType": "labels.text.fill", "stylers": [{"color": "#9a9a9e"}]},
  {"featureType": "road.highway", "elementType": "geometry", "stylers": [{"color": "#3a3a3c"}]},
  {"featureType": "road.highway", "elementType": "labels.text.fill", "stylers": [{"color": "#d1d1d6"}]},
  {"featureType": "transit", "elementType": "geometry", "stylers": [{"color": "#2a2a2c"}]},
  {"featureType": "water", "elementType": "geometry", "stylers": [{"color": "#0e1626"}]},
  {"featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#4e5d73"}]}
]
''';
