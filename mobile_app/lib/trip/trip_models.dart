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
    this.restSeconds = 0,
    this.journeyId,
    this.road,
    this.ridingSeconds,
    this.traffic,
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

  /// Time stopped (rest mode) inside the trip; left out of the average speed.
  final int restSeconds;

  /// Segments of one ride from home and back share this id.
  final String? journeyId;

  /// Traffic and slopes read on the phone; null for trips recorded before that.
  final RoadSummary? road;

  /// Time riding (rest and roadside stops left out), from the server.
  final int? ridingSeconds;

  /// macet | padat | lancar, from the server; null when not known.
  final String? traffic;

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
      restSeconds: number(json['restSeconds']).round(),
      journeyId: json['journeyId']?.toString(),
      road: RoadSummary.fromJson(json),
      ridingSeconds: json['ridingSeconds'] is num ? (json['ridingSeconds'] as num).toInt() : null,
      traffic: json['traffic']?.toString(),
    );
  }
}

/// A finished trip waiting for "Tadi pakai motor apa?".
/// [serverId] is null while the summary is still waiting to be uploaded (no network).
class PendingTrip {
  const PendingTrip({
    required this.clientTripId,
    required this.startedAt,
    required this.endedAt,
    required this.distanceMeters,
    this.serverId,
    this.flagReason,
    this.journeyId,
  });

  final String clientTripId;
  final String? serverId;
  final DateTime startedAt;
  final DateTime endedAt;
  final int distanceMeters;
  final String? flagReason;
  final String? journeyId;

  /// Segments answered together: the same ride from home and back.
  bool sameJourney(PendingTrip other) =>
      other.clientTripId == clientTripId || (journeyId != null && other.journeyId == journeyId);

  factory PendingTrip.fromRecord(TripRecord r) => PendingTrip(
    clientTripId: r.clientTripId,
    serverId: r.id,
    startedAt: r.startedAt,
    endedAt: r.endedAt,
    distanceMeters: r.distanceMeters,
    flagReason: r.flagReason,
    journeyId: r.journeyId,
  );

  factory PendingTrip.fromSummary(TripSummary s) => PendingTrip(
    clientTripId: s.clientTripId,
    startedAt: s.startedAt,
    endedAt: s.endedAt,
    distanceMeters: s.distanceMeters,
    flagReason: s.flagReason,
    journeyId: s.journeyId,
  );
}

const trafficLabels = {'macet': 'Macet', 'padat': 'Padat', 'lancar': 'Lancar'};

/// Traffic and slopes of one motorcycle over the last 30 days (from the server).
class RidingPattern {
  const RidingPattern({
    required this.days,
    required this.trips,
    required this.analyzedTrips,
    required this.ridingSeconds,
    required this.macetShare,
    required this.stopCount,
    required this.suggestHeavyTraffic,
    required this.usageProfile,
    this.uphillMeters,
    this.downhillMeters,
    this.climbMeters,
    this.slopeDistanceMeters = 0,
  });

  final int days;
  final int trips;
  final int analyzedTrips;

  /// Riding seconds per macet / padat / lancar.
  final Map<String, int> ridingSeconds;
  final double macetShare;
  final int stopCount;
  final bool suggestHeavyTraffic;
  final String usageProfile;
  final int? uphillMeters;
  final int? downhillMeters;
  final int? climbMeters;
  final int slopeDistanceMeters;

  int get totalSeconds => ridingSeconds.values.fold(0, (a, b) => a + b);

  factory RidingPattern.fromJson(Map<String, dynamic> json) {
    int n(Object? v) => v is num ? v.round() : 0;
    final seconds = json['ridingSeconds'];
    return RidingPattern(
      days: n(json['days']),
      trips: n(json['trips']),
      analyzedTrips: n(json['analyzedTrips']),
      ridingSeconds: {for (final k in trafficLabels.keys) k: n(seconds is Map ? seconds[k] : null)},
      macetShare: (json['macetShare'] as num?)?.toDouble() ?? 0,
      stopCount: n(json['stopCount']),
      suggestHeavyTraffic: json['suggestHeavyTraffic'] == true,
      usageProfile: '${json['usageProfile'] ?? 'normal'}',
      uphillMeters: json['uphillMeters'] is num ? n(json['uphillMeters']) : null,
      downhillMeters: json['downhillMeters'] is num ? n(json['downhillMeters']) : null,
      climbMeters: json['climbMeters'] is num ? n(json['climbMeters']) : null,
      slopeDistanceMeters: n(json['slopeDistanceMeters']),
    );
  }
}

/// Rides among [trips]: segments of the same ride count once.
int rideCount(List<PendingTrip> trips) => {for (final p in trips) p.journeyId ?? p.clientTripId}.length;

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
