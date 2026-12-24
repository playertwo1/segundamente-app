enum EngineRunStatus {
  pending,
  running,
  succeeded,
  skipped,
  failed,
}

enum EngineRunStage {
  scheduled,
  started,
  saved,
  attempted,
  blocked,
  accepted,
  opened,
  read,
}

class EngineRun {
  const EngineRun({
    required this.runId,
    required this.profileId,
    required this.source,
    required this.executor,
    required this.status,
    required this.stage,
    this.reasonCode,
    required this.updatedAt,
    this.sourceRefs = const <String>[],
    this.sanitizedError,
  });

  final String runId;
  final String profileId;
  final String source;
  final String executor;
  final EngineRunStatus status;
  final EngineRunStage stage;
  final String? reasonCode;
  final DateTime updatedAt;
  final List<String> sourceRefs;
  final String? sanitizedError;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'runId': runId,
      'profileId': profileId,
      'source': source,
      'executor': executor,
      'status': status.name,
      'stage': stage.name,
      'reasonCode': reasonCode,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'sourceRefs': List<String>.from(sourceRefs),
      'sanitizedError': sanitizedError,
    };
  }

  factory EngineRun.fromJson(Map<String, dynamic> json) {
    final rawRefs = json['sourceRefs'];
    return EngineRun(
      runId: json['runId'] as String,
      profileId: json['profileId'] as String,
      source: json['source'] as String,
      executor: json['executor'] as String,
      status: EngineRunStatus.values.byName(json['status'] as String),
      stage: EngineRunStage.values.byName(json['stage'] as String),
      reasonCode: json['reasonCode'] as String?,
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
      sourceRefs: rawRefs is List
          ? rawRefs.map((ref) => ref.toString()).toList(growable: false)
          : const <String>[],
      sanitizedError: json['sanitizedError'] as String?,
    );
  }

  EngineRun copyWith({
    String? runId,
    String? profileId,
    String? source,
    String? executor,
    EngineRunStatus? status,
    EngineRunStage? stage,
    String? reasonCode,
    bool clearReasonCode = false,
    DateTime? updatedAt,
    List<String>? sourceRefs,
    String? sanitizedError,
    bool clearSanitizedError = false,
  }) {
    return EngineRun(
      runId: runId ?? this.runId,
      profileId: profileId ?? this.profileId,
      source: source ?? this.source,
      executor: executor ?? this.executor,
      status: status ?? this.status,
      stage: stage ?? this.stage,
      reasonCode: clearReasonCode ? null : (reasonCode ?? this.reasonCode),
      updatedAt: updatedAt ?? this.updatedAt,
      sourceRefs: sourceRefs == null
          ? this.sourceRefs
          : List<String>.unmodifiable(sourceRefs),
      sanitizedError: clearSanitizedError
          ? null
          : (sanitizedError ?? this.sanitizedError),
    );
  }
}
