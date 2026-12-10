import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:motor_intelligence_mobile/data/api_client.dart';
import 'package:motor_intelligence_mobile/data/auth_repository.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/data/motor_repository.dart';
import 'package:motor_intelligence_mobile/data/token_store.dart';
import 'package:motor_intelligence_mobile/providers/app_providers.dart';
import 'package:motor_intelligence_mobile/trip/location_source.dart';
import 'package:motor_intelligence_mobile/trip/trip_controller.dart';
import 'package:motor_intelligence_mobile/trip/trip_engine.dart';
import 'package:motor_intelligence_mobile/trip/trip_models.dart';
import 'package:motor_intelligence_mobile/trip/trip_storage.dart';
import 'package:motor_intelligence_mobile/ui/trip_screens.dart';

const home = HomeZone(lat: -6.2, lng: 106.8, radiusMeters: 300);
final t0 = DateTime(2026, 12, 6, 8);

GeoFix at(double north, double east, int second, {double accuracy = 8}) => GeoFix(
  lat: home.lat + north / 111320,
  lng: home.lng + east / 110700,
  time: t0.add(Duration(seconds: second)),
  accuracy: accuracy,
);

class _NoTokens implements TokenStore {
  @override
  Future<String?> readAccessToken() async => null;
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {}
  @override
  Future<void> clear() async {}
}

class _SignedIn extends AuthRepository {
  _SignedIn() : super(ApiClient(tokenStore: _NoTokens()), _NoTokens());
  @override
  Future<UserProfile?> restoreSession() async => const UserProfile(id: 'user-1', email: 'rider@example.test');
}

/// Server stand-in for trips: keeps what was uploaded and answered.
class _FakeRepo extends MotorRepository {
  _FakeRepo() : super(ApiClient(tokenStore: _NoTokens()));
  final uploaded = <Map<String, dynamic>>[];
  final answers = <String, String?>{};
  bool offline = false;

  TripRecord _record(Map<String, dynamic> s, String status) => TripRecord.fromJson({
    ...s,
    'id': 'srv-${s['clientTripId']}',
    'status': status,
    'durationSeconds': DateTime.parse(s['endedAt'] as String).difference(DateTime.parse(s['startedAt'] as String)).inSeconds,
    'avgSpeedKmh': 30,
  });

  @override
  Future<TripRecord> createTrip(Map<String, dynamic> summary) async {
    if (offline) throw const ApiException('offline');
    uploaded.add(summary);
    final status = summary['motorcycleId'] != null ? 'assigned' : summary['notMine'] == true ? 'not_mine' : 'unassigned';
    return _record(summary, status);
  }

  @override
  Future<List<TripRecord>> trips({String? motorcycleId, String? status}) async => [
    for (final s in uploaded)
      if (s['motorcycleId'] == null && s['notMine'] != true && !answers.containsKey('srv-${s['clientTripId']}')) _record(s, 'unassigned'),
  ];

  @override
  Future<TripRecord> assignTrip(String id, String? motorcycleId) async {
    answers[id] = motorcycleId;
    return _record(uploaded.firstWhere((s) => 'srv-${s['clientTripId']}' == id), motorcycleId == null ? 'not_mine' : 'assigned');
  }

  RidingPattern pattern = RidingPattern.fromJson(const {});
  final updates = <String, Map<String, dynamic>>{};

  @override
  Future<RidingPattern> ridingPattern(String motorcycleId) async => pattern;

  @override
  Future<Motorcycle> updateMotorcycle(String id, Map<String, dynamic> values) async {
    updates[id] = values;
    pattern = RidingPattern.fromJson({...patternJson, 'suggestHeavyTraffic': false, 'usageProfile': values['usageProfile']});
    return const Motorcycle(id: 'm-1', brand: 'Honda', model: 'BeAT', odometerKm: 1000);
  }

  Map<String, dynamic> patternJson = const {};

  @override
  Future<List<Motorcycle>> motorcycles() async => const [
    Motorcycle(id: 'm-1', brand: 'Honda', model: 'BeAT', odometerKm: 1000),
    Motorcycle(id: 'm-2', brand: 'Yamaha', model: 'NMAX', odometerKm: 5000),
  ];
}

