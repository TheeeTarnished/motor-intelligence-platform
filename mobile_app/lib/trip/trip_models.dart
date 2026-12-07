import 'trip_engine.dart';

/// A trip summary as the server keeps it.
class TripRecord {
  const TripRecord({
    required this.id,
    required this.clientTripId,
    required this.status,
    required this.source,
    required this.startedAt,
    required this.endedAt,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.avgSpeedKmh,
    required this.maxSpeedKmh,
    this.motorcycleId,
    this.flagReason,
    this.kmAdded,
  });

  final String id;
  final String clientTripId;

  /// unassigned | assigned | not_mine
  final String status;
  final String source;
  final DateTime startedAt;
  final DateTime endedAt;
  final int distanceMeters;
  final int durationSeconds;
  final double avgSpeedKmh;
  final double maxSpeedKmh;
  final String? motorcycleId;
  final String? flagReason;
  final int? kmAdded;

  bool get flagged => flagReason != null;

  factory TripRecord.fromJson(Map<String, dynamic> json) {
    double number(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    return TripRecord(
      id: '${json['id']}',
      clientTripId: '${json['clientTripId']}',
      status: '${json['status'] ?? 'unassigned'}',
      source: '${json['source'] ?? 'manual'}',
      startedAt: DateTime.parse('${json['startedAt']}').toLocal(),
      endedAt: DateTime.parse('${json['endedAt']}').toLocal(),
      distanceMeters: number(json['distanceMeters']).round(),
      durationSeconds: number(json['durationSeconds']).round(),
      avgSpeedKmh: number(json['avgSpeedKmh']),
      maxSpeedKmh: number(json['maxSpeedKmh']),
      motorcycleId: json['motorcycleId']?.toString(),
      flagReason: json['flagged'] == true ? (json['flagReason']?.toString() ?? 'Kecepatan tidak wajar') : null,
      kmAdded: json['kmAdded'] is num ? (json['kmAdded'] as num).toInt() : null,
    );
  }
}

/// A finished trip waiting for "Tadi pakai motor apa?".
/// [serverId] is null while the summary is still waiting to be uploaded (no network).
class PendingTrip {
  const PendingTrip({required this.clientTripId, required this.startedAt, required this.endedAt, required this.distanceMeters, this.serverId, this.flagReason});

  final String clientTripId;
  final String? serverId;
  final DateTime startedAt;
  final DateTime endedAt;
  final int distanceMeters;
  final String? flagReason;

  factory PendingTrip.fromRecord(TripRecord r) => PendingTrip(
    clientTripId: r.clientTripId,
    serverId: r.id,
    startedAt: r.startedAt,
    endedAt: r.endedAt,
    distanceMeters: r.distanceMeters,
    flagReason: r.flagReason,
  );

  factory PendingTrip.fromSummary(TripSummary s) => PendingTrip(
    clientTripId: s.clientTripId,
    startedAt: s.startedAt,
    endedAt: s.endedAt,
    distanceMeters: s.distanceMeters,
    flagReason: s.flagReason,
  );
}

String formatTripKm(int meters) {
  final km = meters / 1000;
  return '${km.toStringAsFixed(km < 10 ? 1 : 0).replaceAll('.', ',')} km';
}

String formatTripDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  if (h > 0) return '$h j $m mnt';
  if (d.inMinutes > 0) return '$m mnt';
  return '${d.inSeconds} dtk';
}
