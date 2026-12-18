import 'dart:io';

import 'package:flutter/material.dart';

class ShopPhotoPreview extends StatelessWidget {
  const ShopPhotoPreview({super.key, required this.path, this.size = 64});
  final String path;
  final double size;

  Widget _unavailable(BuildContext context, Object error, StackTrace? stack) =>
      const Center(
        child: Icon(
          Icons.broken_image_outlined,
          semanticLabel: 'Photo unavailable',
        ),
      );

  void _open(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const SizedBox(width: 18),
                const Expanded(
                  child: Text(
                    'Shop front',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'Close photo',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Flexible(
              child: InteractiveViewer(
                maxScale: 5,
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  cacheWidth: 1600,
                  errorBuilder: _unavailable,
                  semanticLabel: 'Shop front',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'View shop-front photo',
    child: GestureDetector(
      onTap: () => _open(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
          excludeFromSemantics: true,
          errorBuilder: _unavailable,
        ),
      ),
    ),
  );
}
