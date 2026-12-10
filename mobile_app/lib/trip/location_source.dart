import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_activity_recognition/flutter_activity_recognition.dart' as ar;
import 'package:geolocator/geolocator.dart';

import 'trip_engine.dart';

enum LocationAccess {
  /// Location turned off on the phone.
  serviceOff,
  denied,
  deniedForever,
  whileInUse,
  always,
}

/// What the readings are for, which sets how precise and how often they are.
enum TrackingMode {
  /// Waiting to leave the home circle: sparse, medium accuracy.
  monitor,

  /// Riding: precise readings every few metres.
  record,

  /// Stopped (rest mode): GPS chip off, rough network readings once a minute.
  rest,
}

abstract class LocationSource {
  Future<LocationAccess> requestAccess();
  Future<GeoFix?> current();

  /// Readings until cancelled. [lowBattery] (under 20%) lowers accuracy while riding.
  Stream<GeoFix> watch(TrackingMode mode, {bool lowBattery = false});
}

GeoFix _fix(Position p) => GeoFix(
  lat: p.latitude,
  lng: p.longitude,
  time: p.timestamp.toLocal(),
  accuracy: p.accuracy,
  speedMps: p.speed >= 0 ? p.speed : null,
  // Android reports 0 when it has no height; vertical error over 25 m is not worth keeping.
  altitude: p.altitude != 0 && (p.altitudeAccuracy <= 0 || p.altitudeAccuracy <= 25) ? p.altitude : null,
);

/// Real GPS. On Android the readings run in a foreground service with a notification,
/// so recording continues with the screen off or the app in the background.
class DeviceLocationSource implements LocationSource {
  static const _notifications = MethodChannel('motor_intelligence/notifications');

  @override
  Future<LocationAccess> requestAccess() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // So the recording notification is visible on Android 13+; refusing it does not stop recording.
      try {
        await _notifications.invokeMethod<void>('requestPermission');
      } catch (_) {}
    }
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceOff;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    return switch (permission) {
      LocationPermission.always => LocationAccess.always,
      LocationPermission.whileInUse => LocationAccess.whileInUse,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  @override
  Future<GeoFix?> current() async {
    try {
      return _fix(await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      ));
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      return last == null ? null : _fix(last);
    }
  }

  @override
  Stream<GeoFix> watch(TrackingMode mode, {bool lowBattery = false}) {
    final accuracy = switch (mode) {
      TrackingMode.record => lowBattery ? LocationAccuracy.medium : LocationAccuracy.high,
      TrackingMode.monitor => LocationAccuracy.medium,
      // Network/cell position only: the GPS chip stays off while stopped.
      TrackingMode.rest => LocationAccuracy.low,
    };
    // Readings come per distance moved, so their density follows the ride.
    final distanceFilter = switch (mode) {
      TrackingMode.record => lowBattery ? 20 : 10,
      TrackingMode.monitor => 25,
      TrackingMode.rest => 50,
    };
    final interval = switch (mode) {
      TrackingMode.record => Duration(seconds: lowBattery ? 10 : 3),
      TrackingMode.monitor => const Duration(seconds: 15),
      TrackingMode.rest => const Duration(seconds: 60),
    };
    final LocationSettings settings;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
        intervalDuration: interval,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationChannelName: 'Perjalanan',
          notificationTitle: switch (mode) {
            TrackingMode.record => 'Sedang merekam perjalanan',
            TrackingMode.rest => 'Istirahat, rekaman dijeda',
            TrackingMode.monitor => 'Rekam perjalanan otomatis aktif',
          },
          notificationText: switch (mode) {
            TrackingMode.record => 'Rekaman selesai saat kamu kembali ke titik rumah.',
            TrackingMode.rest => 'Rekaman lanjut sendiri saat motor jalan lagi.',
            TrackingMode.monitor => 'Rekaman mulai sendiri saat kamu keluar dari lingkaran rumah.',
          },
          setOngoing: true,
          enableWakeLock: mode == TrackingMode.record,
        ),
      );
    } else if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS)) {
      settings = AppleSettings(
        accuracy: mode == TrackingMode.record && !lowBattery ? LocationAccuracy.bestForNavigation : accuracy,
        distanceFilter: distanceFilter,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    } else {
      settings = LocationSettings(accuracy: accuracy, distanceFilter: distanceFilter);
    }
    return Geolocator.getPositionStream(locationSettings: settings).map(_fix);
  }
}

