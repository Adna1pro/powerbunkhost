import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/station_photo_service.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_wordmark.dart';
import 'package:url_launcher/url_launcher.dart';

/// Photos of a station at the top of its details: swipe through them, with
/// the credit Google asks for. Without a photo that surely shows this
/// station, a small Powerbunk panel says so.
class StationPhotos extends StatefulWidget {
  const StationPhotos({
    super.key,
    required this.station,
    required this.service,
  });

  final Station station;
  final StationPhotoService service;

  static const double _panelHeight = 116;

  static double _photoHeight(double width) =>
      (width * 9 / 16).clamp(140.0, 260.0);

  @override
  State<StationPhotos> createState() => _StationPhotosState();
}

/// The empty space for the photos, before they are asked for.
class StationPhotosWaiting extends StatelessWidget {
  const StationPhotosWaiting({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Container(
      height: StationPhotos._photoHeight(box.maxWidth),
      decoration: BoxDecoration(
        color: PbColors.backdrop,
        borderRadius: BorderRadius.circular(PbRadii.field),
      ),
    ),
  );
}

class _StationPhotosState extends State<StationPhotos> {
  /// Null while loading.
  List<StationPhoto>? _photos;
  bool _failed = false;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final List<StationPhoto> p = await widget.service.photosOf(
        widget.station,
      );
      if (mounted) setState(() => _photos = p);
    } catch (e) {
      debugPrint('[station-photos] $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    _load();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final List<StationPhoto>? photos = _photos;
      final bool panel = _failed || (photos != null && photos.isEmpty);
      final double height = panel
          ? StationPhotos._panelHeight
          : StationPhotos._photoHeight(box.maxWidth);
      return AnimatedContainer(
        duration: pbReduceMotion(context) ? Duration.zero : PbMotion.card,
        curve: PbMotion.curve,
        // Grows with large text, so the message is never cut.
        height: panel
            ? MediaQuery.textScalerOf(context).scale(height)
            : height,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: PbColors.backdrop,
          borderRadius: BorderRadius.circular(PbRadii.field),
        ),
        child: panel
            ? _Panel(
                text: _failed
                    ? "Couldn't load photos"
                    : (widget.station.isPowerbunk
                          ? 'No photo from the host yet'
                          : 'No photo of this station yet'),
                onRetry: _failed ? _retry : null,
              )
            : (photos == null
                  ? const _Loading()
                  : _carousel(photos)),
      );
    },
  );

  Widget _carousel(List<StationPhoto> photos) => Stack(
    children: [
      PageView.builder(
        // Pages are built when they come into view, so a photo nobody
        // swipes to is never paid for.
        itemCount: photos.length,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (context, i) => _Photo(
          key: ValueKey(photos[i].name),
          photo: photos[i],
          service: widget.service,
          label: photos.length > 1
              ? 'Photo ${i + 1} of ${photos.length}, ${widget.station.name}'
              : 'Photo of ${widget.station.name}',
        ),
      ),
      if (photos.length > 1)
        Positioned(
          top: 10,
          right: 10,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: PbColors.scrim.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(PbRadii.chip),
                ),
                child: Text(
                  '${_page + 1}/${photos.length}',
                  style: _onPhoto,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// White in both themes: it sits on a dark shade over the photo.
const TextStyle _onPhoto = TextStyle(
  fontFamily: PbText.family,
  fontSize: 12,
  fontWeight: FontWeight.w600,
  color: PbColors.ring,
);

class _Photo extends StatefulWidget {
  const _Photo({
    super.key,
    required this.photo,
    required this.service,
    required this.label,
  });

  final StationPhoto photo;
  final StationPhotoService service;
  final String label;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  late Future<String> _url = widget.service.imageUrl(widget.photo);

  void _retry() {
    widget.service.forget(widget.photo);
    setState(() => _url = widget.service.imageUrl(widget.photo));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _url,
    builder: (context, snap) {
      final Widget failed = _Panel(
        text: "Couldn't load this photo",
        onRetry: _retry,
      );
      if (snap.connectionState != ConnectionState.done) {
        return const _Loading();
      }
      if (snap.hasError) return failed;
      return Image.network(
        snap.data!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: widget.label,
        errorBuilder: (_, _, _) => failed,
        frameBuilder: (context, child, frame, sync) => frame == null && !sync
            ? const _Loading()
            : Stack(
                fit: StackFit.expand,
                children: [
                  child,
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: _Credit(widget.photo),
                  ),
                ],
              ),
      );
    },
  );
}

/// "Google Maps" and who took the photo, which Google requires on it.
class _Credit extends StatelessWidget {
  const _Credit(this.photo);

  final StationPhoto photo;

  @override
  Widget build(BuildContext context) {
    final String? author = photo.author;
    final Uri? link = Uri.tryParse(photo.authorUrl ?? '');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 26, 14, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            PbColors.scrim.withValues(alpha: 0),
            PbColors.scrim.withValues(alpha: 0.72),
          ],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: author == null
                ? const SizedBox.shrink()
                : Semantics(
                    link: link != null && link.hasScheme,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: link == null || !link.hasScheme
                          ? null
                          : () => launchUrl(
                              link,
                              mode: LaunchMode.externalApplication,
                            ),
                      child: Text(
                        'Photo: $author',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _onPhoto,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          // Google's rule: exactly these words, regular weight, one line.
          Text(
            'Google Maps',
            maxLines: 1,
            style: _onPhoto.copyWith(fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }
}

/// The Powerbunk panel shown in place of a photo.
class _Panel extends StatelessWidget {
  const _Panel({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: PbColors.backdrop,
    child: Center(
      // The panel is shorter than this while it shrinks from photo size.
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: PbWordmark(height: 30, color: PbColors.faint),
            ),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: PbText.bodySmall.copyWith(fontSize: 13),
            ),
            if (onRetry != null)
              Semantics(
                button: true,
                child: PbPressable(
                  onTap: onRetry,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.refreshCw300,
                          size: 14,
                          color: PbColors.ink,
                        ),
                        const SizedBox(width: 6),
                        Text('Try again', style: PbText.chip),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A soft band of light passing over the photo's place while it loads.
class _Loading extends StatefulWidget {
  const _Loading();

  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (pbReduceMotion(context)) {
      _c.stop();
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
  Widget build(BuildContext context) => Semantics(
    label: 'Loading photo',
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(-3 + 4 * _c.value, 0),
            end: Alignment(-1 + 4 * _c.value, 0),
            colors: [PbColors.backdrop, PbColors.mintTint, PbColors.backdrop],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}
