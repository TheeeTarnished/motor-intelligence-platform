import 'dart:math' as math;

/// Pure trip rules (no plugins, no I/O) so they can be tested with recorded or simulated fixes.

/// One GPS reading.
class GeoFix {
  const GeoFix({required this.lat, required this.lng, required this.time, this.accuracy = 10, this.speedMps, this.altitude});

  final double lat;
  final double lng;
  final DateTime time;

  /// Horizontal accuracy in metres (smaller is better).
  final double accuracy;

  /// Speed reported by the receiver, if any.
  final double? speedMps;

  /// Height in metres from GPS (only differences are used), when the receiver gives a usable one.
  final double? altitude;

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lng': lng,
    't': time.millisecondsSinceEpoch,
    'a': accuracy,
    if (altitude != null) 'h': altitude,
  };

  factory GeoFix.fromJson(Map<String, dynamic> json) => GeoFix(
    lat: (json['lat'] as num).toDouble(),
    lng: (json['lng'] as num).toDouble(),
    time: DateTime.fromMillisecondsSinceEpoch((json['t'] as num).toInt()),
    accuracy: (json['a'] as num?)?.toDouble() ?? 10,
    altitude: (json['h'] as num?)?.toDouble(),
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
    this.road,
  });

  final String clientTripId;

  /// Traffic and slopes read from the route; null when the route was too thin to tell.
  final RoadSummary? road;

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
    ...?road?.toJson(),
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
    road: RoadSummary.fromJson(json),
  );
}

/// Traffic and slopes of one trip, read from its route on the phone. Only these numbers go
/// to the server. Rules (agreed 2026-12-10):
/// - "tersendat": riding under [slowKmh], including short stops such as traffic lights;
/// - a short stop is still for 10 s up to [stopoverAfter]; standing still longer at one spot is
///   "singgah" (a shop, a roadside stall): not traffic, left out of the riding time;
/// - longer than 5 minutes is rest mode, already counted in restSeconds;
/// - slopes from smoothed GPS height: a stretch of 50 m rising or falling [slopeGrade] or more.
class RoadSummary {
  const RoadSummary({
    required this.slowSeconds,
    required this.stopCount,
    required this.stopoverSeconds,
    this.climbMeters,
    this.descentMeters,
    this.uphillMeters,
    this.downhillMeters,
  });

  static const slowKmh = 15.0;
  static const stopoverAfter = Duration(minutes: 2);
  static const slopeGrade = 0.05;

  final int slowSeconds;
  final int stopCount;
  final int stopoverSeconds;

  /// Null when the phone gave no usable heights.
  final int? climbMeters;
  final int? descentMeters;
  final int? uphillMeters;
  final int? downhillMeters;

  Map<String, dynamic> toJson() => {
    'slowSeconds': slowSeconds,
    'stopCount': stopCount,
    'stopoverSeconds': stopoverSeconds,
    if (climbMeters != null) 'climbMeters': climbMeters,
    if (descentMeters != null) 'descentMeters': descentMeters,
    if (uphillMeters != null) 'uphillMeters': uphillMeters,
    if (downhillMeters != null) 'downhillMeters': downhillMeters,
  };

  static RoadSummary? fromJson(Map<String, dynamic> json) {
    int? n(String key) => (json[key] as num?)?.round();
    final slow = n('slowSeconds');
    if (slow == null) return null;
    return RoadSummary(
      slowSeconds: slow,
      stopCount: n('stopCount') ?? 0,
      stopoverSeconds: n('stopoverSeconds') ?? 0,
      climbMeters: n('climbMeters'),
      descentMeters: n('descentMeters'),
      uphillMeters: n('uphillMeters'),
      downhillMeters: n('downhillMeters'),
    );
  }
}

