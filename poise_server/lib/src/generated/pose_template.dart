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
import 'dart:async' as _ida;
import 'package:serverpod/serverpod.dart' as _is;

/// A reusable reference pose template in the Poise community library.
abstract class PoseTemplate
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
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
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['createdAt']),
    );
  }

  static final t = PoseTemplateTable();

  static const db = PoseTemplateRepository._();

  @override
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

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PoseTemplate]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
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

  static PoseTemplateInclude include() {
    return PoseTemplateInclude._();
  }

  static PoseTemplateIncludeList includeList({
    _is.WhereExpressionBuilder<PoseTemplateTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PoseTemplateTable>? orderBy,
    _is.OrderByListBuilder<PoseTemplateTable>? orderByList,
    PoseTemplateInclude? include,
  }) {
    return PoseTemplateIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PoseTemplate.t),
      orderByList: orderByList?.call(PoseTemplate.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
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
  @_is.useResult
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

class PoseTemplateUpdateTable extends _is.UpdateTable<PoseTemplateTable> {
  PoseTemplateUpdateTable(super.table);

  _is.ColumnValue<String, String> title(String value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<String, String> category(String value) => _is.ColumnValue(
    table.category,
    value,
  );

  _is.ColumnValue<String, String> imageUrl(String value) => _is.ColumnValue(
    table.imageUrl,
    value,
  );

  _is.ColumnValue<String, String> anglesJson(String value) => _is.ColumnValue(
    table.anglesJson,
    value,
  );

  _is.ColumnValue<String, String> createdByUserId(String? value) =>
      _is.ColumnValue(
        table.createdByUserId,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
        value,
      );
}

class PoseTemplateTable extends _is.Table<int?> {
  PoseTemplateTable({super.tableRelation}) : super(tableName: 'pose_template') {
    updateTable = PoseTemplateUpdateTable(this);
    title = _is.ColumnString(
      'title',
      this,
    );
    category = _is.ColumnString(
      'category',
      this,
    );
    imageUrl = _is.ColumnString(
      'imageUrl',
      this,
    );
    anglesJson = _is.ColumnString(
      'anglesJson',
      this,
    );
    createdByUserId = _is.ColumnString(
      'createdByUserId',
      this,
    );
    createdAt = _is.ColumnDateTime(
      'createdAt',
      this,
      hasDefault: true,
    );
  }

  late final PoseTemplateUpdateTable updateTable;

  /// Display name of the pose template.
  late final _is.ColumnString title;

  /// Category such as Portrait, Street, Couple, Fitness, or Editorial.
  late final _is.ColumnString category;

  /// Public storage URL or builtin:// vector silhouette identifier.
  late final _is.ColumnString imageUrl;

  /// JSON-encoded map of the 8 target joint angles in degrees.
  late final _is.ColumnString anglesJson;

  /// Authenticated user ID of the creator (null for seeded community templates).
  late final _is.ColumnString createdByUserId;

  /// Creation timestamp (UTC).
  late final _is.ColumnDateTime createdAt;

  @override
  List<_is.Column> get columns => [
    id,
    title,
    category,
    imageUrl,
    anglesJson,
    createdByUserId,
    createdAt,
  ];
}

class PoseTemplateInclude extends _is.IncludeObject {
  PoseTemplateInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PoseTemplate.t;
}

class PoseTemplateIncludeList extends _is.IncludeList {
  PoseTemplateIncludeList._({
    _is.WhereExpressionBuilder<PoseTemplateTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PoseTemplate.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PoseTemplate.t;
}

class PoseTemplateRepository {
  const PoseTemplateRepository._();

  /// Returns a list of [PoseTemplate]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<PoseTemplate>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PoseTemplateTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PoseTemplateTable>? orderBy,
    _is.OrderByListBuilder<PoseTemplateTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PoseTemplate>(
      where: where?.call(PoseTemplate.t),
      orderBy: orderBy?.call(PoseTemplate.t),
      orderByList: orderByList?.call(PoseTemplate.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [PoseTemplate]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `PoseTemplate.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<PoseTemplate>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PoseTemplateTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PoseTemplateTable>? orderBy,
    _is.OrderByListBuilder<PoseTemplateTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<PoseTemplate>(
      where: where?.call(PoseTemplate.t),
      orderBy: orderBy?.call(PoseTemplate.t),
      orderByList: orderByList?.call(PoseTemplate.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [PoseTemplate] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<PoseTemplate?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PoseTemplateTable>? where,
    int? offset,
    _is.OrderByBuilder<PoseTemplateTable>? orderBy,
    _is.OrderByListBuilder<PoseTemplateTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PoseTemplate>(
      where: where?.call(PoseTemplate.t),
      orderBy: orderBy?.call(PoseTemplate.t),
      orderByList: orderByList?.call(PoseTemplate.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PoseTemplate] by its [id] or null if no such row exists.
  Future<PoseTemplate?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PoseTemplate>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PoseTemplate]s in the list and returns the inserted rows.
  ///
  /// The returned [PoseTemplate]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PoseTemplate>> insert(
    _is.DatabaseSession session,
    List<PoseTemplate> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PoseTemplate>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PoseTemplate] and returns the inserted row.
  ///
  /// The returned [PoseTemplate] will have its `id` field set.
  Future<PoseTemplate> insertRow(
    _is.DatabaseSession session,
    PoseTemplate row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PoseTemplate>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PoseTemplate]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [PoseTemplate]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PoseTemplate>> upsert(
    _is.DatabaseSession session,
    List<PoseTemplate> rows, {
    required _is.ColumnSelections<PoseTemplateTable> conflictColumns,
    _is.ColumnSelections<PoseTemplateTable>? updateColumns,
    _is.WhereExpressionBuilder<PoseTemplateTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PoseTemplate>(
      rows,
      conflictColumns: conflictColumns(PoseTemplate.t),
      updateColumns: updateColumns?.call(PoseTemplate.t),
      updateWhere: updateWhere?.call(PoseTemplate.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PoseTemplate] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [PoseTemplate] will have its `id` field set.
  Future<PoseTemplate?> upsertRow(
    _is.DatabaseSession session,
    PoseTemplate row, {
    required _is.ColumnSelections<PoseTemplateTable> conflictColumns,
    _is.ColumnSelections<PoseTemplateTable>? updateColumns,
    _is.WhereExpressionBuilder<PoseTemplateTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PoseTemplate>(
      row,
      conflictColumns: conflictColumns(PoseTemplate.t),
      updateColumns: updateColumns?.call(PoseTemplate.t),
      updateWhere: updateWhere?.call(PoseTemplate.t),
      transaction: transaction,
    );
  }

  /// Updates all [PoseTemplate]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PoseTemplate>> update(
    _is.DatabaseSession session,
    List<PoseTemplate> rows, {
    _is.ColumnSelections<PoseTemplateTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PoseTemplate>(
      rows,
      columns: columns?.call(PoseTemplate.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PoseTemplate]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PoseTemplate> updateRow(
    _is.DatabaseSession session,
    PoseTemplate row, {
    _is.ColumnSelections<PoseTemplateTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PoseTemplate>(
      row,
      columns: columns?.call(PoseTemplate.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PoseTemplate] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PoseTemplate?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PoseTemplateUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PoseTemplate>(
      id,
      columnValues: columnValues(PoseTemplate.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PoseTemplate]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PoseTemplate>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PoseTemplateUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PoseTemplateTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PoseTemplateTable>? orderBy,
    _is.OrderByListBuilder<PoseTemplateTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PoseTemplate>(
      columnValues: columnValues(PoseTemplate.t.updateTable),
      where: where(PoseTemplate.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PoseTemplate.t),
      orderByList: orderByList?.call(PoseTemplate.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PoseTemplate]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PoseTemplate>> delete(
    _is.DatabaseSession session,
    List<PoseTemplate> rows, {
    _is.OrderByBuilder<PoseTemplateTable>? orderBy,
    _is.OrderByListBuilder<PoseTemplateTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PoseTemplate>(
      rows,
      orderBy: orderBy?.call(PoseTemplate.t),
      orderByList: orderByList?.call(PoseTemplate.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PoseTemplate].
  Future<PoseTemplate> deleteRow(
    _is.DatabaseSession session,
    PoseTemplate row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PoseTemplate>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PoseTemplate>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PoseTemplateTable> where,
    _is.OrderByBuilder<PoseTemplateTable>? orderBy,
    _is.OrderByListBuilder<PoseTemplateTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PoseTemplate>(
      where: where(PoseTemplate.t),
      orderBy: orderBy?.call(PoseTemplate.t),
      orderByList: orderByList?.call(PoseTemplate.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PoseTemplateTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PoseTemplate>(
      where: where?.call(PoseTemplate.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PoseTemplate] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PoseTemplateTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PoseTemplate>(
      where: where(PoseTemplate.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
