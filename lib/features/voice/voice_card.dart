import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/voice/voice_command.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_sheet.dart';
import 'package:powerbunkhost/widgets/pb_sheet_handle.dart';

/// Under the search bar while the mic is on: what we heard so far, and a few
/// things to say. Tapping one runs it.
class VoiceCard extends StatelessWidget {
  const VoiceCard({
    super.key,
    required this.heard,
    required this.examples,
    required this.onExample,
    required this.onStop,
  });

  final String heard;
  final List<String> examples;
  final ValueChanged<String> onExample;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: PbColors.floatShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const _MicDot(),
              const SizedBox(width: 14),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    heard.isEmpty ? 'Listening…' : heard,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PbText.cardTitle.copyWith(fontSize: 17),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Stop listening',
                onPressed: onStop,
                icon: Icon(LucideIcons.x300, size: 18, color: PbColors.muted),
              ),
            ],
          ),
          if (heard.isEmpty) ...[
            const SizedBox(height: 10),
            Text('Try saying', style: PbText.bodySmall.copyWith(fontSize: 13)),
            const SizedBox(height: 2),
            for (final String e in examples)
              _Example(text: e, onTap: () => onExample(e)),
          ] else
            const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Everything voice can do. Gives back the example that was tapped.
Future<String?> showVoiceHelp(BuildContext context) => showPbSheet<String>(
  context,
  builder: (context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.82,
    child: ColoredBox(
      color: PbColors.sheet,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          24,
          14,
          24,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const PbSheetHandle(),
          const SizedBox(height: 18),
          Text(
            'What you can say',
            style: PbText.h1.copyWith(fontSize: 24, letterSpacing: -0.6),
          ),
          const SizedBox(height: 4),
          Text('Tap the mic, then speak. Or tap one.', style: PbText.bodySmall),
          for (final (String title, List<String> all) in kVoiceExamples) ...[
            const SizedBox(height: 20),
            Text(title, style: PbText.cardTitle.copyWith(fontSize: 16)),
            const SizedBox(height: 4),
            for (final String e in all)
              _Example(text: e, onTap: () => Navigator.of(context).pop(e)),
          ],
        ],
      ),
    ),
  ),
);

class _Example extends StatelessWidget {
  const _Example({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: PbPressable(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: 44,
          minWidth: double.infinity,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '“$text”',
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: PbColors.ink,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The mic in a black circle, with a ring that breathes while we listen.
class _MicDot extends StatefulWidget {
  const _MicDot();

  @override
  State<_MicDot> createState() => _MicDotState();
}

class _MicDotState extends State<_MicDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 40,
    height: 40,
    child: Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Transform.scale(
            scale: 1 + 0.45 * Curves.easeOut.transform(_c.value),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PbColors.brand.withValues(alpha: 0.22 * (1 - _c.value)),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: PbColors.brand,
            shape: BoxShape.circle,
          ),
          child: SizedBox.expand(
            child: Icon(LucideIcons.mic300, size: 19, color: PbColors.onBrand),
          ),
        ),
      ],
    ),
  );
}