/// Feeds readings on demand and remembers how they were asked for.
class _ManualSource implements LocationSource {
  final _controller = StreamController<GeoFix>.broadcast();
  final watched = <(TrackingMode, bool)>[];

  void emit(GeoFix fix) => _controller.add(fix);

  @override
  Future<LocationAccess> requestAccess() async => LocationAccess.always;
  @override
  Future<GeoFix?> current() async => null;
  @override
  Stream<GeoFix> watch(TrackingMode mode, {bool lowBattery = false}) {
    watched.add((mode, lowBattery));
    return _controller.stream;
  }
}

class _ManualMotion implements MotionSource {
  final _controller = StreamController<Motion>.broadcast();

  void emit(Motion motion) => _controller.add(motion);

  @override
  Future<bool> requestAccess() async => true;
  @override
  Stream<Motion> watch() => _controller.stream;
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('GPS filter and trip summary', () {
    test('drops inaccurate readings and jumps, ignores standing-still drift', () {
      final rec = TripRecorder(clientTripId: 'trip-test-0001', source: 'manual', startedAt: t0);
      expect(rec.add(at(0, 0, 0)), isTrue);
      expect(rec.add(at(3, 2, 3)), isTrue); // drift within accuracy
      expect(rec.distance, 0);
      expect(rec.add(at(100, 0, 6, accuracy: 80)), isFalse); // inaccurate
      expect(rec.add(at(5000, 0, 9)), isFalse); // 5 km in 9 s: jump
      expect(rec.add(at(25, 0, 9)), isTrue);
      expect(rec.distance, closeTo(25, 1));
      expect(rec.dropped, 2);
    });

    test('flags speeds over 150 km/h held for 30 seconds or more', () {
      final rec = TripRecorder(clientTripId: 'trip-test-0002', source: 'manual', startedAt: t0);
      // 50 m/s = 180 km/h for 36 s.
      for (var i = 0; i <= 12; i++) {
        rec.add(at(i * 150.0, 0, i * 3));
      }
      final summary = rec.finish(t0.add(const Duration(seconds: 40)))!;
      expect(summary.flagged, isTrue);
      expect(summary.flagReason, contains('150 km/j'));

      final calm = TripRecorder(clientTripId: 'trip-test-0003', source: 'manual', startedAt: t0);
      for (var i = 0; i <= 12; i++) {
        calm.add(at(i * 25.0, 0, i * 3));
      }
      expect(calm.finish(t0.add(const Duration(seconds: 40)))!.flagged, isFalse);
    });

    test('too short to be a trip', () {
      final rec = TripRecorder(clientTripId: 'trip-test-0004', source: 'auto', startedAt: t0);
      rec.add(at(0, 0, 0));
      rec.add(at(150, 0, 30));
      expect(rec.finish(t0.add(const Duration(seconds: 30))), isNull);
    });

    test('leaving the parking spot is where the ride starts', () {
      final fixes = [at(0, 0, 0), at(2, 0, 15), at(1, 1, 30), at(60, 0, 45), at(200, 0, 60)];
      expect(movingTail(fixes).first.time, t0.add(const Duration(seconds: 30)));
    });
  });

  test('routes on the phone expire 30 days after the trip', () {
    final now = DateTime(2026, 12, 7);
    List<Map<String, dynamic>> endingAt(DateTime t) => [GeoFix(lat: 0, lng: 0, time: t).toJson()];
    expect(routeExpired(endingAt(now.subtract(const Duration(days: 29))), now), isFalse);
    expect(routeExpired(endingAt(now.subtract(const Duration(days: 31))), now), isTrue);
    expect(routeExpired(const [], now), isTrue);
  });

