import 'models.dart';

/// Approved 2026-12-01 for diagnostic verdicts and reused for component cards:
/// >=70 good, 30-69 check / replace soon, <30 replace now.
const goodThreshold = 70;
const replaceNowThreshold = 30;

enum HealthStatus { good, replaceSoon, replaceNow, unknown }

HealthStatus statusForPercent(int? percent) {
  if (percent == null) return HealthStatus.unknown;
  if (percent >= goodThreshold) return HealthStatus.good;
  if (percent >= replaceNowThreshold) return HealthStatus.replaceSoon;
  return HealthStatus.replaceNow;
}

/// Latest completed diagnosis for one component, read from `/diagnostics/history`.
class DiagnosisSummary {
  const DiagnosisSummary({
    required this.sessionId,
    this.completedAt,
    this.conditionPercent,
    this.verdict,
    this.summary,
    this.recommendation,
    this.symptoms = const [],
    this.aiExplanation = false,
    this.safetyWarning = false,
  });

  final String sessionId;
  final DateTime? completedAt;
  final int? conditionPercent;
  final String? verdict;
  final String? summary;
  final String? recommendation;
  final List<String> symptoms;
  final bool aiExplanation;
  final bool safetyWarning;

  static DiagnosisSummary? fromHistoryEntry(Map<String, dynamic> entry) {
    final result = entry['result'];
    if (result is! Map) return null;
    final symptomsRaw = result['possibleSymptomsJson'];
    final percent = result['conditionPercent'];
    return DiagnosisSummary(
      sessionId: '${entry['id'] ?? ''}',
      completedAt: DateTime.tryParse('${entry['completedAt'] ?? result['createdAt'] ?? ''}'),
      conditionPercent: percent is num ? percent.round() : null,
      verdict: result['verdict']?.toString(),
      summary: result['summary']?.toString(),
      recommendation: result['recommendation']?.toString(),
      symptoms: symptomsRaw is List
          ? symptomsRaw.whereType<Map>().map((s) => '${s['name'] ?? ''}').where((s) => s.isNotEmpty).toList()
          : const [],
      aiExplanation: result['aiExplanation'] == true,
      safetyWarning: result['safetyWarning'] == true,
    );
  }
}

/// One component card: the condition comes from the newest real source.
class ComponentHealth {
  const ComponentHealth({
    required this.component,
    this.percent,
    this.source,
    this.updatedAt,
    this.schedule,
    this.diagnosis,
  });

  final DiagnosticCatalogComponent component;
  final int? percent;
  /// 'diagnosis' (interview + last service), 'schedule' (last service vs sourced interval), or null.
  final String? source;
  final DateTime? updatedAt;
  final MaintenanceSchedule? schedule;
  final DiagnosisSummary? diagnosis;

  HealthStatus get status => schedule?.status == 'overdue' && source == 'schedule'
      ? HealthStatus.replaceNow
      : statusForPercent(percent);
}

/// Chain only for chain-driven motorcycles; cooling only when liquid cooling is known.
bool componentApplies(DiagnosticCatalogComponent component, Motorcycle motor) {
  final code = component.code.toLowerCase();
  if (code.contains('chain')) {
    final drive = (motor.driveType ?? '').toLowerCase();
    return drive.contains('chain') && !drive.contains('belt') && !drive.contains('cvt');
  }
  if (code.contains('cooling')) {
    final cooling = (motor.coolingType ?? '').toLowerCase();
    return cooling.contains('liquid') || cooling.contains('radiator') || cooling.contains('cairan');
  }
  return true;
}

List<ComponentHealth> buildComponentHealth({
  required Motorcycle motor,
  required List<DiagnosticCatalogComponent> catalog,
  required List<MaintenanceSchedule> schedules,
  required List<Map<String, dynamic>> history,
}) {
  final result = <ComponentHealth>[];
  for (final component in catalog.where((c) => componentApplies(c, motor))) {
    final componentSchedules = schedules.where((s) => s.componentId == component.id).toList()
      ..sort((a, b) => (a.conditionPercent ?? 101).compareTo(b.conditionPercent ?? 101));
    final schedule = componentSchedules.firstOrNull;
    final diagnoses = history
        .where((h) => '${h['motorcycleId']}' == motor.id && '${h['componentId']}' == component.id)
        .map(DiagnosisSummary.fromHistoryEntry)
        .whereType<DiagnosisSummary>()
        .toList()
      ..sort((a, b) => (b.completedAt ?? DateTime(0)).compareTo(a.completedAt ?? DateTime(0)));
    final diagnosis = diagnoses.firstOrNull;
    final lastService = schedule?.lastServiceAt;
    // A service recorded after the interview makes that interview stale (the part may have been replaced).
    final diagnosisCurrent = diagnosis != null &&
        diagnosis.conditionPercent != null &&
        (lastService == null || (diagnosis.completedAt ?? DateTime(0)).isAfter(lastService));
    if (diagnosisCurrent) {
      result.add(ComponentHealth(component: component, percent: diagnosis.conditionPercent, source: 'diagnosis', updatedAt: diagnosis.completedAt, schedule: schedule, diagnosis: diagnosis));
    } else if (schedule?.conditionPercent != null) {
      result.add(ComponentHealth(component: component, percent: schedule!.conditionPercent, source: 'schedule', updatedAt: lastService, schedule: schedule, diagnosis: diagnosis));
    } else {
      result.add(ComponentHealth(component: component, schedule: schedule, diagnosis: diagnosis));
    }
  }
  return result;
}

/// Motor score = plain average of the components that have a real condition value.
int? motorScore(List<ComponentHealth> components) {
  final known = components.map((c) => c.percent).whereType<int>().toList();
  if (known.isEmpty) return null;
  return (known.reduce((a, b) => a + b) / known.length).round();
}
