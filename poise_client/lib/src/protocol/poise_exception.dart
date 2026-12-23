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

/// Domain exception returned safely to Flutter clients.
abstract class PoiseException
    implements
        _isc.SerializableException,
        _isc.SerializableModel,
        _isc.ProtocolSerialization {
  PoiseException._({
    required this.message,
    this.code,
  });

  factory PoiseException({
    required String message,
    String? code,
  }) = _PoiseExceptionImpl;

  factory PoiseException.fromJson(Map<String, dynamic> jsonSerialization) {
    return PoiseException(
      message: jsonSerialization['message'] as String,
      code: jsonSerialization['code'] as String?,
    );
  }

  /// Human-readable error message.
  String message;

  /// Optional short error code (e.g. unauthorized, validation, not_found).
  String? code;

  /// Returns a shallow copy of this [PoiseException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PoiseException copyWith({
    String? message,
    String? code,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PoiseException',
      'message': message,
      if (code != null) 'code': code,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PoiseException',
      'message': message,
      if (code != null) 'code': code,
    };
  }

  @override
  String toString() {
    return 'PoiseException(message: $message, code: $code)';
  }
}

class _Undefined {}

class _PoiseExceptionImpl extends PoiseException {
  _PoiseExceptionImpl({
    required String message,
    String? code,
  }) : super._(
         message: message,
         code: code,
       );

  /// Returns a shallow copy of this [PoiseException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PoiseException copyWith({
    String? message,
    Object? code = _Undefined,
  }) {
    return PoiseException(
      message: message ?? this.message,
      code: code is String? ? code : this.code,
    );
  }
}
