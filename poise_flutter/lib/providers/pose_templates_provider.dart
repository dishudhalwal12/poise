import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poise_client/poise_client.dart';

import '../core/constants/pose_constants.dart';
import 'client_provider.dart';

/// Currently selected category filter in the community pose feed.
final selectedCategoryProvider =
    NotifierProvider<SelectedCategoryNotifier, String>(
      SelectedCategoryNotifier.new,
    );

class SelectedCategoryNotifier extends Notifier<String> {
  @override
  String build() => 'All';

  void select(String category) {
    state = category;
  }
}

/// Fetches and mutates community [PoseTemplate] records via Serverpod.
final poseTemplatesProvider =
    AsyncNotifierProvider<PoseTemplatesNotifier, List<PoseTemplate>>(
      PoseTemplatesNotifier.new,
    );

class PoseTemplatesNotifier extends AsyncNotifier<List<PoseTemplate>> {
  @override
  Future<List<PoseTemplate>> build() async {
    final category = ref.watch(selectedCategoryProvider);
    final client = ref.read(serverpodClientProvider);
    return client.poseTemplate.listTemplates(
      category: category == 'All' ? null : category,
      limit: 50,
      offset: 0,
    );
  }

  /// Refreshes the active pose feed from the server.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final category = ref.read(selectedCategoryProvider);
      final client = ref.read(serverpodClientProvider);
      return client.poseTemplate.listTemplates(
        category: category == 'All' ? null : category,
        limit: 50,
        offset: 0,
      );
    });
  }

  /// Uploads an image to Serverpod storage and saves a new [PoseTemplate].
  ///
  /// Uses the server-issued upload description flow:
  /// `getUploadDescription` -> `FileUploader.upload` -> `verifyUpload` -> `createTemplate`.
  Future<PoseTemplate> uploadAndCreate({
    required String title,
    required String category,
    required Uint8List imageBytes,
    required String fileExtension,
    String? anglesJson,
  }) async {
    final client = ref.read(serverpodClientProvider);

    final descriptor = await client.poseTemplate.getUploadDescription(
      fileExtension,
    );

    final uploader = FileUploader(descriptor.description);
    final byteData = ByteData.sublistView(imageBytes);
    final uploaded = await uploader.uploadByteData(byteData);
    if (!uploaded) {
      throw Exception('Image upload to storage did not complete.');
    }

    final publicUrl = await client.poseTemplate.verifyUpload(descriptor.path);

    final created = await client.poseTemplate.createTemplate(
      title: title,
      category: category,
      imageUrl: publicUrl,
      anglesJson: anglesJson ?? PoseConstants.defaultStandingAnglesJson(),
    );

    ref.invalidateSelf();
    await future;
    return created;
  }

  /// Deletes a user-owned template by [id] and refreshes the list.
  Future<void> deleteTemplate(int id) async {
    final client = ref.read(serverpodClientProvider);
    await client.poseTemplate.deleteTemplate(id);
    ref.invalidateSelf();
    await future;
  }
}
