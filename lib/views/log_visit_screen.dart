import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../controllers/visit_controller.dart';
import '../services/shop_photo.dart';
import '../utils/validators.dart';
import 'widgets/shop_photo_preview.dart';

class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({super.key, required this.photos, this.initialPhoto});
  final ShopPhoto photos;
  final File? initialPhoto;

  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  final _form = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _outcome = TextEditingController();
  final _note = TextEditingController();
  bool _failed = false;
  bool _picking = false;
  late File? _photo = widget.initialPhoto;

  Future<void> _choosePhoto() async {
    if (_picking) return;
    FocusScope.of(context).unfocus();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _picking = true);
    try {
      final picked = await widget.photos.pick(source);
      if (picked == null) return;
      if (!mounted) {
        await ShopPhoto.discard(picked);
        return;
      }
      _replacePhoto(picked);
    } catch (error) {
      if (mounted) {
        final message = switch (error) {
          PlatformException(
            code: 'camera_access_denied' || 'photo_access_denied',
          ) =>
            'Photo access was denied. Check app permissions in Android settings.',
          PlatformException(code: 'no_available_camera') =>
            'No camera available. Choose a photo from the gallery.',
          _ => 'Could not add this photo. Try the camera or another image.',
        };
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _replacePhoto(File? next) {
    unawaited(ShopPhoto.discard(_photo));
    setState(() => _photo = next);
  }

  @override
  void dispose() {
    unawaited(ShopPhoto.discard(_photo));
    _shop.dispose();
    _outcome.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = context.read<VisitController>();
    if (controller.saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final saved = await controller.save(
      _shop.text,
      _outcome.text,
      _note.text,
      photoPath: _photo?.path,
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, true);
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saving = context.select<VisitController, bool>((c) => c.saving);
    final theme = Theme.of(context);
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Log Visit')),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    TextFormField(
                      controller: _shop,
                      enabled: !saving,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Shop name *',
                        hintText: 'e.g. Corner Store',
                        prefixIcon: Icon(Icons.storefront_outlined),
                      ),
                      validator: (value) => requiredText(value, 'shop name'),
                    ),
                    const SizedBox(height: 22),
                    TextFormField(
                      controller: _outcome,
                      enabled: !saving,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Outcome *',
                        hintText: 'e.g. Order confirmed',
                        prefixIcon: Icon(Icons.fact_check_outlined),
                      ),
                      validator: (value) =>
                          requiredText(value, 'visit outcome'),
                    ),
                    const SizedBox(height: 22),
                    TextFormField(
                      controller: _note,
                      enabled: !saving,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 4,
                      maxLines: 8,
                      decoration: const InputDecoration(
                        labelText: 'Note (optional)',
                        hintText: 'Add additional information',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          if (_photo != null)
                            ShopPhotoPreview(path: _photo!.path)
                          else
                            Icon(
                              Icons.add_a_photo_outlined,
                              color: theme.colorScheme.primary,
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Shop front',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  _photo == null
                                      ? 'Optional photo'
                                      : 'Tap to view',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (_picking)
                            const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else ...[
                            TextButton(
                              onPressed: saving ? null : _choosePhoto,
                              child: Text(
                                _photo == null ? 'Add photo' : 'Replace',
                              ),
                            ),
                            if (_photo != null)
                              IconButton(
                                tooltip: 'Remove photo',
                                icon: const Icon(Icons.close),
                                onPressed: saving
                                    ? null
                                    : () => _replacePhoto(null),
                              ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_failed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Could not save on this phone. Please try again.',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    FilledButton.icon(
                      onPressed: saving || _picking ? null : _save,
                      icon: saving
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: const Text('Save Visit'),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.phone_android_rounded,
                          size: 16,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Saved on this phone, even offline.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
