import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Opens a modal sheet with the same look as showPbBottomSheet:
/// cream background, rounded top, ink barrier, same open animation.
/// The [builder] gets the content; it can be any widget (forms, pickers).
Future<T?> showPbSheet<T>(
    BuildContext context, {
      required WidgetBuilder builder,
    }) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    barrierColor: const Color(0x8C14101F),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(PbRadii.sheetTop),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: const AnimationStyle(
      duration: PbMotion.sheet,
      reverseDuration: Duration(milliseconds: 300),
      curve: PbMotion.curve,
      reverseCurve: Curves.easeIn,
    ),
    builder: builder,
  );
}