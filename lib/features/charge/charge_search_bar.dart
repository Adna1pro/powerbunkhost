import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_widgets.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/widgets/pb_badged.dart';
import 'package:powerbunkhost/widgets/pb_logo_mark.dart';

/// The floating search bar: logo, text field, mic (or clear), bell, profile.
/// It only draws things. All the logic stays in the Charge tab.
class ChargeSearchBar extends StatelessWidget {
  const ChargeSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.data,
    required this.listening,
    required this.onChanged,
    this.onSubmitted,
    required this.onVoice,
    required this.onClear,
    required this.onLogoTap,
    required this.onBell,
    required this.onProfile,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final HomeData data;
  final bool listening;
  final ValueChanged<String> onChanged;

  /// Enter on the keyboard.
  final ValueChanged<String>? onSubmitted;
  final VoidCallback onVoice;
  final VoidCallback onClear;

  /// Tapping the logo. Today: About sheet. Later: Support screen.
  final VoidCallback onLogoTap;
  final VoidCallback onBell;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    // One slot: mic (also while listening) when the box is empty, else clear.
    final bool showMic = listening || controller.text.isEmpty;
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2614101F),
            blurRadius: 20,
            offset: Offset(0, 8),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Row(
        children: [
          PbLogoMark(size: 40, onTap: onLogoTap),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              cursorColor: PbColors.blue,
              style: const TextStyle(
                fontFamily: PbText.family,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: PbColors.indigo,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: listening
                    ? 'Listening…'
                    : 'Search chargers or places',
                hintMaxLines: 1,
                hintStyle: const TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: PbColors.muted,
                ),
              ),
            ),
          ),
          if (showMic)
            ChargeBarButton(
              icon: LucideIcons.mic,
              label: listening ? 'Stop voice search' : 'Voice search',
              filled: listening,
              onTap: onVoice,
            )
          else
            ChargeBarButton(
              icon: LucideIcons.x,
              label: 'Clear search',
              onTap: onClear,
            ),
          // The bell shows only when there is something to read; an empty
          // bell is clutter on a driver's map.
          if (data.bellLabel != null) ...[
            const SizedBox(width: 2),
            PbBadged(
              label: data.bellLabel,
              child: ChargeBarButton(
                icon: LucideIcons.bell,
                label: 'Notifications',
                onTap: onBell,
              ),
            ),
          ],
          const SizedBox(width: 4),
          PbBadged(
            label: data.profileIncomplete ? '!' : null,
            child: ChargeProfileButton(onTap: onProfile),
          ),
        ],
      ),
    );
  }
}
