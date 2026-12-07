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

  bool get recording => phase == TripPhase.recording;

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
  );
}

/// Where trip data of a signed-in user lives on this phone.
final tripStorageFactoryProvider = Provider<TripStorage Function(String userId)>((ref) => FileTripStorage.new);
final deviceLocationProvider = Provider<LocationSource>((ref) => DeviceLocationSource());

final tripControllerProvider = NotifierProvider<TripController, TripState>(TripController.new);

/// Runs trip recording for the signed-in user: watches the home circle, records,
/// keeps the route on the phone, and uploads only the summary.
class TripController extends Notifier<TripState> {
  TripStorage? _storage;
  StreamSubscription<GeoFix>? _sub;
  bool? _subRecording;
  GeofenceWatcher? _fence;
  TripRecorder? _rec;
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
    _rec = TripRecorder.fromJson(await storage.read('active'));
    _set(state.copyWith(
      loaded: true,
      home: home,
      autoEnabled: map['autoEnabled'] == true && home != null,
      simulation: map['simulation'] == true,
      lastMotorcycleId: map['lastMotorcycleId'] as String?,
    ));
    if (_rec case final rec?) {
      // The app was closed mid-trip: carry on where it stopped.
      _fence?.assume(inside: false);
      _set(state.copyWith(phase: TripPhase.recording, recordingSource: rec.source, startedAt: rec.startedAt, distanceMeters: rec.distance.round()));
    }
    await refreshUnanswered();
    if (state.autoEnabled || _rec != null) {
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
    if (_rec != null) _fence!.assume(inside: false);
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

  /// Listens to GPS when something needs it: a recording, or automatic mode with a home point.
  void _watch() {
    final recording = _rec != null;
    final wanted = recording || (state.autoEnabled && state.home != null);
    if (!wanted) {
      _cancel();
      _set(state.copyWith(phase: TripPhase.off));
      return;
    }
    _set(state.copyWith(phase: recording ? TripPhase.recording : TripPhase.monitoring));
    if (_sub != null && _subRecording == recording) return;
    _sub?.cancel();
    _subRecording = recording;
    _sub = _source.watch(recording: recording).listen(
      _onFix,
      onError: (Object _) => _set(state.copyWith(notice: 'Sinyal GPS bermasalah. Rekaman dilanjutkan saat sinyal kembali.')),
      onDone: () {
        _sub = null;
        _subRecording = null;
      },
    );
  }

  void _cancel() {
    _sub?.cancel();
    _sub = null;
    _subRecording = null;
  }

  void _onFix(GeoFix fix) {
    final event = _fence?.update(fix);
    final rec = _rec;
    if (rec == null) {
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
    if (rec.add(fix)) {
      _unsaved += 1;
      if (_unsaved >= 10) _persistActive();
    }
    _set(state.copyWith(distanceMeters: rec.distance.round(), speedKmh: rec.currentSpeedKmh));
    if (event == ZoneEvent.entered) finish(at: fix.time);
  }

  void _begin(String source, DateTime startedAt, {List<GeoFix> seed = const []}) {
    final rec = TripRecorder(clientTripId: _newTripId(), source: source, startedAt: startedAt);
    for (final fix in seed) {
      rec.add(fix);
    }
    _rec = rec;
    _recent.clear();
    _persistActive();
    _set(state.copyWith(phase: TripPhase.recording, recordingSource: source, startedAt: startedAt, distanceMeters: rec.distance.round(), speedKmh: 0, notice: null));
    _watch();
  }

  /// "Mulai perjalanan": the fallback when automatic mode is off or not allowed.
  Future<void> startManual() async {
    if (_rec != null) return;
    final access = await _source.requestAccess();
    _set(state.copyWith(access: access));
    if (!_usable(access)) {
      _set(state.copyWith(notice: _accessMessage(access)));
      return;
    }
    _begin('manual', DateTime.now());
  }

  /// "Selesai", or coming back into the home circle.
  Future<void> finish({DateTime? at}) async {
    final rec = _rec;
    if (rec == null) return;
    _rec = null;
    _unsaved = 0;
    await _storage?.remove('active');
    final summary = rec.finish(at ?? DateTime.now());
    _set(state.copyWith(recordingSource: null, startedAt: null, distanceMeters: 0, speedKmh: 0));
    _watch();
    if (summary == null) {
      _set(state.copyWith(notice: 'Perjalanan terlalu pendek, tidak disimpan.'));
      return;
    }
    await _storage?.write('route_${summary.clientTripId}', rec.points.map((p) => p.toJson()).toList());
    await _queue({'summary': summary.toJson()});
    _set(state.copyWith(
      unanswered: [PendingTrip.fromSummary(summary), ...state.unanswered],
      askVersion: state.askVersion + 1,
    ));
    await _flush();
  }

  void _persistActive() {
    _unsaved = 0;
    final rec = _rec;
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

  /// [motorcycleId] null = "Bukan motor saya".
  Future<void> answer(PendingTrip trip, String? motorcycleId) async {
    if (trip.serverId case final id?) {
      await ref.read(motorRepositoryProvider).assignTrip(id, motorcycleId);
    } else {
      final items = await _outbox();
      for (final item in items) {
        final summary = item['summary'];
        if (summary is Map && summary['clientTripId'] == trip.clientTripId) {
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
      unanswered: state.unanswered.where((p) => p.clientTripId != trip.clientTripId).toList(),
      lastMotorcycleId: motorcycleId ?? state.lastMotorcycleId,
    ));
    await _saveSettings();
    if (trip.serverId == null) await _flush();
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
