import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

abstract class LocationSource {
  Future<LocationAccess> requestAccess();
  Future<GeoFix?> current();

  /// Readings until cancelled. [recording] asks for frequent, precise readings; otherwise
  /// readings are sparse (only to notice leaving the home circle) to save battery.
  Stream<GeoFix> watch({required bool recording});
}

GeoFix _fix(Position p) => GeoFix(
  lat: p.latitude,
  lng: p.longitude,
  time: p.timestamp.toLocal(),
  accuracy: p.accuracy,
  speedMps: p.speed >= 0 ? p.speed : null,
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
  Stream<GeoFix> watch({required bool recording}) {
    final LocationSettings settings;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: recording ? LocationAccuracy.high : LocationAccuracy.medium,
        distanceFilter: recording ? 5 : 25,
        intervalDuration: Duration(seconds: recording ? 3 : 15),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationChannelName: 'Perjalanan',
          notificationTitle: recording ? 'Sedang merekam perjalanan' : 'Rekam perjalanan otomatis aktif',
          notificationText: recording
              ? 'Rekaman selesai saat kamu kembali ke titik rumah.'
              : 'Rekaman mulai sendiri saat kamu keluar dari lingkaran rumah.',
          setOngoing: true,
          enableWakeLock: recording,
        ),
      );
    } else if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS)) {
      settings = AppleSettings(
        accuracy: recording ? LocationAccuracy.bestForNavigation : LocationAccuracy.medium,
        distanceFilter: recording ? 5 : 25,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    } else {
      settings = LocationSettings(accuracy: recording ? LocationAccuracy.high : LocationAccuracy.medium, distanceFilter: recording ? 5 : 25);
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
  Stream<GeoFix> watch({required bool recording}) {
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
