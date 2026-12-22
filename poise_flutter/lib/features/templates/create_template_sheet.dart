import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:poise_client/poise_client.dart';

import '../../core/constants/pose_constants.dart';
import '../../core/theme/poise_theme.dart';
import '../../core/utils/pose_ml_service.dart';
import '../../providers/pose_templates_provider.dart';

/// Modal bottom sheet allowing a signed-in user to pick a reference pose photo
/// from their gallery, name it, upload it to Serverpod storage, and publish it
/// to the community pose feed.
class CreateTemplateSheet extends ConsumerStatefulWidget {
  const CreateTemplateSheet({super.key});

  @override
  ConsumerState<CreateTemplateSheet> createState() =>
      _CreateTemplateSheetState();
}

class _CreateTemplateSheetState extends ConsumerState<CreateTemplateSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _picker = ImagePicker();

  String _selectedCategory = PoseConstants.uploadCategories.first;
  Uint8List? _imageBytes;
  String? _pickedFilePath;
  String _fileExtension = 'jpg';
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _errorMessage = null);
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final nameParts = picked.name.split('.');
      final rawExt = nameParts.length > 1
          ? nameParts.last.toLowerCase()
          : 'jpg';
      final ext = switch (rawExt) {
        'png' || 'jpg' || 'jpeg' || 'webp' => rawExt,
        _ => 'jpg',
      };

      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _pickedFilePath = picked.path;
        _fileExtension = ext;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not read selected image: $e');
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_imageBytes == null) {
      setState(() => _errorMessage = 'Please pick a reference pose photo.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      String? anglesJson;
      if (!kIsWeb && PoseMlService.isSupported && _pickedFilePath != null) {
        anglesJson = await PoseMlService.extractAnglesOrNullFromFile(
          _pickedFilePath!,
        );
        if (anglesJson == null) {
          if (!mounted) return;
          setState(() {
            _errorMessage =
                'No person detected in this photo. Please choose a clear pose photo.';
            _isSubmitting = false;
          });
          return;
        }
      }

      await ref
          .read(poseTemplatesProvider.notifier)
          .uploadAndCreate(
            title: _titleController.text.trim(),
            category: _selectedCategory,
            imageBytes: _imageBytes!,
            fileExtension: _fileExtension,
            anglesJson: anglesJson,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on PoiseException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Upload failed: $e';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PoiseColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Upload Pose Template',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Share a reference pose to the Poise community library.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: PoiseColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: _isSubmitting ? null : _pickImage,
                child: Container(
                  height: 190,
                  decoration: BoxDecoration(
                    color: PoiseColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _imageBytes != null
                          ? PoiseColors.accent
                          : PoiseColors.border,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _imageBytes != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(_imageBytes!, fit: BoxFit.cover),
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.swap_horiz,
                                      size: 14,
                                      color: PoiseColors.inkPrimary,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Change',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 36,
                              color: PoiseColors.accent,
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Pick reference photo from gallery',
                              style: TextStyle(
                                color: PoiseColors.inkPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'PNG, JPG, or WebP',
                              style: TextStyle(
                                color: PoiseColors.inkMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                enabled: !_isSubmitting,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Pose title',
                  hintText: 'e.g. Golden Hour Profile',
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return 'Enter a title for this pose.';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Text(
                'Category',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: PoiseColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PoseConstants.uploadCategories.map((category) {
                  final isSelected = category == _selectedCategory;
                  return ChoiceChip(
                    label: Text(category),
                    selected: isSelected,
                    selectedColor: PoiseColors.accent,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? PoiseColors.accentInk
                          : PoiseColors.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    backgroundColor: PoiseColors.surfaceElevated,
                    side: BorderSide(
                      color: isSelected
                          ? PoiseColors.accent
                          : PoiseColors.border,
                    ),
                    onSelected: _isSubmitting
                        ? null
                        : (_) => setState(() => _selectedCategory = category),
                  );
                }).toList(),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: PoiseColors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: PoiseColors.error.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: PoiseColors.error,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: PoiseColors.accent,
                  foregroundColor: PoiseColors.accentInk,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: PoiseColors.accentInk,
                        ),
                      )
                    : const Icon(Icons.cloud_upload_outlined),
                label: Text(
                  _isSubmitting ? 'Uploading...' : 'Publish to Library',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
