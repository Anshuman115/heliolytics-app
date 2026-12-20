// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'export_job.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExportRun _$ExportRunFromJson(Map<String, dynamic> json) => ExportRun(
  at: const UtcDateTimeConverter().fromJson(json['at'] as String),
  ok: json['ok'] as bool,
  errorCode: json['errorCode'] as String?,
  records: (json['records'] as num?)?.toInt() ?? 0,
  settings: (json['settings'] as num?)?.toInt() ?? 0,
  skipped: (json['skipped'] as num?)?.toInt() ?? 0,
  sizeBytes: (json['sizeBytes'] as num?)?.toInt(),
  tableCount: (json['tableCount'] as num?)?.toInt(),
);

Map<String, dynamic> _$ExportRunToJson(ExportRun instance) => <String, dynamic>{
  'at': const UtcDateTimeConverter().toJson(instance.at),
  'ok': instance.ok,
  'errorCode': instance.errorCode,
  'records': instance.records,
  'settings': instance.settings,
  'skipped': instance.skipped,
  'sizeBytes': ?instance.sizeBytes,
  'tableCount': ?instance.tableCount,
};

ExportJob _$ExportJobFromJson(Map<String, dynamic> json) => ExportJob(
  jobId: json['jobId'] as String,
  state: $enumDecodeNullable(
    _$ExportStateEnumMap,
    json['state'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  percent: (json['percent'] as num?)?.toInt() ?? 0,
  url: json['url'] as String?,
  sizeBytes: (json['sizeBytes'] as num?)?.toInt(),
  tableCount: (json['tableCount'] as num?)?.toInt() ?? 0,
  tables:
      (json['tables'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
  error: json['error'] as String?,
  runs30:
      (json['runs30'] as List<dynamic>?)
          ?.map((e) => ExportRun.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$ExportJobToJson(ExportJob instance) => <String, dynamic>{
  'jobId': instance.jobId,
  'state': ?_$ExportStateEnumMap[instance.state],
  'percent': instance.percent,
  'url': ?instance.url,
  'sizeBytes': ?instance.sizeBytes,
  'tableCount': instance.tableCount,
  'tables': instance.tables,
  'error': instance.error,
  'runs30': instance.runs30.map((e) => e.toJson()).toList(),
};

const _$ExportStateEnumMap = {
  ExportState.running: 'running',
  ExportState.ready: 'ready',
  ExportState.failed: 'failed',
};
