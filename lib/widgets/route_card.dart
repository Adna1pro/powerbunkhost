import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// One charging stop on the route, with the drive time to reach it.
class RouteStopLine {
  const RouteStopLine(this.name, this.arriveIn);

  final String name;

  /// e.g. "in 18 min"; null while the route is loading.
  final String? arriveIn;
}

/// Card shown while a route is on the map: where to, how long, the
/// charging stops (up to 3) and "Start", which opens Google Maps.
class RouteCard extends StatelessWidget {
  const RouteCard({
    super.key,
    required this.title,
    required this.summary,
    required this.loading,
    required this.onStart,
    required this.onClose,
    this.stops = const [],
    this.onRemoveStop,
    this.alongCount = 0,
  });

  final String title;

  /// e.g. "12 min · 5.4 km" (null while loading).
  final String? summary;
  final bool loading;
  final VoidCallback onStart;
  final VoidCallback onClose;
  final List<RouteStopLine> stops;
  final ValueChanged<int>? onRemoveStop;

  /// Chargers within 2 km of the route (listed in the sheet below).
  final int alongCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x3314101F),
            blurRadius: 20,
            offset: Offset(0, 8),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PbText.bodySmall,
                      ),
                      const SizedBox(height: 2),
                      if (loading && summary == null)
                        Row(
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: PbColors.ink,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text('Finding the best route…', style: PbText.body),
                          ],
                        )
                      else
                        Text(
                          summary ?? '',
                          style: TextStyle(
                            fontFamily: PbText.family,
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.5,
                            color: PbColors.indigo,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Close route',
                child: PbPressable(
                  onTap: onClose,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      LucideIcons.x300,
                      size: 18,
                      color: PbColors.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
          for (int i = 0; i < stops.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 8),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: PbColors.brand,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: PbColors.onBrand,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      stops[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PbText.input.copyWith(fontSize: 14.5),
                    ),
                  ),
                  if (stops[i].arriveIn != null)
                    Text(
                      stops[i].arriveIn!,
                      style: PbText.bodySmall.copyWith(fontSize: 13),
                    ),
                  PbPressable(
                    onTap: () => onRemoveStop?.call(i),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
                      child: Icon(
                        LucideIcons.x300,
                        size: 16,
                        color: PbColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (!loading || summary != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Material(
                color: PbColors.brand,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: onStart,
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.navigation300,
                          size: 18,
                          color: PbColors.onBrand,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Start in Google Maps',
                          style: TextStyle(
                            fontFamily: PbText.family,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: PbColors.onBrand,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 8, 0),
              child: Text(
                stops.length >= 3
                    ? 'Up to 3 stops. Times without live traffic.'
                    : alongCount > 0
                    ? '$alongCount chargers along the way: add a stop '
                          'from the list below.'
                    : 'Times without live traffic.',
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: PbColors.muted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
