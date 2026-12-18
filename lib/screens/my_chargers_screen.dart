// lib/screens/my_chargers_screen.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/widgets/charger_card.dart';

/// Full list of the host's chargers. Each action closes this screen first,
/// so the Host tab shows fresh data when you come back.
class MyChargersScreen extends StatelessWidget {
  const MyChargersScreen({
    super.key,
    required this.chargers,
    required this.firstName,
    required this.onEdit,
    required this.onShowOnMap,
    required this.onDetails,
  });

  final List<Charger> chargers;
  final String firstName;
  final void Function(Charger) onEdit;
  final void Function(Charger) onShowOnMap;
  final void Function(Charger) onDetails;

  @override
  Widget build(BuildContext context) {
    void closeThen(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    return Scaffold(
      backgroundColor: PbColors.white,
      appBar: AppBar(
        backgroundColor: PbColors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: PbColors.ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        children: [
          Text('My chargers', style: PbText.h1),
          const SizedBox(height: 6),
          Text(
            chargers.length == 1
                ? '1 charging space listed'
                : '${chargers.length} charging spaces listed',
            style: PbText.body,
          ),
          const SizedBox(height: 20),
          for (final Charger c in chargers) ...[
            ChargerCard(
              charger: c,
              name: c.displayName(firstName),
              address:
                  c.addressTitle.isNotEmpty ? c.addressTitle : c.addressSubtitle,
              onTap: () => closeThen(() => onEdit(c)),
              onMap: () => closeThen(() => onShowOnMap(c)),
              onDetails: () => closeThen(() => onDetails(c)),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
