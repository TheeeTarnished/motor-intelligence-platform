import 'dart:math' as math;

/// Pure trip rules (no plugins, no I/O) so they can be tested with recorded or simulated fixes.

/// One GPS reading.
class GeoFix {
  const GeoFix({required this.lat, required this.lng, required this.time, this.accuracy = 10, this.speedMps});

  final double lat;
  final double lng;
  final DateTime time;

  /// Horizontal accuracy in metres (smaller is better).
  final double accuracy;

  /// Speed reported by the receiver, if any.
  final double? speedMps;

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 't': time.millisecondsSinceEpoch, 'a': accuracy};

  factory GeoFix.fromJson(Map<String, dynamic> json) => GeoFix(
    lat: (json['lat'] as num).toDouble(),
    lng: (json['lng'] as num).toDouble(),
    time: DateTime.fromMillisecondsSinceEpoch((json['t'] as num).toInt()),
    accuracy: (json['a'] as num?)?.toDouble() ?? 10,
  );
}

/// Great-circle distance in metres.
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// The user's home circle.
class HomeZone {
  const HomeZone({required this.lat, required this.lng, required this.radiusMeters});

  final double lat;
  final double lng;
  final double radiusMeters;

  static const minRadius = 100.0;
  static const maxRadius = 2000.0;

  double distanceTo(GeoFix fix) => distanceMeters(lat, lng, fix.lat, fix.lng);

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'radius': radiusMeters};

  static HomeZone? fromJson(Object? json) {
    if (json is! Map) return null;
    final lat = json['lat'], lng = json['lng'], radius = json['radius'];
    if (lat is! num || lng is! num || radius is! num) return null;
    return HomeZone(lat: lat.toDouble(), lng: lng.toDouble(), radiusMeters: radius.toDouble().clamp(minRadius, maxRadius));
  }
}

enum ZoneEvent { left, entered }

/// Decides when the rider left or came back to the home circle.
///
/// Two readings in a row are needed for either event, and leaving also needs the reading to be
/// clearly outside (radius plus its own accuracy), so GPS drift at the edge does not start trips.
class GeofenceWatcher {
  GeofenceWatcher(this.zone, {this.confirmations = 2, this.maxAccuracy = 100});

  final HomeZone zone;
  final int confirmations;
  final double maxAccuracy;

  /// null until the first usable reading.
  bool? _inside;
  int _streak = 0;

  bool? get inside => _inside;

  ZoneEvent? update(GeoFix fix) {
    if (fix.accuracy > maxAccuracy) return null;
    final d = zone.distanceTo(fix);
    final clearlyOutside = d > zone.radiusMeters + math.min(fix.accuracy, 50);
    final clearlyInside = d < zone.radiusMeters;
    if (_inside == null) {
      // First reading only sets where we are; leaving needs an actual crossing afterwards.
      if (clearlyInside || clearlyOutside) _inside = clearlyInside;
      return null;
    }
    final crossing = _inside! ? clearlyOutside : clearlyInside;
    if (!crossing) {
      _streak = 0;
      return null;
    }
    _streak += 1;
    if (_streak < confirmations) return null;
    _streak = 0;
    _inside = !_inside!;
    return _inside! ? ZoneEvent.entered : ZoneEvent.left;
  }

  /// Used when a recording starts manually outside, or ends: we know where we are.
  void assume({required bool inside}) {
    _inside = inside;
    _streak = 0;
  }
}

/// Summary of a finished trip; the only part that is sent to the server.
class TripSummary {
  const TripSummary({
    required this.clientTripId,
    required this.source,
    required this.startedAt,
    required this.endedAt,
    required this.distanceMeters,
    required this.maxSpeedKmh,
    this.flagReason,
    this.restSeconds = 0,
    this.journeyId,
  });

  final String clientTripId;

  /// Segments of one ride from home and back share this id (split by stops over 30 minutes).
  final String? journeyId;

  /// Time stopped in rest mode inside this trip; not counted in the average speed.
  final int restSeconds;

  /// auto | manual
  final String source;
  final DateTime startedAt;
  final DateTime endedAt;
  final int distanceMeters;
  final double maxSpeedKmh;
  final String? flagReason;

  bool get flagged => flagReason != null;
  Duration get duration => endedAt.difference(startedAt);
  Duration get movingDuration => duration - Duration(seconds: restSeconds);
  double get avgSpeedKmh => movingDuration.inSeconds <= 0 ? 0 : distanceMeters / movingDuration.inSeconds * 3.6;

  Map<String, dynamic> toJson() => {
    'clientTripId': clientTripId,
    'source': source,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'endedAt': endedAt.toUtc().toIso8601String(),
    'distanceMeters': distanceMeters,
    'maxSpeedKmh': double.parse(maxSpeedKmh.toStringAsFixed(1)),
    'flagged': flagged,
    if (flagReason != null) 'flagReason': flagReason,
    'restSeconds': restSeconds,
    if (journeyId != null) 'journeyId': journeyId,
  };

