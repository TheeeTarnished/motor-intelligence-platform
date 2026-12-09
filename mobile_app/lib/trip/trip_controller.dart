import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import 'location_source.dart';
import 'trip_engine.dart';
import 'trip_models.dart';
import 'trip_storage.dart';

enum TripPhase {
  /// Nothing is listening to GPS.
  off,

  /// Waiting for the rider to leave the home circle.
  monitoring,
  recording,

  /// Stopped for a while mid-ride: GPS chip off, recording resumes when the bike moves.
  resting,
}

const _keep = Object();

class TripState {
  const TripState({
    this.loaded = false,
    this.home,
    this.autoEnabled = false,
    this.simulation = false,
    this.lastMotorcycleId,
    this.phase = TripPhase.off,
    this.recordingSource,
    this.startedAt,
    this.distanceMeters = 0,
    this.speedKmh = 0,
    this.access,
    this.notice,
    this.unanswered = const [],
    this.askVersion = 0,
    this.restSince,
  });

  final bool loaded;
  final HomeZone? home;
  final bool autoEnabled;

  /// "Mode simulasi" replays a sample route instead of real GPS (for testing).
  final bool simulation;

  /// Preselected answer for "Tadi pakai motor apa?".
  final String? lastMotorcycleId;
  final TripPhase phase;
  final String? recordingSource;
  final DateTime? startedAt;
  final int distanceMeters;
  final double speedKmh;
  final LocationAccess? access;

  /// Short message for the user (permission refused, trip too short, ...).
  final String? notice;

  /// Finished trips still waiting for "Tadi pakai motor apa?".
  final List<PendingTrip> unanswered;

  /// Goes up when a trip just finished and the question should pop up now.
  final int askVersion;

  /// When the current stop began (rest mode).
  final DateTime? restSince;

  /// A ride is in progress: riding or resting.
  bool get recording => phase == TripPhase.recording || phase == TripPhase.resting;
  bool get resting => phase == TripPhase.resting;

  TripState copyWith({
    bool? loaded,
    Object? home = _keep,
    bool? autoEnabled,
    bool? simulation,
    Object? lastMotorcycleId = _keep,
    TripPhase? phase,
    Object? recordingSource = _keep,
    Object? startedAt = _keep,
    int? distanceMeters,
    double? speedKmh,
    Object? access = _keep,
    Object? notice = _keep,
    List<PendingTrip>? unanswered,
    int? askVersion,
    Object? restSince = _keep,
  }) => TripState(
    loaded: loaded ?? this.loaded,
    home: identical(home, _keep) ? this.home : home as HomeZone?,
    autoEnabled: autoEnabled ?? this.autoEnabled,
    simulation: simulation ?? this.simulation,
    lastMotorcycleId: identical(lastMotorcycleId, _keep) ? this.lastMotorcycleId : lastMotorcycleId as String?,
    phase: phase ?? this.phase,
    recordingSource: identical(recordingSource, _keep) ? this.recordingSource : recordingSource as String?,
    startedAt: identical(startedAt, _keep) ? this.startedAt : startedAt as DateTime?,
    distanceMeters: distanceMeters ?? this.distanceMeters,
    speedKmh: speedKmh ?? this.speedKmh,
    access: identical(access, _keep) ? this.access : access as LocationAccess?,
    notice: identical(notice, _keep) ? this.notice : notice as String?,
    unanswered: unanswered ?? this.unanswered,
    askVersion: askVersion ?? this.askVersion,
    restSince: identical(restSince, _keep) ? this.restSince : restSince as DateTime?,
  );
}

/// Where trip data of a signed-in user lives on this phone.
final tripStorageFactoryProvider = Provider<TripStorage Function(String userId)>((ref) => FileTripStorage.new);
final deviceLocationProvider = Provider<LocationSource>((ref) => DeviceLocationSource());
final deviceMotionProvider = Provider<MotionSource>((ref) => DeviceMotionSource());
final batteryLevelProvider = Provider<Future<int?> Function()>((ref) => deviceBatteryLevel);

/// Under this battery level riding readings are less precise and less frequent.
const lowBatteryPercent = 20;

/// One ride from home and back. Stops over [segmentSplitAfter] split it into segments
/// (separate trips sharing [id]) that are asked about together at the end.
class _Journey {
  _Journey({required this.id, required this.source, required this.startedAt, this.doneMeters = 0, this.restSince, this.restAnchor});