/// Reads traffic and slopes from the kept route points of a trip between [from] and [to].
/// Points only exist where the bike moved, so a stop shows up as a long gap between two points.
RoadSummary? analyzeRoad(List<GeoFix> points, {required DateTime from, required DateTime to, int restSeconds = 0}) {
  if (points.length < 2) return null;
  var slow = 0.0, stopover = 0.0;
  var stops = 0;
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    // A segment continued after a long stop starts from where it stopped: count only its own time.
    final start = a.time.isBefore(from) ? from : a.time;
    final end = b.time.isAfter(to) ? to : b.time;
    final seconds = end.difference(start).inMilliseconds / 1000;
    if (seconds <= 0) continue;
    final kmh = distanceMeters(a.lat, a.lng, b.lat, b.lng) / seconds * 3.6;
    if (kmh >= RoadSummary.slowKmh) continue;
    if (kmh < 5 && seconds >= RoadSummary.stopoverAfter.inSeconds) {
      stopover += seconds;
    } else {
      slow += seconds;
      if (kmh < 5 && seconds >= 10) stops += 1;
    }
  }
  // Rest-mode stops are among the long gaps; they are counted in restSeconds, not here.
  final stopoverSeconds = math.max(0, stopover.round() - restSeconds);
  final slopes = _slopes(points);
  return RoadSummary(
    slowSeconds: slow.round(),
    stopCount: stops,
    stopoverSeconds: stopoverSeconds,
    climbMeters: slopes?.climb,
    descentMeters: slopes?.descent,
    uphillMeters: slopes?.uphill,
    downhillMeters: slopes?.downhill,
  );
}

/// GPS height jumps several metres between readings, so it is averaged over 100 m of road each
/// side, then read in 50 m steps. Needs heights on most points and at least 500 m of route.
({int climb, int descent, int uphill, int downhill})? _slopes(List<GeoFix> points) {
  final along = <double>[0];
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    along.add(along.last + distanceMeters(a.lat, a.lng, b.lat, b.lng));
  }
  final withHeight = [for (var i = 0; i < points.length; i++) if (points[i].altitude != null) i];
  if (along.last < 500 || withHeight.length < points.length * 0.7) return null;
  const window = 100.0, step = 50.0;
  final smooth = <(double, double)>[];
  for (final i in withHeight) {
    var sum = 0.0, count = 0;
    for (final j in withHeight) {
      if ((along[j] - along[i]).abs() <= window) {
        sum += points[j].altitude!;
        count += 1;
      }
    }
    smooth.add((along[i], sum / count));
  }
  double heightAt(double x) {
    if (x <= smooth.first.$1) return smooth.first.$2;
    for (var k = 1; k < smooth.length; k++) {
      final (x1, h1) = smooth[k];
      if (x <= x1) {
        final (x0, h0) = smooth[k - 1];
        return x1 == x0 ? h1 : h0 + (h1 - h0) * (x - x0) / (x1 - x0);
      }
    }
    return smooth.last.$2;
  }

  var climb = 0.0, descent = 0.0, uphill = 0.0, downhill = 0.0;
  final first = smooth.first.$1, last = smooth.last.$1;
  for (var x = first; x + step <= last; x += step) {
    final rise = heightAt(x + step) - heightAt(x);
    if (rise > 0) climb += rise;
    if (rise < 0) descent -= rise;
    if (rise >= step * RoadSummary.slopeGrade) uphill += step;
    if (rise <= -step * RoadSummary.slopeGrade) downhill += step;
  }
  return (climb: climb.round(), descent: descent.round(), uphill: uphill.round(), downhill: downhill.round());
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
      road: analyzeRoad(points, from: startedAt, to: endedAt, restSeconds: _rest.inSeconds),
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
  final outNorth = home.radiusMeters + 900;
  // A hill on the north leg: from the edge of the home circle the road rises 6% (54 m).
  double height(double north) => 20 + math.max(0, math.min(north, outNorth) - home.radiusMeters) * 0.06;
  void at(double northMeters, double eastMeters, {double accuracy = 8}) {
    fixes.add(GeoFix(
      lat: home.lat + northMeters / metersPerDegLat,
      lng: home.lng + eastMeters / metersPerDegLng,
      time: time,
      accuracy: accuracy,
      altitude: height(northMeters) + (fixes.length.isEven ? 1.5 : -1.5), // GPS height wobbles
    ));
    time = time.add(step);
  }

  // Parked at home for a moment.
  for (var i = 0; i < 3; i++) {
    at(0, 0);
  }
  // Out: 30 km/h ≈ 25 m every 3 s, north (uphill) then east.
  for (var n = 0.0; n <= outNorth; n += 25) {
    at(n, 0);
  }
  at(outNorth + 5000, 0, accuracy: 12); // GPS jump: 5 km in 3 s, dropped.
  for (var e = 0.0; e <= 600; e += 25) {
    at(outNorth, e);
    // A 45-second red light halfway.
    if (e == 300) {
      for (var i = 0; i < 15; i++) {
        at(outNorth + (i.isEven ? 1 : -1), 300);
      }
    }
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
