import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';

/// Endpoint managing published pose matches, WebP uploads, and the live
/// Community Gallery & Leaderboard.
class PoseMatchEndpoint extends Endpoint {
  static const _maxUserNameLength = 48;

  /// Issues a Serverpod upload description scoped to the signed-in user for a
  /// compressed WebP match photo (`matches/$userId/<uuid>.webp`).
  Future<UploadDescriptor> getMatchUploadDescription(Session session) async {
    final userId = _requireUserId(session);
    final objectName = const Uuid().v4();
    final path = 'matches/$userId/$objectName.webp';

    final description = await session.storage.createUploadDescription(
      storageId: 'public',
      path: path,
    );

    return UploadDescriptor(path: path, description: description);
  }

  /// Verifies a completed match photo upload and returns its public URL.
  Future<String> verifyMatchUpload(Session session, String path) async {
    final userId = _requireUserId(session);
    if (!path.startsWith('matches/$userId/')) {
      throw PoiseException(
        message: 'You do not have permission to verify this upload path.',
        code: 'unauthorized',
      );
    }

    final verified = await session.storage.verifyUpload(
      storageId: 'public',
      path: path,
    );
    if (!verified) {
      throw PoiseException(
        message: 'Match photo upload verification failed. Please try again.',
        code: 'upload_invalid',
      );
    }

    final url = await session.storage.publicDownloadUrl(
      storageId: 'public',
      path: path,
    );
    return url.toString();
  }

  /// Publishes a new [PoseMatch] entry to the community leaderboard.
  Future<PoseMatch> publishMatch(
    Session session, {
    int? templateId,
    required String userName,
    required String resultImageUrl,
    required double matchScore,
    required bool wasLevel,
    bool isReelSequence = false,
  }) async {
    final userId = _requireUserId(session);

    final cleanName = userName.trim();
    if (cleanName.isEmpty || cleanName.length > _maxUserNameLength) {
      throw PoiseException(
        message:
            'Display name must be between 1 and $_maxUserNameLength characters.',
        code: 'validation',
      );
    }

    if (!matchScore.isFinite || matchScore < 0 || matchScore > 100) {
      throw PoiseException(
        message: 'Match score must be between 0 and 100.',
        code: 'validation',
      );
    }

    final cleanUrl = resultImageUrl.trim();
    if (cleanUrl.isEmpty ||
        (!cleanUrl.startsWith('https://') && !cleanUrl.startsWith('http://'))) {
      throw PoiseException(
        message: 'A valid result photo URL is required.',
        code: 'validation',
      );
    }

    if (templateId != null) {
      final exists = await PoseTemplate.db.findById(session, templateId);
      if (exists == null) {
        throw PoiseException(
          message: 'Referenced pose template was not found.',
          code: 'not_found',
        );
      }
    }

    final match = PoseMatch(
      templateId: templateId,
      userName: cleanName,
      resultImageUrl: cleanUrl,
      matchScore: double.parse(matchScore.toStringAsFixed(1)),
      wasLevel: wasLevel,
      isReelSequence: isReelSequence,
      createdByUserId: userId,
    );

    return PoseMatch.db.insertRow(session, match);
  }

  /// Lists published pose matches for the Community Gallery & Leaderboard.
  ///
  /// [sortBy]: `'top'` (matchScore DESC, default) or `'recent'` (createdAt DESC).
  Future<List<PoseMatch>> listLeaderboard(
    Session session, {
    String sortBy = 'top',
    int? templateId,
    int limit = 50,
    int offset = 0,
  }) async {
    final safeLimit = limit.clamp(1, 100);
    final safeOffset = offset < 0 ? 0 : offset;
    final sortRecent = sortBy.trim().toLowerCase() == 'recent';

    return PoseMatch.db.find(
      session,
      where: (m) => templateId != null
          ? m.templateId.equals(templateId)
          : Constant.bool(true),
      orderBy: (m) => sortRecent ? m.createdAt.desc() : m.matchScore.desc(),
      limit: safeLimit,
      offset: safeOffset,
    );
  }

  /// Deletes a published match belonging to the currently signed-in user.
  Future<bool> deleteMatch(Session session, int id) async {
    final userId = _requireUserId(session);
    final existing = await PoseMatch.db.findById(session, id);
    if (existing == null) return false;

    if (existing.createdByUserId != userId) {
      throw PoiseException(
        message: 'You can only delete your own published matches.',
        code: 'unauthorized',
      );
    }

    await PoseMatch.db.deleteRow(session, existing);
    return true;
  }

  String _requireUserId(Session session) {
    final auth = session.authenticated;
    if (auth == null) {
      throw PoiseException(
        message: 'Please sign in to publish or manage your matches.',
        code: 'unauthorized',
      );
    }
    return auth.userIdentifier;
  }
}