  group('stops', () {
    test('standing still for 5 minutes is a stop; walking around does not move the bike', () {
      final still = StillDetector();
      still.update(at(1000, 0, 0));
      still.update(at(1010, 5, 120));
      expect(still.isStill(t0.add(const Duration(minutes: 4))), isFalse);
      expect(still.isStill(t0.add(const Duration(minutes: 5))), isTrue);
      // Walking 200 m to a shop keeps the stop where the bike is.
      still.update(at(1200, 0, 200), walking: true);
      expect(still.since, t0);
      // Riding off moves it.
      still.update(at(1300, 0, 400));
      expect(still.since, t0.add(const Duration(seconds: 400)));
    });

    test('rest time is left out of the average speed', () {
      final rec = TripRecorder(clientTripId: 'trip-test-0010', source: 'manual', startedAt: t0);
      for (var i = 0; i <= 40; i++) {
        rec.add(at(i * 25.0, 0, i * 3)); // 1 km in 2 minutes = 30 km/h
      }
      rec.addRest(const Duration(minutes: 10));
      final summary = rec.finish(t0.add(const Duration(minutes: 12)))!;
      expect(summary.restSeconds, 600);
      expect(summary.avgSpeedKmh, closeTo(30, 0.5));
      expect(summary.toJson()['journeyId'], 'trip-test-0010');
    });
  });

  group('traffic and slopes', () {
    test('a red light is a short stop; a warung stop is "singgah", not traffic', () {
      // 1 km at 30 km/h, a 40 s red light, 1 km, a 4-minute shop stop, 1 km.
      final points = <GeoFix>[];
      var second = 0, north = 1000.0;
      void ride(int meters) {
        for (var m = 0; m < meters; m += 25) {
          north += 25;
          second += 3;
          points.add(at(north, 0, second));
        }
      }

      points.add(at(north, 0, 0));
      ride(1000);
      second += 40;
      ride(1000);
      second += 240;
      ride(1000);
      final road = analyzeRoad(points, from: t0, to: t0.add(Duration(seconds: second)))!;
      expect(road.stopCount, 1);
      expect(road.slowSeconds, inInclusiveRange(40, 46));
      expect(road.stopoverSeconds, inInclusiveRange(240, 246));
      expect(road.uphillMeters, isNull); // no heights in these readings
    });

    test('rest-mode time is not counted again as a roadside stop', () {
      final points = [at(1000, 0, 0), at(1025, 0, 3), at(1050, 0, 603), at(1075, 0, 606)];
      final road = analyzeRoad(points, from: t0, to: t0.add(const Duration(seconds: 606)), restSeconds: 590)!;
      expect(road.stopoverSeconds, inInclusiveRange(0, 10));
    });

    test('the sample route reads its hill and its red light', () {
      final route = simulatedRoute(home, t0);
      final rec = TripRecorder(clientTripId: 'trip-test-0011', source: 'auto', startedAt: route.first.time);
      route.forEach(rec.add);
      rec.addRest(const Duration(minutes: 6));
      final summary = rec.finish(route.last.time)!;
      final road = summary.road!;
      expect(road.stopCount, greaterThanOrEqualTo(1));
      expect(road.uphillMeters, closeTo(900, 150));
      expect(road.downhillMeters, closeTo(900, 150));
      expect(road.climbMeters, closeTo(54, 10));
      // Sent to the server as plain numbers, and read back the same.
      final json = summary.toJson();
      expect(json['slowSeconds'], isA<int>());
      expect(TripSummary.fromJson(json).road!.uphillMeters, road.uphillMeters);
    });
  });

  group('home circle', () {
    test('edge drift does not start a trip; leaving and coming back are each detected once', () {
      final fence = GeofenceWatcher(home);
      final events = <ZoneEvent>[];
      void feed(GeoFix f) {
        final e = fence.update(f);
        if (e != null) events.add(e);
      }

      feed(at(0, 0, 0));
      feed(at(310, 0, 3)); // just over the edge, within accuracy: drift
      feed(at(290, 0, 6));
      feed(at(315, 0, 9));
      expect(events, isEmpty);
      final route = simulatedRoute(home, t0);
      for (final f in route) {
        feed(f);
      }
      expect(events, [ZoneEvent.left, ZoneEvent.entered]);
    });

    test('the sample route measures about 3.6 km and drops its GPS jump', () {
      final route = simulatedRoute(home, t0);
      final rec = TripRecorder(clientTripId: 'trip-test-0005', source: 'auto', startedAt: route.first.time);
      route.forEach(rec.add);
      expect(rec.dropped, 1);
      expect(rec.distance, closeTo(2 * (300 + 900) + 2 * 600, 30));
      expect(rec.maxSpeedKmh, lessThan(60));
    });
  });

