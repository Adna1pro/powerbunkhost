import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/routes_service.dart';
import 'package:powerbunkhost/widgets/pb_tap_card.dart';

/// The routes to choose from, side by side: travel time, road, and how many
/// chargers are on the way.
class RouteCards extends StatelessWidget {
  const RouteCards({
    super.key,
    required this.routes,
    required this.chargers,
    required this.picked,
    required this.onPick,
  });

  final List<RouteResult> routes;

  /// Chargers on the way, one number per route.
  final List<int> chargers;
  final int picked;
  final ValueChanged<int> onPick;

  static const double _gap = 14;

  /// The room the cards take in the closed drawer. It grows with the
  /// phone's text size.
  static double height(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(78).clamp(78.0, 120.0) + _gap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height(context),
    child: Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < routes.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _card(i)),
          ],
        ],
      ),
    ),
  );

  Widget _card(int i) {
    final RouteResult r = routes[i];
    final int n = chargers[i];
    final String road = r.road.isEmpty ? r.distanceLabel : r.road;
    final String count = switch (n) {
      0 => 'No chargers',
      1 => '1 charger',
      _ => '$n chargers',
    };
    return Semantics(
      button: true,
      selected: i == picked,
      label: '${r.durationLabel}, $road, $count on the way',
      excludeSemantics: true,
      onTap: () => onPick(i),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: i == picked
              ? Border.all(color: PbColors.freeDot, width: 1.5)
              : null,
        ),
        child: PbTapCard(
          onTap: () => onPick(i),
          selected: i == picked,
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          builder: (context, lit, pressed) => Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _line(
                r.durationLabel,
                PbText.cardTitle.copyWith(fontSize: 15.5, height: 1.25),
              ),
              Flexible(
                child: Text(
                  road,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PbText.bodySmall.copyWith(fontSize: 12.5, height: 1.3),
                ),
              ),
              _line(
                count,
                PbText.bodySmall.copyWith(
                  fontSize: 12.5,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                  color: n > 0 ? PbColors.mintInk : PbColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shrinks a little on a narrow phone instead of being cut.
  static Widget _line(String text, TextStyle style) => Flexible(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(text, maxLines: 1, style: style),
    ),
  );
}
