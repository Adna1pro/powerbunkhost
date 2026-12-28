import 'tokens.dart';

/// Google Maps style for the current theme: Google's normal map in quiet
/// neutrals, so the pins are the only thing that stands out.
String get pbMapStyle => PbPalette.isDark ? _dark : _light;

const String _light = '''
[
  {"featureType": "landscape", "elementType": "geometry.fill", "stylers": [{"color": "#f4f3f1"}]},
  {"featureType": "landscape.man_made", "elementType": "geometry.fill", "stylers": [{"color": "#efedea"}]},
  {"featureType": "poi", "elementType": "geometry.fill", "stylers": [{"color": "#eeece8"}]},
  {"featureType": "poi", "elementType": "labels.icon", "stylers": [{"saturation": -70}, {"lightness": 25}]},
  {"featureType": "poi.park", "elementType": "geometry.fill", "stylers": [{"color": "#e6ede4"}]},
  {"featureType": "road", "elementType": "geometry.fill", "stylers": [{"color": "#ffffff"}]},
  {"featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#e9e6e1"}]},
  {"featureType": "road.highway", "elementType": "geometry.stroke", "stylers": [{"color": "#ddd8d1"}]},
  {"featureType": "water", "elementType": "geometry.fill", "stylers": [{"color": "#dbe8e5"}]},
  {"featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#5f7f77"}]}
]
''';

const String _dark = '''
[
  {"elementType": "geometry", "stylers": [{"color": "#0d0c0c"}]},
  {"elementType": "labels.icon", "stylers": [{"visibility": "off"}]},
  {"elementType": "labels.text.fill", "stylers": [{"color": "#8b837c"}]},
  {"elementType": "labels.text.stroke", "stylers": [{"color": "#0d0c0c"}]},
  {"featureType": "administrative", "elementType": "geometry", "stylers": [{"color": "#2f2b28"}]},
  {"featureType": "administrative.locality", "elementType": "labels.text.fill", "stylers": [{"color": "#b8b0a9"}]},
  {"featureType": "poi.park", "elementType": "geometry", "stylers": [{"color": "#131814"}]},
  {"featureType": "road", "elementType": "geometry.fill", "stylers": [{"color": "#211f1e"}]},
  {"featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#0d0c0c"}]},
  {"featureType": "road.highway", "elementType": "geometry", "stylers": [{"color": "#2d2a28"}]},
  {"featureType": "road.highway", "elementType": "labels.text.fill", "stylers": [{"color": "#a39b94"}]},
  {"featureType": "transit", "elementType": "geometry", "stylers": [{"color": "#1b1918"}]},
  {"featureType": "water", "elementType": "geometry", "stylers": [{"color": "#111b19"}]},
  {"featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#5d7d74"}]}
]
''';