  final String id;
  final String source;
  final DateTime startedAt;

  /// Distance of the segments already closed.
  int doneMeters;

  /// Set while resting: when and where the bike stopped.
  DateTime? restSince;
  GeoFix? restAnchor;

  Map<String, dynamic> toJson() => {
    'id': id,
    'source': source,
    'startedAt': startedAt.toIso8601String(),
    'doneMeters': doneMeters,
    if (restSince != null) 'restSince': restSince!.toIso8601String(),
    if (restAnchor != null) 'restAnchor': restAnchor!.toJson(),
  };

  static _Journey? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      final anchor = json['restAnchor'];
      return _Journey(
        id: json['id'] as String,
        source: json['source'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String),
        doneMeters: (json['doneMeters'] as num?)?.toInt() ?? 0,
        restSince: json['restSince'] == null ? null : DateTime.parse(json['restSince'] as String),
        restAnchor: anchor is Map ? GeoFix.fromJson(Map<String, dynamic>.from(anchor)) : null,
      );
    } catch (_) {
      return null;
    }
  }
}

final tripControllerProvider = NotifierProvider<TripController, TripState>(TripController.new);

/// Runs trip recording for the signed-in user: watches the home circle, records,
/// keeps the route on the phone, and uploads only the summary.
class TripController extends Notifier<TripState> {
  TripStorage? _storage;
  StreamSubscription<GeoFix>? _sub;
  TrackingMode? _subMode;
  bool _subLowBattery = false;
  bool _lowBattery = false;
  StreamSubscription<Motion>? _motionSub;
  Motion _motion = Motion.unknown;
  Timer? _ticker;
  int _ticks = 0;
  GeofenceWatcher? _fence;
  _Journey? _journey;

  /// The segment being recorded; null while resting after the segment was closed.
  TripRecorder? _rec;
  final _still = StillDetector();

  /// The latest reading and when it arrived, to tell time while readings pause
  /// (no new readings come while the bike stands still).
  GeoFix? _lastFix;
  DateTime? _lastFixArrived;
  SimulatedLocationSource? _sim;
  int _unsaved = 0;

  /// Readings seen while watching, so the part of the ride before leaving the circle still counts.
  final List<GeoFix> _recent = [];

  @override
  TripState build() {
    final userId = ref.watch(authProvider.select((s) => s.whenOrNull(data: (u) => u?.id)));
    ref.onDispose(_cancel);
    if (userId == null) return const TripState();
    _storage = ref.read(tripStorageFactoryProvider)(userId);
    Future.microtask(_load);
    return const TripState();
  }

  void _set(TripState next) {
    if (ref.mounted) state = next;
  }

  Future<void> _load() async {
    final storage = _storage;
    if (storage == null) return;
    final settings = await storage.read('settings');
    final map = settings is Map ? settings : const {};
    final home = HomeZone.fromJson(map['home']);
    _fence = home == null ? null : GeofenceWatcher(home);
    await purgeOldRoutes();
    final rec = _rec = TripRecorder.fromJson(await storage.read('active'));
    var journey = _Journey.fromJson(await storage.read('journey'));
    if (journey == null && rec != null) {
      journey = _Journey(id: rec.journeyId, source: rec.source, startedAt: rec.startedAt);
    }
    // A journey with nothing recording must be resting; anything else is left over.
    if (journey != null && rec == null && journey.restSince == null) journey = null;
    _journey = journey;
    _set(state.copyWith(
      loaded: true,
      home: home,
      autoEnabled: map['autoEnabled'] == true && home != null,
      simulation: map['simulation'] == true,
      lastMotorcycleId: map['lastMotorcycleId'] as String?,
    ));
    if (journey != null) {
      // The app was closed mid-trip: carry on where it stopped.
      _fence?.assume(inside: false);
      _set(state.copyWith(
        phase: journey.restSince == null ? TripPhase.recording : TripPhase.resting,
        recordingSource: journey.source,
        startedAt: journey.startedAt,
        restSince: journey.restSince,
        distanceMeters: _journeyMeters,
      ));
    }
    await refreshUnanswered();
    if (state.autoEnabled || journey != null) {
      final access = await _source.requestAccess();
      _set(state.copyWith(access: access));
      if (_usable(access)) _watch();
    }
  }