/// "Mode simulasi": replays [simulatedRoute] around the saved home point, about 20x faster
/// than real time. Timestamps lie in the past so the finished trip looks like a real one.
/// One replay runs at a time and keeps going when the listener switches between
/// watching and recording, like a real ride would.
class SimulatedLocationSource implements LocationSource {
  SimulatedLocationSource(this.home, {this.tick = const Duration(milliseconds: 150)});

  final HomeZone? Function() home;
  final Duration tick;
  StreamController<GeoFix>? _replay;

  @override
  Future<LocationAccess> requestAccess() async => LocationAccess.always;

  @override
  Future<GeoFix?> current() async {
    final zone = home();
    return zone == null ? null : GeoFix(lat: zone.lat, lng: zone.lng, time: DateTime.now());
  }

  @override
  Stream<GeoFix> watch(TrackingMode mode, {bool lowBattery = false}) {
    final running = _replay;
    if (running != null) return running.stream;
    final zone = home();
    if (zone == null) return const Stream.empty();
    const step = Duration(seconds: 3);
    final count = simulatedRoute(zone, DateTime.now(), step: step).length;
    final fixes = simulatedRoute(zone, DateTime.now().subtract(step * count), step: step);
    final controller = _replay = StreamController<GeoFix>.broadcast();
    var index = 0;
    Timer.periodic(tick, (timer) {
      if (index >= fixes.length) {
        timer.cancel();
        _replay = null;
        controller.close();
        return;
      }
      controller.add(fixes[index++]);
    });
    return controller.stream;
  }
}

/// What the phone's motion sensor says the rider is doing.
enum Motion { vehicle, onFoot, still, unknown }

abstract class MotionSource {
  /// Asks for the motion permission; call while the app is on screen.
  Future<bool> requestAccess();

  /// Readings until cancelled; empty where the phone has no motion sensor or permission.
  Stream<Motion> watch();
}

/// No motion sensor (desktop, simulation): rest mode then relies on location alone.
class NoMotionSource implements MotionSource {
  const NoMotionSource();

  @override
  Future<bool> requestAccess() async => false;

  @override
  Stream<Motion> watch() => const Stream.empty();
}

/// Android Activity Recognition / iOS Core Motion. Not available on desktop: no readings.
class DeviceMotionSource implements MotionSource {
  static bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<bool> requestAccess() async {
    if (!_supported) return false;
    try {
      var permission = await ar.FlutterActivityRecognition.instance.checkPermission();
      if (permission == ar.ActivityPermission.DENIED) {
        permission = await ar.FlutterActivityRecognition.instance.requestPermission();
      }
      return permission == ar.ActivityPermission.GRANTED;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<Motion> watch() async* {
    if (!_supported) return;
    try {
      if (await ar.FlutterActivityRecognition.instance.checkPermission() != ar.ActivityPermission.GRANTED) return;
    } catch (_) {
      return;
    }
    yield* ar.FlutterActivityRecognition.instance.activityStream
        .handleError((Object _) {})
        .where((a) => a.confidence != ar.ActivityConfidence.LOW)
        .map((a) => switch (a.type) {
              ar.ActivityType.IN_VEHICLE || ar.ActivityType.ON_BICYCLE => Motion.vehicle,
              ar.ActivityType.WALKING || ar.ActivityType.RUNNING => Motion.onFoot,
              ar.ActivityType.STILL => Motion.still,
              _ => Motion.unknown,
            });
  }
}

/// Battery level in percent, or null where the phone does not report it.
Future<int?> deviceBatteryLevel() async {
  try {
    return await Battery().batteryLevel;
  } catch (_) {
    return null;
  }
}
