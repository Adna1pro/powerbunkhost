import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/brand.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/services/contact_launcher.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';

/// Support tab: WhatsApp help (prefilled with host details), call, email,
/// FAQs, profile shortcut and the website-style footer.
class SupportTab extends StatelessWidget {
  const SupportTab({super.key, required this.onProfile, required this.data});

  final VoidCallback onProfile;
  final HomeData data;

  static const List<(String, bool)> _topics = [
    ('My listing is under review', true),
    ('Edit or delete a charger', true),
    ('Pricing question', true),
    ('Location or map problem', true),
    ('Finding or reaching a charger', false),
    ('Login or account', false),
    ('Something else', false),
  ];

  // Driver questions first, then host ones. (A2)
  static const List<(String, String)> _faqs = [
    ('How do I find a charger that fits my car?',
        'Add your car under Profile › My vehicles and pick it from the vehicle chip above the map. The map then shows only chargers with a plug that fits. Use Filters for fast chargers, free-now ports or a network.'),
    ('How do I plan a trip with charging stops?',
        'Search for a place and tap it, or long-press the map. Open "On the way" to see chargers along the route, add up to 3 as stops, then tap Start to open Google Maps.'),
    ('What is a charging request?',
        'Powerbunk chargers belong to hosts. Tap Request on one to ask the host if you can charge. You see their answer under Profile › Charging requests.'),
    ('How do I pay?',
        'Paying inside the app is coming soon. For now, pay the charger\'s operator or host the way they ask.'),
    ('What does "In review" mean?',
        'Powerbunk checks the details of every new charger. While that happens it shows as In review. Once it is checked, it goes Live and drivers can see it.'),
    ('How do I rename a charger?',
        'Open the Host tab and tap the charger. Type a new name and it saves by itself. Leave it empty to go back to the automatic name.'),
    ('How do I change a charger\'s type or location?',
        'Tap the charger, then tap Change next to Charger details. You will go through the same steps as when you listed it, already filled in.'),
    ('How do I delete a charger?',
        'Tap the charger and choose Delete charger at the bottom of the sheet.'),
    ('How do I log out or delete my account?',
        'Open your profile from the button below. Log out and Delete account are at the bottom of that page.'),
  ];

  String _chargerLine(Charger c) =>
      '${c.displayName(data.firstName)}${c.locality.isEmpty ? '' : ' (${c.locality})'} - ${c.statusLabel} - ref ${c.id.substring(0, c.id.length < 6 ? c.id.length : 6)}';

  String _message(String topic, Charger? only) {
    final User? u = FirebaseAuth.instance.currentUser;
    final String uid = u?.uid ?? '';
    final List<Charger> list = only != null ? [only] : data.chargers.take(5).toList();
    final StringBuffer b = StringBuffer()
      ..writeln('Hi Powerbunk Support, I need help with: $topic.')
      ..writeln()
      ..writeln('Host: ${u?.displayName ?? data.firstName}')
      ..writeln('Email: ${u?.email ?? 'not added'}')
      ..writeln('Host ID: ${uid.isEmpty ? 'n/a' : uid.substring(0, uid.length < 6 ? uid.length : 6)}');
    if (list.isNotEmpty) {
      b.writeln(only != null ? 'Charger:' : 'Chargers (${data.chargers.length}):');
      for (int i = 0; i < list.length; i++) {
        b.writeln('${i + 1}. ${_chargerLine(list[i])}');
      }
    } else {
      b.writeln('Chargers: none listed yet');
    }
    return b.toString().trim();
  }

  Future<void> _send(BuildContext context, String topic, Charger? only) async {
    final bool ok = await openWhatsApp(_message(topic, only));
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not open WhatsApp. Try Call or Email instead.')));
    }
  }

  void _help(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PbColors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(PbRadii.sheetTop))),
      builder: (sheet) => _HelpSheet(
        topics: _topics,
        chargers: data.chargers,
        firstName: data.firstName,
        onSend: (t, c) {
          Navigator.pop(sheet);
          _send(context, t, c);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Support', style: PbText.h1),
              const SizedBox(height: 6),
              const Text('We are here to help with your chargers.', style: PbText.body),
              const SizedBox(height: 20),
              PbButton(
                label: 'Chat on WhatsApp',
                icon: LucideIcons.messageCircle,
                gradient: true,
                onPressed: () => _help(context),
              ),
              const SizedBox(height: 6),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text('Pick a topic. We add your host details to the message for you.',
                    style: PbText.bodySmall),
              ),
              const SizedBox(height: 16),
              const _Tap(LucideIcons.phone, 'Call us', kSupportPhone, callSupport),
              const SizedBox(height: 12),
              _Tap(LucideIcons.mail, 'Email', kSupportEmail, () => emailSupport()),
              const SizedBox(height: 24),
              const Text('Common questions',
                  style: TextStyle(fontFamily: PbText.family, fontSize: 18,
                      fontWeight: FontWeight.w800, color: PbColors.indigo)),
              const SizedBox(height: 12),
              for (final f in _faqs) ...[
                _Faq(question: f.$1, answer: f.$2),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onProfile,
                child: const _Card(
                  child: Row(children: [
                    _IconTile(LucideIcons.user),
                    SizedBox(width: 14),
                    Expanded(child: Text('Profile and account', style: PbText.cardTitle)),
                    Icon(LucideIcons.chevronRight, size: 20, color: PbColors.muted),
                  ]),
                ),
              ),
              const SizedBox(height: 28),
            ]),
          ),
        ),
        const _Footer(),
      ],
    );
  }
}

