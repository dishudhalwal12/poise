import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';

/// Endpoint managing reference pose templates and secure image uploads.
class PoseTemplateEndpoint extends Endpoint {
  static const _allowedExtensions = {'png', 'jpg', 'jpeg', 'webp'};
  static const _maxTitleLength = 80;
  static const _maxCategoryLength = 32;

  /// Lists community pose templates, optionally filtered by [category].
  ///
  /// Publicly readable so users can browse reference poses before signing in.
  /// Seeds 6 curated starter templates automatically if the table is empty.
  Future<List<PoseTemplate>> listTemplates(
    Session session, {
    String? category,
    int limit = 30,
    int offset = 0,
  }) async {
    await _ensureSeedTemplates(session);

    final safeLimit = limit.clamp(1, 100);
    final safeOffset = offset < 0 ? 0 : offset;
    final trimmedCategory = category?.trim();

    return PoseTemplate.db.find(
      session,
      where: (t) {
        if (trimmedCategory != null &&
            trimmedCategory.isNotEmpty &&
            trimmedCategory.toLowerCase() != 'all') {
          return t.category.ilike(trimmedCategory);
        }
        return Constant.bool(true);
      },
      orderBy: (t) => t.createdAt.desc(),
      limit: safeLimit,
      offset: safeOffset,
    );
  }

  /// Fetches a single pose template by its database [id].
  Future<PoseTemplate?> getTemplate(Session session, int id) async {
    return PoseTemplate.db.findById(session, id);
  }

  /// Issues a Serverpod upload description for a new reference pose image.
  ///
  /// Requires authentication. The storage path is generated server-side and
  /// scoped to the caller's user ID to prevent arbitrary path writes.
  Future<UploadDescriptor> getUploadDescription(
    Session session,
    String fileExtension,
  ) async {
    final userId = _requireUserId(session);
    final normalizedExt = fileExtension.trim().toLowerCase().replaceAll(
      '.',
      '',
    );
    if (!_allowedExtensions.contains(normalizedExt)) {
      throw PoiseException(
        message: 'Unsupported image format. Use PNG, JPG, JPEG, or WebP.',
        code: 'validation',
      );
    }

    final objectName = const Uuid().v4();
    final path = 'templates/$userId/$objectName.$normalizedExt';
    final description = await session.storage.createUploadDescription(
      storageId: 'public',
      path: path,
    );

    return UploadDescriptor(path: path, description: description);
  }

  /// Verifies a completed upload and returns its public download URL.
  ///
  /// Requires authentication and verifies the [path] belongs to the caller.
  Future<String> verifyUpload(Session session, String path) async {
    final userId = _requireUserId(session);
    if (!path.startsWith('templates/$userId/')) {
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
        message: 'Upload verification failed. Please try uploading again.',
        code: 'upload_invalid',
      );
    }

