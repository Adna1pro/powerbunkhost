import 'tokens.dart';

/// Google Maps style for the current theme: Google's normal map with mint
/// water in light mode, a warm brown night map in dark mode.
String get pbMapStyle => PbPalette.isDark ? _dark : _light;

const String _light = '''
[
  {"featureType": "landscape.man_made", "elementType": "geometry.fill", "stylers": [{"color": "#e3e7ea"}]},
  {"featureType": "poi.park", "elementType": "geometry.fill", "stylers": [{"color": "#cfe6d3"}]},
  {"featureType": "water", "elementType": "geometry.fill", "stylers": [{"color": "#a2d2c2"}]},
  {"featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#2f5d50"}]}
]
''';

const String _dark = '''
[
  {"elementType": "geometry", "stylers": [{"color": "#1f1813"}]},
  {"elementType": "labels.icon", "stylers": [{"visibility": "off"}]},
  {"elementType": "labels.text.fill", "stylers": [{"color": "#a09387"}]},
  {"elementType": "labels.text.stroke", "stylers": [{"color": "#1f1813"}]},
  {"featureType": "administrative", "elementType": "geometry", "stylers": [{"color": "#4a3b2e"}]},
  {"featureType": "administrative.locality", "elementType": "labels.text.fill", "stylers": [{"color": "#d6cbc0"}]},
  {"featureType": "poi", "elementType": "labels.text.fill", "stylers": [{"color": "#a09387"}]},
  {"featureType": "poi.park", "elementType": "geometry", "stylers": [{"color": "#1f2a22"}]},
  {"featureType": "road", "elementType": "geometry.fill", "stylers": [{"color": "#352a21"}]},
  {"featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#1f1813"}]},
  {"featureType": "road", "elementType": "labels.text.fill", "stylers": [{"color": "#a89b8f"}]},
  {"featureType": "road.highway", "elementType": "geometry", "stylers": [{"color": "#4a3b2e"}]},
  {"featureType": "road.highway", "elementType": "labels.text.fill", "stylers": [{"color": "#ddd3c9"}]},
  {"featureType": "transit", "elementType": "geometry", "stylers": [{"color": "#2d241c"}]},
  {"featureType": "water", "elementType": "geometry", "stylers": [{"color": "#17332c"}]},
  {"featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#7fae9f"}]}
]
''';