class _HelpSheet extends StatefulWidget {
  const _HelpSheet({required this.topics, required this.chargers, required this.firstName, required this.onSend});
  final List<(String, bool)> topics;
  final List<Charger> chargers;
  final String firstName;
  final void Function(String topic, Charger? only) onSend;
  @override
  State<_HelpSheet> createState() => _HelpSheetState();
}

class _HelpSheetState extends State<_HelpSheet> {
  String? _topic;

  @override
  Widget build(BuildContext context) {
    final bool pickCharger = _topic != null;
    final List<Widget> rows = [];
    if (!pickCharger) {
      for (final t in widget.topics) {
        rows.add(_Row(t.$1, () {
          if (t.$2 && widget.chargers.length > 1) {
            setState(() => _topic = t.$1);
          } else {
            widget.onSend(t.$1, t.$2 && widget.chargers.length == 1 ? widget.chargers.first : null);
          }
        }));
      }
    } else {
      rows.add(_Row('All my chargers', () => widget.onSend(_topic!, null)));
      for (final c in widget.chargers) {
        rows.add(_Row(c.displayName(widget.firstName), () => widget.onSend(_topic!, c)));
      }
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(pickCharger ? 'Which charger?' : 'What do you need help with?', style: PbText.h1),
          const SizedBox(height: 12),
          Flexible(child: ListView(shrinkWrap: true, children: rows)),
        ]),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.t, this.onTap);
  final String t;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: PbColors.line))),
          child: Row(children: [
            Expanded(child: Text(t, style: PbText.cardTitle)),
            const Icon(LucideIcons.chevronRight, size: 18, color: PbColors.muted),
          ]),
        ),
      );
}

class _Footer extends StatelessWidget {
  const _Footer();
  @override
  Widget build(BuildContext context) {
    const TextStyle link = TextStyle(fontFamily: PbText.family, fontSize: 13.5,
        fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF));
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      decoration: const BoxDecoration(
        color: PbColors.indigo,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Image.asset(kLogoWordWhite, height: 52),
        const SizedBox(height: 14),
        const Text(kAppTagline, style: TextStyle(fontFamily: PbText.family, fontSize: 14.5,
            height: 1.4, color: Color(0xCCFFFFFF))),
        const SizedBox(height: 12),
        const Row(children: [
          Icon(LucideIcons.mapPin, size: 16, color: PbColors.yellow),
          SizedBox(width: 8),
          Text(kFocusArea, style: TextStyle(fontFamily: PbText.family, fontSize: 13.5,
              fontWeight: FontWeight.w700, color: PbColors.yellow)),
        ]),
        const SizedBox(height: 18),
        GestureDetector(onTap: () => openLink(kWebsite), child: const Text('Visit our website', style: link)),
        const SizedBox(height: 10),
        GestureDetector(onTap: () => emailSupport(), child: const Text(kSupportEmail, style: link)),
        const SizedBox(height: 18),
        const Divider(color: Color(0x33FFFFFF)),
        const SizedBox(height: 8),
        const Text('© 2026 Powerbunk. All rights reserved.', style: link),
        const SizedBox(height: 10),
        Row(children: [
          GestureDetector(onTap: () => openLink(kPrivacyUrl), child: const Text('Privacy Policy', style: link)),
          const SizedBox(width: 20),
          GestureDetector(onTap: () => openLink(kTermsUrl), child: const Text('Terms of Service', style: link)),
        ]),
      ]),
    );
  }
}

class _Tap extends StatelessWidget {
  const _Tap(this.icon, this.title, this.sub, this.onTap);
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _Card(
          child: Row(children: [
            _IconTile(icon),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: PbText.cardTitle),
              Text(sub, style: PbText.bodySmall),
            ])),
            const Icon(LucideIcons.chevronRight, size: 20, color: PbColors.muted),
          ]),
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: PbColors.white,
          borderRadius: BorderRadius.circular(PbRadii.card),
          border: Border.all(color: PbColors.line),
        ),
        child: child,
      );
}

class _IconTile extends StatelessWidget {
  const _IconTile(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: PbColors.yellow, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, size: 22, color: Colors.white),
      );
}

class _Faq extends StatelessWidget {
  const _Faq({required this.question, required this.answer});
  final String question, answer;
  @override
  Widget build(BuildContext context) => Material(
    color: PbColors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(PbRadii.row),
      side: const BorderSide(color: PbColors.line),
    ),
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        iconColor: PbColors.blue,
        collapsedIconColor: PbColors.muted,
        title: Text(question,
            style: const TextStyle(
                fontFamily: PbText.family,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: PbColors.indigo)),
        children: [Text(answer, style: PbText.body)],
      ),
    ),
  );
}