    final url = await session.storage.publicDownloadUrl(
      storageId: 'public',
      path: path,
    );
    return url.toString();
  }

  /// Creates and persists a new [PoseTemplate] for the signed-in user.
  Future<PoseTemplate> createTemplate(
    Session session, {
    required String title,
    required String category,
    required String imageUrl,
    required String anglesJson,
  }) async {
    final userId = _requireUserId(session);

    final cleanTitle = title.trim();
    final cleanCategory = category.trim();
    final cleanImageUrl = imageUrl.trim();

    if (cleanTitle.isEmpty || cleanTitle.length > _maxTitleLength) {
      throw PoiseException(
        message: 'Title must be between 1 and $_maxTitleLength characters.',
        code: 'validation',
      );
    }
    if (cleanCategory.isEmpty || cleanCategory.length > _maxCategoryLength) {
      throw PoiseException(
        message:
            'Category must be between 1 and $_maxCategoryLength characters.',
        code: 'validation',
      );
    }
    if (cleanImageUrl.isEmpty ||
        (!cleanImageUrl.startsWith('https://') &&
            !cleanImageUrl.startsWith('http://') &&
            !cleanImageUrl.startsWith('builtin://'))) {
      throw PoiseException(
        message: 'A valid reference pose image URL is required.',
        code: 'validation',
      );
    }

    try {
      final decoded = jsonDecode(anglesJson);
      if (decoded is! Map<String, dynamic> || decoded.isEmpty) {
        throw const FormatException(
          'anglesJson must be a non-empty JSON object.',
        );
      }
      var validJointCount = 0;
      for (final entry in decoded.entries) {
        final raw = entry.value;
        if (raw is! num || !raw.isFinite || raw < 0 || raw > 180) {
          throw const FormatException('Invalid joint angle value.');
        }
        validJointCount++;
      }
      if (validJointCount == 0) {
        throw const FormatException('No valid joint angles provided.');
      }
    } catch (_) {
      throw PoiseException(
        message: 'Invalid pose angles payload.',
        code: 'validation',
      );
    }

    final template = PoseTemplate(
      title: cleanTitle,
      category: cleanCategory,
      imageUrl: cleanImageUrl,
      anglesJson: anglesJson,
      createdByUserId: userId,
    );
    return PoseTemplate.db.insertRow(session, template);
  }

  /// Deletes a template if it belongs to the currently authenticated user.
  Future<bool> deleteTemplate(Session session, int id) async {
    final userId = _requireUserId(session);
    final existing = await PoseTemplate.db.findById(session, id);
    if (existing == null) {
      return false;
    }
    if (existing.createdByUserId != userId) {
      throw PoiseException(
        message: 'You can only delete pose templates you created.',
        code: 'unauthorized',
      );
    }
    await PoseTemplate.db.deleteRow(session, existing);
    return true;
  }

  String _requireUserId(Session session) {
    final auth = session.authenticated;
    if (auth == null) {
      throw PoiseException(
        message: 'Please sign in to upload or manage pose templates.',
        code: 'unauthorized',
      );
    }
    return auth.userIdentifier;
  }

  Future<void> _ensureSeedTemplates(Session session) async {
    final existingCount = await PoseTemplate.db.count(session);
    if (existingCount > 0) return;

    final now = DateTime.now().toUtc();
    final seeds = <PoseTemplate>[
      PoseTemplate(
        title: 'Power Stance',
        category: 'Editorial',
        imageUrl: 'builtin://power_stance',
        anglesJson: jsonEncode({
          'leftShoulder': 35.0,
          'rightShoulder': 35.0,
          'leftElbow': 115.0,
          'rightElbow': 115.0,
          'leftHip': 170.0,
          'rightHip': 170.0,
          'leftKnee': 175.0,
          'rightKnee': 175.0,
        }),
        createdAt: now.subtract(const Duration(minutes: 6)),
      ),
      PoseTemplate(
        title: 'Over-the-Shoulder',
        category: 'Portrait',
        imageUrl: 'builtin://over_shoulder',
        anglesJson: jsonEncode({
          'leftShoulder': 22.0,
          'rightShoulder': 48.0,
          'leftElbow': 155.0,
          'rightElbow': 125.0,
          'leftHip': 168.0,
          'rightHip': 162.0,
          'leftKnee': 172.0,
          'rightKnee': 165.0,
        }),
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
      PoseTemplate(
        title: 'Street Stride',
        category: 'Street',
        imageUrl: 'builtin://street_stride',
        anglesJson: jsonEncode({
          'leftShoulder': 28.0,
          'rightShoulder': 42.0,
          'leftElbow': 150.0,
          'rightElbow': 135.0,
          'leftHip': 152.0,
          'rightHip': 168.0,
          'leftKnee': 160.0,
          'rightKnee': 172.0,
        }),
        createdAt: now.subtract(const Duration(minutes: 4)),
      ),
      PoseTemplate(
        title: 'Victory Reach',
        category: 'Fitness',
        imageUrl: 'builtin://victory_reach',
        anglesJson: jsonEncode({
          'leftShoulder': 148.0,
          'rightShoulder': 148.0,
          'leftElbow': 165.0,
          'rightElbow': 165.0,
          'leftHip': 174.0,
          'rightHip': 174.0,
          'leftKnee': 176.0,
          'rightKnee': 176.0,
        }),
        createdAt: now.subtract(const Duration(minutes: 3)),
      ),
      PoseTemplate(
        title: 'Editorial Lean',
        category: 'Editorial',
        imageUrl: 'builtin://editorial_lean',
        anglesJson: jsonEncode({
          'leftShoulder': 18.0,
          'rightShoulder': 65.0,
          'leftElbow': 162.0,
          'rightElbow': 92.0,
          'leftHip': 155.0,
          'rightHip': 175.0,
          'leftKnee': 148.0,
          'rightKnee': 176.0,
        }),
        createdAt: now.subtract(const Duration(minutes: 2)),
      ),
      PoseTemplate(
        title: 'Studio Frame',
        category: 'Portrait',
        imageUrl: 'builtin://studio_frame',
        anglesJson: jsonEncode({
          'leftShoulder': 72.0,
          'rightShoulder': 72.0,
          'leftElbow': 82.0,
          'rightElbow': 82.0,
          'leftHip': 172.0,
          'rightHip': 172.0,
          'leftKnee': 174.0,
          'rightKnee': 174.0,
        }),
        createdAt: now.subtract(const Duration(minutes: 1)),
      ),
    ];

    for (final seed in seeds) {
      await PoseTemplate.db.insertRow(session, seed);
    }
  }
}
