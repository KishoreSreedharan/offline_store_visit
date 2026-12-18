import 'dart:io';

import 'package:image_picker/image_picker.dart';

class ShopPhoto {
  ShopPhoto({ImagePicker? picker}) : _picker = picker ?? ImagePicker();
  final ImagePicker _picker;

  Future<File?> pick(ImageSource source) async {
    final image = await _picker.pickImage(
      source: source,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 88,
      requestFullMetadata: false,
    );
    return _file(image);
  }

  // Android can recreate the app while the camera or picker is in front.
  Future<File?> recover() async {
    final response = await _picker.retrieveLostData();
    if (response.exception case final error?) throw error;
    return _file(response.files?.firstOrNull);
  }

  Future<File?> _file(XFile? image) async {
    if (image == null) return null;
    final file = File(image.path);
    if (await file.length() == 0) {
      throw const FileSystemException('Empty photo');
    }
    return file;
  }

  static Future<void> discard(File? temp) async {
    if (temp == null ||
        !temp.path.startsWith('${Directory.systemTemp.path}/')) {
      return;
    }
    try {
      await temp.delete();
    } on FileSystemException {
      // Android may already have cleared the cache.
    }
  }
}
