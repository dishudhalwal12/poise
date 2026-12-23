import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poise_client/poise_client.dart';

import '../core/utils/image_compress_service.dart';
import 'captured_shot_provider.dart';
import 'client_provider.dart';

/// Active sort mode for the Community Gallery & Leaderboard (`'top'` or `'recent'`).
final leaderboardSortProvider =
    NotifierProvider<LeaderboardSortNotifier, String>(
      LeaderboardSortNotifier.new,
    );

class LeaderboardSortNotifier extends Notifier<String> {
  @override
  String build() => 'top';

  void setSort(String sortBy) {
    state = sortBy;
  }
}

/// Fetches and mutates published [PoseMatch] records via Serverpod.
final leaderboardProvider =
    AsyncNotifierProvider<LeaderboardNotifier, List<PoseMatch>>(
      LeaderboardNotifier.new,
    );

class LeaderboardNotifier extends AsyncNotifier<List<PoseMatch>> {
  @override
  Future<List<PoseMatch>> build() async {
    final sortBy = ref.watch(leaderboardSortProvider);
    final client = ref.read(serverpodClientProvider);
    return client.poseMatch.listLeaderboard(
      sortBy: sortBy,
      templateId: null,
      limit: 50,
      offset: 0,
    );
  }

  /// Refreshes the leaderboard from Serverpod.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final sortBy = ref.read(leaderboardSortProvider);
      final client = ref.read(serverpodClientProvider);
      return client.poseMatch.listLeaderboard(
        sortBy: sortBy,
        templateId: null,
        limit: 50,
        offset: 0,
      );
    });
  }

  /// Compresses [shot] to WebP, uploads it to Serverpod storage, and saves a
  /// new [PoseMatch] row.
  Future<PoseMatch> publishShot({
    required CapturedPoseShot shot,
    required String userName,
    bool isReelSequence = false,
  }) async {
    final client = ref.read(serverpodClientProvider);

    final compressedBytes = await ImageCompressService.compressToWebp(
      shot.bytes,
      quality: 75,
      maxWidth: 1080,
    );

    final descriptor = await client.poseMatch.getMatchUploadDescription();
    final uploader = FileUploader(descriptor.description);
    final uploaded = await uploader.uploadByteData(
      ByteData.sublistView(compressedBytes),
    );
    if (!uploaded) {
      throw Exception('Match photo upload did not complete.');
    }

    final publicUrl = await client.poseMatch.verifyMatchUpload(descriptor.path);

    final saved = await client.poseMatch.publishMatch(
      templateId: shot.templateId,
      userName: userName,
      resultImageUrl: publicUrl,
      matchScore: shot.matchScore,
      wasLevel: shot.wasLevel,
      isReelSequence: isReelSequence,
    );

    ref.invalidateSelf();
    await future;
    return saved;
  }

  /// Deletes a user-owned published match and refreshes the leaderboard.
  Future<void> deleteMatch(int id) async {
    final client = ref.read(serverpodClientProvider);
    await client.poseMatch.deleteMatch(id);
    ref.invalidateSelf();
    await future;
  }
}