  Future<void> _saveSettings() async => _storage?.write('settings', {
    'home': state.home?.toJson(),
    'autoEnabled': state.autoEnabled,
    'simulation': state.simulation,
    'lastMotorcycleId': state.lastMotorcycleId,
  });

  LocationSource get _source =>
      state.simulation ? (_sim ??= SimulatedLocationSource(() => state.home)) : ref.read(deviceLocationProvider);

  MotionSource get _motionSource => state.simulation ? const NoMotionSource() : ref.read(deviceMotionProvider);

  static bool _usable(LocationAccess access) => access == LocationAccess.always || access == LocationAccess.whileInUse;

  static String _accessMessage(LocationAccess access) => switch (access) {
    LocationAccess.serviceOff => 'Lokasi di HP sedang mati. Nyalakan lokasi lalu coba lagi.',
    LocationAccess.deniedForever => 'Izin lokasi ditolak permanen. Buka pengaturan aplikasi untuk mengizinkan.',
    _ => 'Izin lokasi ditolak. Perjalanan tidak bisa direkam.',
  };

  Future<GeoFix?> currentLocation() async {
    final access = await _source.requestAccess();
    _set(state.copyWith(access: access));
    if (!_usable(access)) {
      _set(state.copyWith(notice: _accessMessage(access)));
      return null;
    }
    return _source.current();
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  Future<void> saveHome(HomeZone home, {required bool autoEnabled}) async {
    _fence = GeofenceWatcher(home);
    if (_journey != null) _fence!.assume(inside: false);
    _set(state.copyWith(home: home, notice: null));
    await _saveSettings();
    await setAuto(autoEnabled);
  }

  Future<void> setAuto(bool enabled) async {
    if (enabled && state.home == null) return;
    if (enabled) {
      final access = await _source.requestAccess();
      _set(state.copyWith(access: access));
      if (!_usable(access)) {
        _set(state.copyWith(autoEnabled: false, notice: _accessMessage(access)));
        await _saveSettings();
        _watch();
        return;
      }
      // Optional: without it, rest mode notices moving on from location alone.
      await _motionSource.requestAccess();
    }
    _set(state.copyWith(autoEnabled: enabled, notice: null));
    await _saveSettings();
    _watch();
  }

  Future<void> setSimulation(bool enabled) async {
    if (state.recording) return;
    _cancel();
    _sim = null;
    _fence = state.home == null ? null : GeofenceWatcher(state.home!);
    _set(state.copyWith(simulation: enabled, notice: null));
    await _saveSettings();
    if (state.autoEnabled) await setAuto(true);
  }

  void clearNotice() => _set(state.copyWith(notice: null));

  // ---------------------------------------------------------------------------
  // Recording
  // ---------------------------------------------------------------------------

  /// Listens to GPS when something needs it: a ride, or automatic mode with a home point.
  /// How precise the readings are follows the ride: sparse while waiting at home, precise
  /// while riding, rough network readings while resting.
  void _watch() {
    final journey = _journey;
    final wanted = journey != null || (state.autoEnabled && state.home != null);
    if (!wanted) {
      _cancel();
      _set(state.copyWith(phase: TripPhase.off));
      return;
    }
    final mode = journey == null
        ? TrackingMode.monitor
        : journey.restSince == null
            ? TrackingMode.record
            : TrackingMode.rest;
    _set(state.copyWith(
      phase: switch (mode) {
        TrackingMode.monitor => TripPhase.monitoring,
        TrackingMode.record => TripPhase.recording,
        TrackingMode.rest => TripPhase.resting,
      },
    ));
    _followRide(journey != null);
    final sameBattery = mode != TrackingMode.record || _subLowBattery == _lowBattery;
    if (_sub != null && _subMode == mode && sameBattery) return;
    _sub?.cancel();
    _subMode = mode;
    _subLowBattery = _lowBattery;
    _sub = _source.watch(mode, lowBattery: _lowBattery).listen(
      _onFix,
      onError: (Object _) => _set(state.copyWith(notice: 'Sinyal GPS bermasalah. Rekaman dilanjutkan saat sinyal kembali.')),
      onDone: () {
        _sub = null;
        _subMode = null;
      },
    );
  }

  /// During a ride: the motion sensor, and a clock for stops (no readings arrive while still).
  void _followRide(bool riding) {
    if (!riding) {
      _motionSub?.cancel();
      _motionSub = null;
      _motion = Motion.unknown;
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _motionSub ??= _motionSource.watch().listen(_onMotion, onError: (Object _) {});
    _ticker ??= Timer.periodic(const Duration(seconds: 30), (_) => _onTick());
  }

  void _cancel() {
    _sub?.cancel();
    _sub = null;
    _subMode = null;
    _followRide(false);
  }

  /// Time on the readings' clock: the latest reading's time plus what passed since it arrived.
  DateTime _now() {
    final fix = _lastFix, arrived = _lastFixArrived;
    if (fix == null || arrived == null) return DateTime.now();
    return fix.time.add(DateTime.now().difference(arrived));
  }

  int get _journeyMeters => (_journey?.doneMeters ?? 0) + (_rec?.distance.round() ?? 0);

  void _onTick() {
    _ticks += 1;
    _checkStop(_now());
    if (_ticks % 10 == 0) _checkBattery();
  }

  void _onMotion(Motion motion) {
    _motion = motion;
    // The sensor feels the ride start before location moves far enough to tell.
    if (motion == Motion.vehicle && _journey?.restSince != null) _resume(_now());
  }

  Future<void> _checkBattery() async {
    final level = await ref.read(batteryLevelProvider)();
    final low = level != null && level < lowBatteryPercent;
    if (low == _lowBattery) return;
    _lowBattery = low;
    if (_journey != null) _watch();
  }

  void _onFix(GeoFix fix) {
    _lastFix = fix;
    _lastFixArrived = DateTime.now();
    final event = _fence?.update(fix);
    final journey = _journey;
    if (journey == null) {
      _recent
        ..add(fix)
        ..removeWhere((f) => fix.time.difference(f.time) > const Duration(minutes: 3));
      if (state.autoEnabled && event == ZoneEvent.left) {
        // No confirmation: leaving the circle starts the recording.
        final seed = movingTail(_recent);
        _begin('auto', seed.first.time, seed: seed);
      }
      return;
    }
    if (journey.restSince != null) {
      final anchor = journey.restAnchor;
      if (event == ZoneEvent.entered) {
        _resume(fix.time);
        finish(at: fix.time);
      } else if (_motion != Motion.onFoot && (anchor == null || movedAwayFrom(anchor, fix))) {
        _resume(fix.time);
        _record(fix);
      } else {
        _checkStop(fix.time);
      }
      return;
    }
    _record(fix);
    if (event == ZoneEvent.entered) {
      finish(at: fix.time);
    } else {
      _checkStop(fix.time);
    }
  }

  /// Adds a riding reading. Walking (parked, phone in pocket) is not the bike moving.
  void _record(GeoFix fix) {
    final rec = _rec;
    if (rec == null) return;
    final walking = _motion == Motion.onFoot;
    _still.update(fix, walking: walking);
    if (!walking && rec.add(fix)) {
      _unsaved += 1;
      if (_unsaved >= 10) _persistActive();
    }
    _set(state.copyWith(distanceMeters: _journeyMeters, speedKmh: walking ? 0 : rec.currentSpeedKmh));
  }

  /// Still for 5 minutes → rest mode; resting over 30 minutes → the segment is closed.
  void _checkStop(DateTime now) {
    final journey = _journey;
    if (journey == null) return;
    final since = journey.restSince;
    if (since == null) {
      if (_rec != null && _still.isStill(now)) _rest();
    } else if (_rec != null && now.difference(since) >= segmentSplitAfter) {
      _closeSegment();
    }
  }

  void _rest() {
    final journey = _journey;
    if (journey == null) return;
    journey
      ..restSince = _still.since
      ..restAnchor = _still.anchor ?? _rec?.last;
    _persistActive();
    _set(state.copyWith(restSince: journey.restSince, speedKmh: 0));
    _watch();
  }

  /// The bike moves again at [at]: the stop is left out of the riding time.
  void _resume(DateTime at) {
    final journey = _journey;
    final since = journey?.restSince;
    if (journey == null || since == null) return;
    final anchor = journey.restAnchor;
    journey
      ..restSince = null
      ..restAnchor = null;
    _still.reset();
    final rec = _rec;
    if (rec != null) {
      rec.addRest(at.difference(since));
    } else {
      // The stop closed the segment: the ride goes on as the next segment, from where it stopped.
      final next = TripRecorder(clientTripId: _newTripId(), source: journey.source, startedAt: at, journeyId: journey.id);
      if (anchor != null) next.add(anchor);
      _rec = next;
    }
    _persistActive();
    _set(state.copyWith(restSince: null));
    _watch();
  }

  /// A stop over 30 minutes ends the segment where the bike stopped; the ride continues later.
  Future<void> _closeSegment() async {
    final journey = _journey, rec = _rec, since = _journey?.restSince;
    if (journey == null || rec == null || since == null) return;
    _rec = null;
    await _storage?.remove('active');
    final summary = rec.finish(since);
    if (summary != null) journey.doneMeters += summary.distanceMeters;
    _persistActive();
    if (summary != null) await _keepTrip(summary, rec.points, ask: false);
  }

  void _begin(String source, DateTime startedAt, {List<GeoFix> seed = const []}) {
    final id = _newTripId();
    final journey = _journey = _Journey(id: id, source: source, startedAt: startedAt);
    final rec = TripRecorder(clientTripId: id, source: source, startedAt: startedAt, journeyId: journey.id);
    _still.reset();
    for (final fix in seed) {
      rec.add(fix);
      _still.update(fix);
    }
    _rec = rec;
    _recent.clear();
    _persistActive();
    _set(state.copyWith(
      phase: TripPhase.recording,
      recordingSource: source,
      startedAt: startedAt,
      restSince: null,
      distanceMeters: rec.distance.round(),
      speedKmh: 0,
      notice: null,
    ));
    _watch();
    _checkBattery();
  }

  /// "Mulai perjalanan": the fallback when automatic mode is off or not allowed.
  Future<void> startManual() async {
    if (_journey != null) return;
    final access = await _source.requestAccess();
    _set(state.copyWith(access: access));
    if (!_usable(access)) {
      _set(state.copyWith(notice: _accessMessage(access)));
      return;
    }
    await _motionSource.requestAccess();
    _begin('manual', DateTime.now());
  }

  /// "Selesai", or coming back into the home circle: ends the ride and asks once for all its segments.
  Future<void> finish({DateTime? at}) async {
    final journey = _journey;
    if (journey == null) return;
    final rec = _rec;
    // Ended during a stop: the ride ended where the bike stopped.
    final end = journey.restSince ?? at ?? DateTime.now();
    _journey = null;
    _rec = null;
    _unsaved = 0;
    _still.reset();
    await _storage?.remove('active');
    await _storage?.remove('journey');
    final summary = rec?.finish(end);
    _set(state.copyWith(recordingSource: null, startedAt: null, restSince: null, distanceMeters: 0, speedKmh: 0));
    _watch();
    if (summary != null) {
      await _keepTrip(summary, rec!.points, ask: true);
    } else if (journey.doneMeters > 0) {
      _set(state.copyWith(askVersion: state.askVersion + 1));
    } else {
      _set(state.copyWith(notice: 'Perjalanan terlalu pendek, tidak disimpan.'));
    }
  }

  /// Keeps the route on the phone and queues the summary for upload.
  Future<void> _keepTrip(TripSummary summary, List<GeoFix> points, {required bool ask}) async {
    await _storage?.write('route_${summary.clientTripId}', points.map((p) => p.toJson()).toList());
    await _queue({'summary': summary.toJson()});
    _set(state.copyWith(
      unanswered: [PendingTrip.fromSummary(summary), ...state.unanswered],
      askVersion: ask ? state.askVersion + 1 : null,
    ));
    await _flush();
  }

  void _persistActive() {
    _unsaved = 0;
    final journey = _journey, rec = _rec;
    if (journey != null) _storage?.write('journey', journey.toJson());
    if (rec != null) _storage?.write('active', rec.toJson());
  }

  static final _random = math.Random.secure();
  static String _newTripId() =>
      'trip-${DateTime.now().millisecondsSinceEpoch}-${List.generate(8, (_) => _random.nextInt(36).toRadixString(36)).join()}';

  // ---------------------------------------------------------------------------
  // Upload and "Tadi pakai motor apa?"
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> _outbox() async {
    final raw = await _storage?.read('outbox');
    return raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }

  Future<void> _queue(Map<String, dynamic> item) async => _storage?.write('outbox', [...await _outbox(), item]);

  /// Uploads summaries saved while offline. Stops at the first network failure and keeps the rest.
  Future<void> _flush() async {
    final storage = _storage;
    if (storage == null) return;
    final repo = ref.read(motorRepositoryProvider);
    final items = await _outbox();
    final left = <Map<String, dynamic>>[];
    var failed = false;
    for (final item in items) {
      if (failed) {
        left.add(item);
        continue;
      }
      try {
        final summary = Map<String, dynamic>.from(item['summary'] as Map);
        final record = await repo.createTrip({
          ...summary,
          if (item['motorcycleId'] != null) 'motorcycleId': item['motorcycleId'],
          if (item['notMine'] == true) 'notMine': true,
        });
        _set(state.copyWith(
          unanswered: [
            for (final p in state.unanswered)
              if (p.clientTripId != record.clientTripId) p else if (record.status == 'unassigned') PendingTrip.fromRecord(record),
          ],
        ));
        if (item['motorcycleId'] != null) ref.invalidate(motorcyclesProvider);
      } catch (_) {
        failed = true;
        left.add(item);
      }
    }
    if (left.length != items.length) await storage.write('outbox', left);
  }

  /// Trips the server still holds as "belum dipilih", plus ones waiting to be uploaded.
  Future<void> refreshUnanswered() async {
    await _flush();
    final local = [
      for (final item in await _outbox())
        if (item['motorcycleId'] == null && item['notMine'] != true)
          PendingTrip.fromSummary(TripSummary.fromJson(Map<String, dynamic>.from(item['summary'] as Map))),
    ];
    try {
      final server = await ref.read(motorRepositoryProvider).trips(status: 'unassigned');
      _set(state.copyWith(unanswered: [...local, ...server.map(PendingTrip.fromRecord)]));
    } catch (_) {
      _set(state.copyWith(unanswered: [...local, ...state.unanswered.where((p) => p.serverId != null)]));
    }
  }

  /// [motorcycleId] null = "Bukan motor saya". Applies to every segment of the same ride.
  Future<void> answer(PendingTrip trip, String? motorcycleId) async {
    final ride = [trip, ...state.unanswered.where((p) => p.clientTripId != trip.clientTripId && p.sameJourney(trip))];
    final ids = {for (final p in ride) p.clientTripId};
    for (final p in ride) {
      if (p.serverId case final id?) await ref.read(motorRepositoryProvider).assignTrip(id, motorcycleId);
    }
    if (ride.any((p) => p.serverId == null)) {
      final items = await _outbox();
      for (final item in items) {
        final summary = item['summary'];
        if (summary is Map && ids.contains(summary['clientTripId'])) {
          if (motorcycleId == null) {
            item['notMine'] = true;
          } else {
            item['motorcycleId'] = motorcycleId;
          }
        }
      }
      await _storage?.write('outbox', items);
    }
    _set(state.copyWith(
      unanswered: state.unanswered.where((p) => !ids.contains(p.clientTripId)).toList(),
      lastMotorcycleId: motorcycleId ?? state.lastMotorcycleId,
    ));
    await _saveSettings();
    if (ride.any((p) => p.serverId == null)) await _flush();
    if (motorcycleId != null) ref.invalidate(motorcyclesProvider);
  }

  /// Deletes a trip and its route on this phone.
  Future<({bool reverted, int kmRemoved})> delete(TripRecord trip) async {
    final result = await ref.read(motorRepositoryProvider).deleteTrip(trip.id);
    await _storage?.remove('route_${trip.clientTripId}');
    _set(state.copyWith(unanswered: state.unanswered.where((p) => p.clientTripId != trip.clientTripId).toList()));
    if (result.reverted) ref.invalidate(motorcyclesProvider);
    return result;
  }

  /// Deletes routes older than [routeRetention]; runs each time the app (re)loads trip data.
  Future<int> purgeOldRoutes([DateTime? now]) async {
    final storage = _storage;
    if (storage == null) return 0;
    var removed = 0;
    for (final key in await storage.keys()) {
      if (!key.startsWith('route_')) continue;
      if (routeExpired(await storage.read(key), now ?? DateTime.now())) {
        await storage.remove(key);
        removed += 1;
      }
    }
    return removed;
  }

  /// The route kept on this phone, or empty when the trip was recorded elsewhere.
  Future<List<GeoFix>> route(String clientTripId) async {
    final raw = await _storage?.read('route_$clientTripId');
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((e) => GeoFix.fromJson(Map<String, dynamic>.from(e))).toList();
  }
}
