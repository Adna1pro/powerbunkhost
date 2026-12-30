import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:image_picker/image_picker.dart';

Future<String?> pickCleanPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: PbColors.sheet,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add a photo',
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: PbColors.ink,
              ),
            ),
            const SizedBox(height: 12),
            for (final item in [ImageSource.camera, ImageSource.gallery])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: PbColors.backdrop,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    item == ImageSource.camera
                        ? Icons.photo_camera_outlined
                        : Icons.photo_library_outlined,
                    color: PbColors.ink,
                  ),
                ),
                title: Text(
                  item == ImageSource.camera
                      ? 'Take a photo'
                      : 'Choose from your photos',
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                onTap: () => Navigator.pop(sheetContext, item),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.close),
              title: const Text(
                'Cancel',
                style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 17),
              ),
              onTap: () => Navigator.pop(sheetContext),
            ),
          ],
        ),
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  try {
    final file = await ImagePicker().pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    return file?.path;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'Couldn’t open your photos. Please try again.',
            style: TextStyle(fontFamily: 'PlusJakartaSans'),
          ),
        ),
      );
    }
    return null;
  }
}