  group('trip controller', () {
    late ProviderContainer container;
    late _FakeRepo repo;
    late _ManualSource source;
    late _ManualMotion motion;
    late MemoryTripStorage storage;
    int? battery;

    setUp(() async {
      repo = _FakeRepo();
      source = _ManualSource();
      motion = _ManualMotion();
      battery = 80;
      storage = MemoryTripStorage();
      await storage.write('settings', {'home': home.toJson(), 'autoEnabled': true, 'lastMotorcycleId': 'm-2'});
      container = ProviderContainer(overrides: [
        authRepositoryProvider.overrideWithValue(_SignedIn()),
        motorRepositoryProvider.overrideWithValue(repo),
        deviceLocationProvider.overrideWithValue(source),
        tripStorageFactoryProvider.overrideWithValue((_) => storage),
        deviceMotionProvider.overrideWithValue(motion),
        batteryLevelProvider.overrideWithValue(() async => battery),
      ]);
      container.listen(tripControllerProvider, (_, _) {});
      await container.read(authProvider.future);
      await pumpEventQueue();
    });

    tearDown(() => container.dispose());

    Future<void> ride(List<GeoFix> fixes) async {
      for (final f in fixes) {
        source.emit(f);
        await pumpEventQueue(times: 2);
      }
    }

    test('leaving the circle starts recording without asking; coming back ends it and asks', () async {
      expect(container.read(tripControllerProvider).phase, TripPhase.monitoring);
      final route = simulatedRoute(home, DateTime.now().subtract(const Duration(hours: 1)));
      final exitIndex = route.indexWhere((f) => home.distanceTo(f) > 400);
      await ride(route.sublist(0, exitIndex + 3));
      final recording = container.read(tripControllerProvider);
      expect(recording.phase, TripPhase.recording);
      expect(recording.recordingSource, 'auto');
      expect(await storage.read('active'), isNotNull);

      await ride(route.sublist(exitIndex + 3));
      final done = container.read(tripControllerProvider);
      expect(done.phase, TripPhase.monitoring);
      expect(done.askVersion, 1);
      expect(done.unanswered, hasLength(1));
      expect(done.unanswered.single.serverId, isNotNull);
      expect(await storage.read('active'), isNull);

      // Only the summary went to the server; the route stayed on the phone.
      final sent = repo.uploaded.single;
      expect(sent.keys, isNot(contains('points')));
      expect(sent['distanceMeters'], greaterThan(3000));
      // The sample route's 6-minute coffee stop went into rest mode and is not riding time.
      expect(source.watched.map((w) => w.$1), contains(TrackingMode.rest));
      expect(sent['restSeconds'], greaterThanOrEqualTo(300));
      final route2 = await container.read(tripControllerProvider.notifier).route(sent['clientTripId'] as String);
      expect(route2.length, greaterThan(50));

      await container.read(tripControllerProvider.notifier).answer(done.unanswered.single, 'm-1');
      expect(repo.answers.values.single, 'm-1');
      expect(container.read(tripControllerProvider).unanswered, isEmpty);
      expect(container.read(tripControllerProvider).lastMotorcycleId, 'm-1');
    });

    test('old routes are deleted from the phone, recent ones kept', () async {
      final now = DateTime.now();
      await storage.write('route_trip-old-00000001', [GeoFix(lat: 0, lng: 0, time: now.subtract(const Duration(days: 40))).toJson()]);
      await storage.write('route_trip-new-00000001', [GeoFix(lat: 0, lng: 0, time: now.subtract(const Duration(days: 2))).toJson()]);
      expect(await container.read(tripControllerProvider.notifier).purgeOldRoutes(), 1);
      expect(await storage.read('route_trip-old-00000001'), isNull);
      expect(await storage.read('route_trip-new-00000001'), isNotNull);
      expect(await storage.read('settings'), isNotNull);
    });

    test('offline: the trip waits on the phone and the answer goes with the upload', () async {
      repo.offline = true;
      final controller = container.read(tripControllerProvider.notifier);
      await controller.startManual();
      final start = DateTime.now().subtract(const Duration(minutes: 10));
      // Manual trip outside the circle, 1 km north-east.
      for (var i = 0; i < 20; i++) {
        source.emit(GeoFix(lat: home.lat + (1000 + i * 25) / 111320, lng: home.lng + 0.005, time: start.add(Duration(seconds: i * 3))));
        await pumpEventQueue(times: 2);
      }
      await controller.finish();
      final pending = container.read(tripControllerProvider).unanswered.single;
      expect(pending.serverId, isNull);
      expect(repo.uploaded, isEmpty);

      repo.offline = false;
      await controller.answer(pending, null);
      expect(repo.uploaded.single['notMine'], isTrue);
      expect(await storage.read('outbox'), isEmpty);
    });

    /// A manual ride 1 km north of home, then [stopMinutes] standing still with a reading each minute.
    Future<DateTime> rideAndStop(DateTime start, int stopMinutes) async {
      await container.read(tripControllerProvider.notifier).startManual();
      for (var i = 0; i <= 40; i++) {
        source.emit(GeoFix(lat: home.lat + (1000 + i * 25) / 111320, lng: home.lng, time: start.add(Duration(seconds: i * 3))));
        await pumpEventQueue(times: 2);
      }
      final stoppedAt = start.add(const Duration(seconds: 120));
      for (var m = 1; m <= stopMinutes; m++) {
        source.emit(GeoFix(lat: home.lat + (2000 + (m.isEven ? 3 : -3)) / 111320, lng: home.lng, time: stoppedAt.add(Duration(minutes: m)), accuracy: 30));
        await pumpEventQueue(times: 2);
      }
      return stoppedAt.add(Duration(minutes: stopMinutes));
    }

    Future<DateTime> rideOn(DateTime from, {int steps = 20}) async {
      for (var i = 1; i <= steps; i++) {
        source.emit(GeoFix(lat: home.lat + (2000 + i * 25) / 111320, lng: home.lng, time: from.add(Duration(seconds: i * 3))));
        await pumpEventQueue(times: 2);
      }
      return from.add(Duration(seconds: steps * 3));
    }

    test('a 6-minute stop switches GPS to rest mode; riding on resumes and the stop is not riding time', () async {
      final controller = container.read(tripControllerProvider.notifier);
      final start = DateTime.now();
      final stopEnd = await rideAndStop(start, 6);
      final resting = container.read(tripControllerProvider);
      expect(resting.phase, TripPhase.resting);
      expect(resting.restSince, isNotNull);
      expect(source.watched.last, (TrackingMode.rest, false));
      expect((await storage.read('journey') as Map)['restSince'], isNotNull);

      final end = await rideOn(stopEnd);
      expect(container.read(tripControllerProvider).phase, TripPhase.recording);
      expect(source.watched.last.$1, TrackingMode.record);
      await controller.finish(at: end);

      final sent = repo.uploaded.single;
      expect(sent['distanceMeters'], closeTo(1500, 30));
      expect(sent['restSeconds'], greaterThanOrEqualTo(360));
      final summary = TripSummary.fromJson(sent);
      expect(summary.avgSpeedKmh, greaterThan(25)); // riding speed, not diluted by the stop
    });

    test('the motion sensor resumes a rest; walking is not counted as riding', () async {
      final start = DateTime.now();
      final stopEnd = await rideAndStop(start, 6);
      expect(container.read(tripControllerProvider).phase, TripPhase.resting);

      // Walking away from the bike with the phone: still resting, no distance.
      motion.emit(Motion.onFoot);
      await pumpEventQueue();
      source.emit(GeoFix(lat: home.lat + 2300 / 111320, lng: home.lng, time: stopEnd.add(const Duration(minutes: 1)), accuracy: 20));
      await pumpEventQueue(times: 2);
      expect(container.read(tripControllerProvider).phase, TripPhase.resting);

      motion.emit(Motion.vehicle);
      await pumpEventQueue(times: 2);
      expect(container.read(tripControllerProvider).phase, TripPhase.recording);

      // While riding, readings taken on foot do not add distance.
      final before = container.read(tripControllerProvider).distanceMeters;
      motion.emit(Motion.onFoot);
      await pumpEventQueue();
      await rideOn(stopEnd.add(const Duration(minutes: 2)), steps: 8);
      expect(container.read(tripControllerProvider).distanceMeters, before);
    });

    test('a stop over 30 minutes splits the ride; both segments are asked about once and answered together', () async {
      final controller = container.read(tripControllerProvider.notifier);
      final start = DateTime.now();
      final stopEnd = await rideAndStop(start, 31);
      var state = container.read(tripControllerProvider);
      expect(state.phase, TripPhase.resting);
      expect(repo.uploaded, hasLength(1)); // first segment closed and uploaded
      expect(state.askVersion, 0); // not asked yet: still away from home
      expect(state.distanceMeters, closeTo(1000, 30));

      final end = await rideOn(stopEnd);
      await controller.finish(at: end);
      state = container.read(tripControllerProvider);
      expect(state.askVersion, 1);
      expect(repo.uploaded, hasLength(2));
      final journeys = repo.uploaded.map((s) => s['journeyId']).toSet();
      expect(journeys, hasLength(1));
      expect(state.unanswered, hasLength(2));
      expect(rideCount(state.unanswered), 1);

      await controller.answer(state.unanswered.first, 'm-2');
      expect(repo.answers, hasLength(2));
      expect(repo.answers.values.toSet(), {'m-2'});
      expect(container.read(tripControllerProvider).unanswered, isEmpty);
    });

    test('battery under 20% lowers GPS accuracy while riding', () async {
      battery = 15;
      await container.read(tripControllerProvider.notifier).startManual();
      await pumpEventQueue(times: 4);
      expect(source.watched.last, (TrackingMode.record, true));
    });

    testWidgets('riding pattern suggests the heavy-use schedule and one tap applies it', (tester) async {
      repo.patternJson = {
        'days': 30,
        'trips': 12,
        'analyzedTrips': 12,
        'ridingSeconds': {'macet': 6000, 'padat': 2000, 'lancar': 2000},
        'macetShare': 0.6,
        'stopCount': 40,
        'suggestHeavyTraffic': true,
        'usageProfile': 'normal',
        'uphillMeters': 1200,
        'downhillMeters': 900,
        'climbMeters': 80,
        'slopeDistanceMeters': 60000,
      };
      repo.pattern = RidingPattern.fromJson(repo.patternJson);
      var changed = 0;
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: RidingPatternCard(motorcycleId: 'm-1', onProfileChanged: () => changed++))),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('60%'), findsOneWidget);
      expect(find.textContaining('60% waktu berkendaramu macet'), findsOneWidget);
      expect(find.textContaining('Tanjakan 1,2 km'), findsOneWidget);
      await tester.tap(find.text('Pakai jadwal pemakaian berat'));
      await tester.pumpAndSettle();
      expect(repo.updates['m-1'], {'usageProfile': 'heavy_traffic'});
      expect(changed, 1);
      expect(find.text('Pakai jadwal pemakaian berat'), findsNothing);
      expect(find.textContaining('Profil "Sering macet" aktif'), findsOneWidget);
    });

    testWidgets('"Tadi pakai motor apa?" preselects the motorcycle used last and offers "Bukan motor saya"', (tester) async {
      final trip = PendingTrip(clientTripId: 'trip-test-0009', serverId: 'srv-1', startedAt: t0, endedAt: t0.add(const Duration(minutes: 20)), distanceMeters: 7400);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: Scaffold(body: TripAnswerSheet(trip: trip))),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Tadi pakai motor apa?'), findsOneWidget);
      expect(find.text('Bukan motor saya'), findsOneWidget);
      final nmax = find.ancestor(of: find.text('Yamaha NMAX'), matching: find.byType(ListTile));
      expect(find.descendant(of: nmax, matching: find.byIcon(Icons.check_circle)), findsOneWidget);
      expect(find.text('Terakhir dipakai'), findsOneWidget);
      expect(find.textContaining('7,4 km'), findsOneWidget);
    });
  });
}

