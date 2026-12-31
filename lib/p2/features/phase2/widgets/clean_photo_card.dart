import 'dart:io';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_tap_card.dart';
import '../models/models.dart';
import 'step_layout.dart';

/// What to photograph, and three places for the photos.
class CleanPhotoCard extends StatelessWidget {
  static const maxPhotos = 3;
  final IconData icon;
  final String title, sub;
  final List<Photo> photos;
  final VoidCallback onAdd;
  final ValueChanged<int> onReplace, onRemove, onRetry;

  const CleanPhotoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    required this.photos,
    required this.onAdd,
    required this.onReplace,
    required this.onRemove,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => StepCard(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            PbIconTile(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PbText.input.copyWith(fontSize: 18)),
                  Text(sub, style: PbText.bodySmall),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (var i = 0; i < maxPhotos; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: i < photos.length
                      ? _Thumb(
                          photo: photos[i],
                          onReplace: () => onReplace(i),
                          onRemove: () => onRemove(i),
                          onRetry: () => onRetry(i),
                        )
                      : _AddSlot(title: title, onTap: onAdd),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

class _AddSlot extends StatelessWidget {
  const _AddSlot({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Add a photo, $title',
    excludeSemantics: true,
    onTap: onTap,
    child: PbPressable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: PbColors.backdrop,
          borderRadius: BorderRadius.circular(PbRadii.thumb),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.camera300, size: 24, color: PbColors.ink),
            const SizedBox(height: 4),
            Text('Add', style: PbText.chip.copyWith(fontSize: 14.5)),
          ],
        ),
      ),
    ),
  );
}

class _Thumb extends StatelessWidget {
  final Photo photo;
  final VoidCallback onReplace, onRemove, onRetry;
  const _Thumb({
    required this.photo,
    required this.onReplace,
    required this.onRemove,
    required this.onRetry,
  });

  // On top of a photo, so these stay the same in both themes.
  static const TextStyle _onPhoto = TextStyle(
    fontFamily: PbText.family,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );

  @override
  Widget build(BuildContext context) {
    final bool adding = photo.state == PhotoState.uploading;
    final bool failed = photo.state == PhotoState.failed;
    return ClipRRect(
      borderRadius: BorderRadius.circular(PbRadii.thumb),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: ResizeImage(
              photo.onWeb
                  ? NetworkImage(photo.path) as ImageProvider
                  : FileImage(File(photo.path)),
              width: 360,
            ),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => ColoredBox(
              color: PbColors.backdrop,
              child: Icon(LucideIcons.imageOff300, color: PbColors.muted),
            ),
          ),
          Semantics(
            button: !adding,
            label: adding
                ? 'Adding the photo'
                : failed
                ? "This photo didn't load. Try again"
                : 'Change this photo',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: adding ? null : (failed ? onRetry : onReplace),
              child: Container(
                color: adding || failed
                    ? Colors.black.withValues(alpha: 0.55)
                    : Colors.transparent,
                alignment: adding || failed
                    ? Alignment.center
                    : Alignment.bottomCenter,
                child: adding
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : failed
                    ? const Text('Try again', style: _onPhoto)
                    : Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        color: Colors.black.withValues(alpha: 0.5),
                        child: const Text(
                          'Change',
                          textAlign: TextAlign.center,
                          style: _onPhoto,
                        ),
                      ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Semantics(
              button: true,
              label: 'Remove this photo',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onRemove,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 5, 5, 12),
                  child: Container(
                    width: 27,
                    height: 27,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.x,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
