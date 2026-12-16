import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Google Maps–style From / To box that replaces the search bar once a
/// place is chosen. Every field is tappable (to change it), "+" on the left
/// adds a stop (up to 3), ⇅ on the right swaps start and destination.
class TripPanel extends StatelessWidget {
  const TripPanel({
    super.key,
    required this.from,
    required this.to,
    required this.stops,
    required this.onBack,
    required this.onEditFrom,
    required this.onEditTo,
    required this.onEditStop,
    required this.onRemoveStop,
    required this.onSwap,
    this.onAddStop,
  });

  final String from;
  final String to;
  final List<String> stops;
  final VoidCallback onBack;
  final VoidCallback onEditFrom;
  final VoidCallback onEditTo;
  final ValueChanged<int> onEditStop;
  final ValueChanged<int> onRemoveStop;
  final VoidCallback onSwap;

  /// Null when 3 stops are already set.
  final VoidCallback? onAddStop;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2614101F),
            blurRadius: 20,
            offset: Offset(0, 8),
            spreadRadius: -4,
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left: back beside "From", "+" (add stop) between the fields.
            SizedBox(
              width: 44,
              child: Column(
                children: [
                  SizedBox(
                    height: 42,
                    child: Center(
                      child: _Round(
                        icon: LucideIcons.arrowLeft,
                        label: 'Back',
                        onTap: onBack,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: _Round(
                        icon: LucideIcons.plus,
                        label: 'Add stop',
                        onTap: onAddStop,
                        outlined: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Field(
                    marker: const _Dot(hollow: true),
                    text: from,
                    muted: from == 'Your location',
                    onTap: onEditFrom,
                  ),
                  for (int i = 0; i < stops.length; i++)
                    _Field(
                      marker: _Num(i + 1),
                      text: stops[i],
                      onTap: () => onEditStop(i),
                      onRemove: () => onRemoveStop(i),
                    ),
                  _Field(
                    marker: const Icon(
                      LucideIcons.mapPin,
                      size: 16,
                      color: PbColors.ink,
                    ),
                    text: to,
                    onTap: onEditTo,
                    last: true,
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 44,
              child: Center(
                child: _Round(
                  icon: LucideIcons.arrowUpDown,
                  label: 'Swap start and destination',
                  onTap: onSwap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.marker,
    required this.text,
    required this.onTap,
    this.onRemove,
    this.muted = false,
    this.last = false,
  });

  final Widget marker;
  final String text;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final bool muted;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 6),
      child: Semantics(
        button: true,
        label: 'Change $text',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 42,
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              color: PbColors.backdrop,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                SizedBox(width: 18, child: Center(child: marker)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: muted ? PbColors.muted : PbColors.ink,
                    ),
                  ),
                ),
                if (onRemove != null)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onRemove,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Icon(
                        LucideIcons.x,
                        size: 16,
                        color: PbColors.muted,
                      ),
                    ),
                  )
                else
                  const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round({
    required this.icon,
    required this.label,
    required this.onTap,
    this.outlined = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final bool off = onTap == null;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: outlined
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: off ? PbColors.line : PbColors.ink,
                    width: 1.5,
                  ),
                )
              : null,
          child: Icon(
            icon,
            size: outlined ? 16 : 20,
            color: off ? PbColors.line : PbColors.ink,
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({this.hollow = false});

  final bool hollow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: hollow ? PbColors.white : PbColors.ink,
        border: Border.all(color: PbColors.ink, width: 2.5),
      ),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num(this.n);

  final int n;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: PbColors.ink,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$n',
        style: const TextStyle(
          fontFamily: PbText.family,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: PbColors.white,
        ),
      ),
    );
  }
}