  factory TripSummary.fromJson(Map<String, dynamic> json) => TripSummary(
    clientTripId: json['clientTripId'] as String,
    source: json['source'] as String? ?? 'manual',
    startedAt: DateTime.parse(json['startedAt'] as String).toLocal(),
    endedAt: DateTime.parse(json['endedAt'] as String).toLocal(),
    distanceMeters: (json['distanceMeters'] as num).toInt(),
    maxSpeedKmh: (json['maxSpeedKmh'] as num?)?.toDouble() ?? 0,
    flagReason: json['flagReason'] as String?,
    restSeconds: (json['restSeconds'] as num?)?.toInt() ?? 0,
    journeyId: json['journeyId'] as String?,
  );
}

/// Accumulates one trip from GPS readings and filters out what a motorbike cannot do.
class TripRecorder {
  TripRecorder({required this.clientTripId, required this.source, required this.startedAt, String? journeyId})
      : journeyId = journeyId ?? clientTripId;

  /// Readings less accurate than this are ignored.
  static const maxAccuracy = 50.0;

  /// A jump implying more than this between two readings is a GPS error and is dropped.
  static const jumpSpeedKmh = 200.0;

  /// Speeds above this for [sustainedSeconds] or longer flag the trip for checking.
  static const flagSpeedKmh = 150.0;
  static const sustainedSeconds = 30;

  /// Trips shorter than this are GPS noise, not trips.
  static const minAutoMeters = 300;
  static const minManualMeters = 50;

  final String clientTripId;
  final String source;
  final DateTime startedAt;
  final String journeyId;

  final List<GeoFix> points = [];
  Duration _rest = Duration.zero;

  Duration get rest => _rest;

  /// A stop (rest mode) that ended; its time is left out of the average speed.
  void addRest(Duration stop) {
    if (stop > Duration.zero) _rest += stop;
  }

  /// Puts the next reading's start at [fix] without adding distance: used after walking
  /// (the bike did not move) and when resuming from a stop.
  void reanchor(GeoFix fix) {
    if (fix.accuracy > maxAccuracy) return;
    final last = this.last;
    if (last == null || distanceMeters(last.lat, last.lng, fix.lat, fix.lng) < math.max(8, fix.accuracy)) return;
    points.add(fix);
    _currentSpeedKmh = 0;
    _fastSeconds = 0;
  }
  double _distance = 0;
  double _maxSpeedKmh = 0;
  double _currentSpeedKmh = 0;
  double _fastSeconds = 0;
  double _longestFastSeconds = 0;
  int dropped = 0;

  double get distance => _distance;
  double get maxSpeedKmh => _maxSpeedKmh;
  double get currentSpeedKmh => _currentSpeedKmh;
  GeoFix? get last => points.isEmpty ? null : points.last;

  /// Adds a reading; returns false when it was dropped (inaccurate, out of order, or a jump).
  bool add(GeoFix fix) {
    if (fix.accuracy > maxAccuracy) {
      dropped += 1;
      return false;
    }
    final prev = last;
    if (prev == null) {
      points.add(fix);
      return true;
    }
    final seconds = fix.time.difference(prev.time).inMilliseconds / 1000;
    if (seconds <= 0) {
      dropped += 1;
      return false;
    }
    final d = distanceMeters(prev.lat, prev.lng, fix.lat, fix.lng);
    final kmh = d / seconds * 3.6;
    if (kmh > jumpSpeedKmh) {
      dropped += 1;
      return false;
    }
    // Movement within the reading's own error is standing still: do not add drift.
    if (d < math.max(8, fix.accuracy)) {
      _currentSpeedKmh = 0;
      return true;
    }
    points.add(fix);
    _distance += d;
    _currentSpeedKmh = kmh;
    // Only segments of a few seconds give a trustworthy speed.
    if (seconds >= 2) _maxSpeedKmh = math.max(_maxSpeedKmh, kmh);
    if (kmh > flagSpeedKmh) {
      _fastSeconds += seconds;
      _longestFastSeconds = math.max(_longestFastSeconds, _fastSeconds);
    } else {
      _fastSeconds = 0;
    }
    return true;
  }

  String? get flagReason => _longestFastSeconds >= sustainedSeconds
      ? 'Di atas ${flagSpeedKmh.round()} km/j selama ${_longestFastSeconds.round()} detik'
      : null;

  /// The summary, or null when the trip is too short to keep.
  TripSummary? finish(DateTime endedAt) {
    final min = source == 'auto' ? minAutoMeters : minManualMeters;
    if (_distance < min || !endedAt.isAfter(startedAt)) return null;
    return TripSummary(
      clientTripId: clientTripId,
      source: source,
      startedAt: startedAt,
      endedAt: endedAt,
      distanceMeters: _distance.round(),
      maxSpeedKmh: _maxSpeedKmh,
      flagReason: flagReason,
      // Never all of the trip: the server needs some riding time.
      restSeconds: math.min(_rest.inSeconds, math.max(0, endedAt.difference(startedAt).inSeconds - 1)),
      journeyId: journeyId,
    );
  }

  Map<String, dynamic> toJson() => {
    'clientTripId': clientTripId,
    'source': source,
    'startedAt': startedAt.toIso8601String(),
    'journeyId': journeyId,
    'restSeconds': _rest.inSeconds,
    'points': points.map((p) => p.toJson()).toList(),
  };

