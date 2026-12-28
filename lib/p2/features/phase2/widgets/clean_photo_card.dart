// lib/features/phase2/widgets/photo_card.dart  (REPLACES module 1 version)
import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/tokens.dart';
import '../models/models.dart';

Color get _accent => Tk.primary;
TextStyle _font(double size, {Color color = const Color(0xFF0A0A0A), FontWeight weight = FontWeight.w400}) => TextStyle(fontFamily: 'PlusJakartaSans', fontSize: size, color: color, fontWeight: weight);


class DashedBox extends StatelessWidget {
  final double? height;
  final double radius;
  final VoidCallback? onTap;
  final Widget child;
  const DashedBox({super.key, this.height, required this.radius, this.onTap, required this.child});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: CustomPaint(
      foregroundPainter: _DashPainter(_accent.withValues(alpha: 0.35), radius),
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      ),
    ),
  );
}

class _DashPainter extends CustomPainter {
  final Color color;
  final double radius;
  _DashPainter(this.color, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter o) => o.color != color || o.radius != radius;
}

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
  Widget build(BuildContext context) {
    final has = photos.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Tk.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Tk.border, width: 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: _font(14, weight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(sub, style: _font(11, color: const Color(0xFF666666))),
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F4F4),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              has ? '${photos.length}/$maxPhotos' : 'Required',
              style: _font(10, color: const Color(0xFF666666), weight: FontWeight.w500),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (!has)
          DashedBox(
            height: 108,
            radius: 10,
            onTap: onAdd,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 36, height: 36, decoration: const BoxDecoration(color: Color(0xFFEBEBEB), shape: BoxShape.circle), child: Icon(Icons.photo_camera_outlined, size: 21, color: _accent)),
              const SizedBox(height: 8),
              Text('Add Photo',
                  style: _font(13, color: _accent, weight: FontWeight.w500)),
            ]),
          )
        else
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < photos.length; i++)
                _Thumb(
                  photo: photos[i],
                  onReplace: () => onReplace(i),
                  onRemove: () => onRemove(i),
                  onRetry: () => onRetry(i),
                ),
              if (photos.length < maxPhotos)
                DashedBox(
                  radius: 14,
                  onTap: onAdd,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.add_a_photo_outlined, size: 20, color: _accent),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text('Add another photo',
                          textAlign: TextAlign.center,
                          style: _font(11, color: _accent)),
                    ),
                  ]),
                ),
            ],
          ),
      ]),
    );
  }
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

  @override
  Widget build(BuildContext context) {
    final p = photo;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(fit: StackFit.expand, children: [
        Image.file(
          File(p.path),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: Tk.surface2,
            child: Icon(Icons.broken_image_outlined, color: Tk.inactive),
          ),
        ),
        if (p.state == PhotoState.uploading)
          Container(
            color: Colors.white.withValues(alpha: 0.75),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: _accent),
              ),
              const SizedBox(height: 6),
              Text('Uploading…', style: _font(11)),
            ]),
          ),
        if (p.state == PhotoState.failed)
          GestureDetector(
            onTap: onRetry,
            child: Container(
              color: Colors.black.withValues(alpha: 0.6),
              alignment: Alignment.center,
              child: const Text('Failed · Retry',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
            ),
          ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(Icons.close, size: 14, color: Tk.text),
            ),
          ),
        ),
        if (p.state == PhotoState.ok)
          Positioned(
            bottom: 4,
            left: 4,
            child: GestureDetector(
              onTap: onReplace,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text('Replace',
                    style: _font(10, weight: FontWeight.w600)),
              ),
            ),
          ),
      ]),
    );
  }
}