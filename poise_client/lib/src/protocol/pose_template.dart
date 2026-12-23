/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// A reusable reference pose template in the Poise community library.
abstract class PoseTemplate
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PoseTemplate._({
    this.id,
    required this.title,
    required this.category,
    required this.imageUrl,
    required this.anglesJson,
    this.createdByUserId,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory PoseTemplate({
    int? id,
    required String title,
    required String category,
    required String imageUrl,
    required String anglesJson,
    String? createdByUserId,
    DateTime? createdAt,
  }) = _PoseTemplateImpl;

  factory PoseTemplate.fromJson(Map<String, dynamic> jsonSerialization) {
    return PoseTemplate(
      id: jsonSerialization['id'] as int?,
      title: jsonSerialization['title'] as String,
      category: jsonSerialization['category'] as String,
      imageUrl: jsonSerialization['imageUrl'] as String,
      anglesJson: jsonSerialization['anglesJson'] as String,
      createdByUserId: jsonSerialization['createdByUserId'] as String?,
      createdAt: jsonSerialization['createdAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['createdAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// Display name of the pose template.
  String title;

  /// Category such as Portrait, Street, Couple, Fitness, or Editorial.
  String category;

  /// Public storage URL or builtin:// vector silhouette identifier.
  String imageUrl;

  /// JSON-encoded map of the 8 target joint angles in degrees.
  String anglesJson;

  /// Authenticated user ID of the creator (null for seeded community templates).
  String? createdByUserId;

  /// Creation timestamp (UTC).
  DateTime createdAt;

  /// Returns a shallow copy of this [PoseTemplate]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PoseTemplate copyWith({
    int? id,
    String? title,
    String? category,
    String? imageUrl,
    String? anglesJson,
    String? createdByUserId,
    DateTime? createdAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PoseTemplate',
      if (id != null) 'id': id,
      'title': title,
      'category': category,
      'imageUrl': imageUrl,
      'anglesJson': anglesJson,
      if (createdByUserId != null) 'createdByUserId': createdByUserId,
      'createdAt': createdAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PoseTemplate',
      if (id != null) 'id': id,
      'title': title,
      'category': category,
      'imageUrl': imageUrl,
      'anglesJson': anglesJson,
      if (createdByUserId != null) 'createdByUserId': createdByUserId,
      'createdAt': createdAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PoseTemplateImpl extends PoseTemplate {
  _PoseTemplateImpl({
    int? id,
    required String title,
    required String category,
    required String imageUrl,
    required String anglesJson,
    String? createdByUserId,
    DateTime? createdAt,
  }) : super._(
         id: id,
         title: title,
         category: category,
         imageUrl: imageUrl,
         anglesJson: anglesJson,
         createdByUserId: createdByUserId,
         createdAt: createdAt,
       );

  /// Returns a shallow copy of this [PoseTemplate]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PoseTemplate copyWith({
    Object? id = _Undefined,
    String? title,
    String? category,
    String? imageUrl,
    String? anglesJson,
    Object? createdByUserId = _Undefined,
    DateTime? createdAt,
  }) {
    return PoseTemplate(
      id: id is int? ? id : this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      anglesJson: anglesJson ?? this.anglesJson,
      createdByUserId: createdByUserId is String?
          ? createdByUserId
          : this.createdByUserId,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
