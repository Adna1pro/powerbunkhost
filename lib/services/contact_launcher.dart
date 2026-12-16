import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:powerbunkhost/core/brand.dart';

Future<bool> _open(Uri u) async {
  try {
    return await launchUrl(u, mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('Could not open $u: $e');
    return false;
  }
}

Future<bool> openLink(String url) => _open(Uri.parse(url));

Future<bool> callSupport() => _open(Uri.parse('tel:${kSupportPhone.replaceAll(' ', '')}'));

Future<bool> emailSupport({String subject = 'Powerbunk support', String body = ''}) =>
    _open(Uri(scheme: 'mailto', path: kSupportEmail, query: _q({'subject': subject, 'body': body})));

/// Opens WhatsApp with [text] typed in. The host taps Send themselves.
Future<bool> openWhatsApp(String text) async {
  final String t = Uri.encodeComponent(text);
  if (await _open(Uri.parse('whatsapp://send?phone=$kSupportWaNumber&text=$t'))) {
    return true;
  }
  return _open(Uri.parse('https://wa.me/$kSupportWaNumber?text=$t'));
}

String _q(Map<String, String> m) =>
    m.entries.map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}').join('&');