  /// Rebuilds a recording after the app was closed mid-trip.
  static TripRecorder? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      final recorder = TripRecorder(
        clientTripId: json['clientTripId'] as String,
        source: json['source'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String),
        journeyId: json['journeyId'] as String?,
      );
      recorder._rest = Duration(seconds: (json['restSeconds'] as num?)?.toInt() ?? 0);
      for (final p in (json['points'] as List? ?? const [])) {
        recorder.add(GeoFix.fromJson(Map<String, dynamic>.from(p as Map)));
      }
      return recorder;
    } catch (_) {
      return null;
    }
  }
}

/// Notices the bike standing still: no movement beyond [radius] for [window].
/// Readings while walking (motion sensor says on foot) do not count as the bike moving.
class StillDetector {
  static const window = Duration(minutes: 5);
  static const radius = 30.0;

  GeoFix? _anchor;
  DateTime? _since;

  DateTime? get since => _since;
  GeoFix? get anchor => _anchor;

  void reset() {
    _anchor = null;
    _since = null;
  }

  void update(GeoFix fix, {bool walking = false}) {
    if (fix.accuracy > TripRecorder.maxAccuracy) return;
    final anchor = _anchor;
    if (anchor == null) {
      _anchor = fix;
      _since = fix.time;
      return;
    }
    if (walking) return;
    if (distanceMeters(anchor.lat, anchor.lng, fix.lat, fix.lng) > radius) {
      _anchor = fix;
      _since = fix.time;
    }
  }

  bool isStill(DateTime now) => _since != null && now.difference(_since!) >= window;
}

/// During a stop the bike moves on when a reading is clearly away from where it stopped
/// (low-power readings are rough, so their own error is added to the 50 m).
bool movedAwayFrom(GeoFix stop, GeoFix fix) =>
    distanceMeters(stop.lat, stop.lng, fix.lat, fix.lng) > 50 + fix.accuracy;

/// Stops longer than this split the ride into segments (asked about together at home).
const segmentSplitAfter = Duration(minutes: 30);

/// Routes stay on the phone for 30 days after the trip (decision 2026-12-07); the summary on the
/// server is kept until the user deletes it.
const routeRetention = Duration(days: 30);

/// True when a stored route (list of point JSON) ended more than [routeRetention] ago, or is unreadable.
bool routeExpired(Object? stored, DateTime now) {
  if (stored is! List || stored.isEmpty) return true;
  final last = stored.last;
  final t = last is Map ? last['t'] : null;
  if (t is! num) return true;
  return now.difference(DateTime.fromMillisecondsSinceEpoch(t.toInt())) > routeRetention;
}

/// Readings from just before leaving the circle, starting at the last moment the rider stood
/// still, so parking time is not counted as riding but the start of the ride is.
List<GeoFix> movingTail(List<GeoFix> fixes) {
  for (var i = fixes.length - 2; i >= 0; i--) {
    final a = fixes[i], b = fixes[i + 1];
    if (distanceMeters(a.lat, a.lng, b.lat, b.lng) < math.max(8, b.accuracy)) return fixes.sublist(i + 1);
  }
  return fixes;
}

/// A route that leaves home, rides about 2.4 km out and back at town speed, with one GPS jump
/// (dropped by the filter). Used by "Mode simulasi" and by tests.
List<GeoFix> simulatedRoute(HomeZone home, DateTime start, {Duration step = const Duration(seconds: 3)}) {
  final fixes = <GeoFix>[];
  var time = start;
  const metersPerDegLat = 111320.0;
  final metersPerDegLng = 111320.0 * math.cos(home.lat * math.pi / 180);
  void at(double northMeters, double eastMeters, {double accuracy = 8}) {
    fixes.add(GeoFix(
      lat: home.lat + northMeters / metersPerDegLat,
      lng: home.lng + eastMeters / metersPerDegLng,
      time: time,
      accuracy: accuracy,
    ));
    time = time.add(step);
  }

  // Parked at home for a moment.
  for (var i = 0; i < 3; i++) {
    at(0, 0);
  }
  // Out: 30 km/h ≈ 25 m every 3 s, north then east.
  final outNorth = home.radiusMeters + 900;
  for (var n = 0.0; n <= outNorth; n += 25) {
    at(n, 0);
  }
  at(outNorth + 5000, 0, accuracy: 12); // GPS jump: 5 km in 3 s, dropped.
  for (var e = 0.0; e <= 600; e += 25) {
    at(outNorth, e);
  }
  // A 6-minute stop (rest mode), e.g. buying coffee.
  for (var i = 0; i < 120; i++) {
    at(outNorth + (i.isEven ? 2 : -2), 600);
  }
  // Back the same way.
  for (var e = 600.0; e >= 0; e -= 25) {
    at(outNorth, e);
  }
  for (var n = outNorth; n >= 0; n -= 25) {
    at(n, 0);
  }
  for (var i = 0; i < 3; i++) {
    at(0, 0);
  }
  return fixes;
}
