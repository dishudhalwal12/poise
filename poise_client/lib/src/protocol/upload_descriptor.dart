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

/// Server-issued upload metadata for direct cloud/database storage uploads.
abstract class UploadDescriptor
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  UploadDescriptor._({
    required this.path,
    required this.description,
  });

  factory UploadDescriptor({
    required String path,
    required String description,
  }) = _UploadDescriptorImpl;

  factory UploadDescriptor.fromJson(Map<String, dynamic> jsonSerialization) {
    return UploadDescriptor(
      path: jsonSerialization['path'] as String,
      description: jsonSerialization['description'] as String,
    );
  }

  /// Server-derived object storage path scoped to the authenticated user.
  String path;

  /// JSON upload description expected by Serverpod FileUploader.
  String description;

  /// Returns a shallow copy of this [UploadDescriptor]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  UploadDescriptor copyWith({
    String? path,
    String? description,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UploadDescriptor',
      'path': path,
      'description': description,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'UploadDescriptor',
      'path': path,
      'description': description,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UploadDescriptorImpl extends UploadDescriptor {
  _UploadDescriptorImpl({
    required String path,
    required String description,
  }) : super._(
         path: path,
         description: description,
       );

  /// Returns a shallow copy of this [UploadDescriptor]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  UploadDescriptor copyWith({
    String? path,
    String? description,
  }) {
    return UploadDescriptor(
      path: path ?? this.path,
      description: description ?? this.description,
    );
  }
}
