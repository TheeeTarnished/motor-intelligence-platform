import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../data/models.dart';
import '../providers/app_providers.dart';
import '../trip/location_source.dart';
import '../trip/trip_controller.dart';
import '../trip/trip_engine.dart';
import '../trip/trip_models.dart';
import 'common.dart';
import 'app_theme.dart';

final _when = DateFormat('EEE, d MMM yyyy · HH.mm', 'id_ID');

/// Used when there is no home point and no GPS fix yet (Monas, Jakarta).
const _fallbackCenter = LatLng(-6.1754, 106.8272);

Widget _osmTiles() => TileLayer(
  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  userAgentPackageName: 'com.motorintelligence.motor_intelligence_mobile',
);

Widget _osmCredit() => SimpleAttributionLayer.singleLink(text: '© kontributor OpenStreetMap');

Widget _panel({required Widget child, Color? border}) => Builder(builder: (context) => Material(
  color: context.palette.surface,
  clipBehavior: Clip.antiAlias,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(18),
    side: BorderSide(color: border ?? context.palette.border),
  ),
  child: Padding(padding: const EdgeInsets.all(16), child: child),
));

/// "Lalu lintas" and "Medan" of one trip.
class _RoadLines extends StatelessWidget {
  const _RoadLines({required this.trip});
  final TripRecord trip;

  @override
  Widget build(BuildContext context) {
    final road = trip.road;
    if (road == null) {
      return Text('Lalu lintas dan medan: belum ada data (perjalanan ini direkam sebelum fitur ini ada).',
          style: TextStyle(color: context.palette.muted));
    }
    final riding = trip.ridingSeconds ?? trip.durationSeconds - trip.restSeconds - road.stopoverSeconds;
    final share = riding <= 0 ? 0 : (road.slowSeconds / riding * 100).clamp(0, 100).round();
    final traffic = [
      trafficLabels[trip.traffic] ?? 'Lalu lintas',
      '$share% tersendat',
      '${road.stopCount}x berhenti sebentar',
      if (road.stopoverSeconds >= 60) 'singgah ${formatTripDuration(Duration(seconds: road.stopoverSeconds))}',
    ].join(' · ');
    final terrain = road.uphillMeters == null
        ? 'Medan: HP tidak memberi data ketinggian'
        : [
            'Tanjakan ${formatTripKm(road.uphillMeters!)}',
            'turunan ${formatTripKm(road.downhillMeters ?? 0)}',
            'naik ${road.climbMeters ?? 0} m',
          ].join(' · ');
    Widget line(IconData icon, String text, Color color) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(child: Text(text)),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      line(Icons.traffic, traffic, switch (trip.traffic) {
        'macet' => context.palette.danger,
        'padat' => context.palette.warning,
        _ => context.palette.primary,
      }),
      line(Icons.terrain, terrain, context.palette.muted),
    ]);
  }
}

/// "Pola berkendara 30 hari" on the motorcycle page: macet / padat / lancar, slopes, and a
/// one-tap suggestion to use the "Sering macet" schedule (the rider decides, choice A 2026-12-10).
class RidingPatternCard extends ConsumerStatefulWidget {
  const RidingPatternCard({super.key, required this.motorcycleId, required this.onProfileChanged});
  final String motorcycleId;
  final VoidCallback onProfileChanged;

  @override
  ConsumerState<RidingPatternCard> createState() => _RidingPatternCardState();
}

class _RidingPatternCardState extends ConsumerState<RidingPatternCard> {
  late Future<RidingPattern> _future = ref.read(motorRepositoryProvider).ridingPattern(widget.motorcycleId);
  bool _saving = false;

  Future<void> _useHeavyTraffic() async {
    setState(() => _saving = true);
    try {
      await ref.read(motorRepositoryProvider).updateMotorcycle(widget.motorcycleId, {'usageProfile': 'heavy_traffic'});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil diubah ke "Sering macet". Jadwal servis memakai batas bawah interval.')));
      setState(() {
        _saving = false;
        _future = ref.read(motorRepositoryProvider).ridingPattern(widget.motorcycleId);
      });
      widget.onProfileChanged();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<RidingPattern>(
    future: _future,
    builder: (context, snapshot) {
      final p = snapshot.data;
      if (p == null) {
        return _panel(
          child: Text(snapshot.hasError ? 'Pola berkendara belum bisa dimuat.' : 'Memuat pola berkendara...',
              style: TextStyle(color: context.palette.muted)),
        );
      }
      if (p.analyzedTrips == 0) {
        return _panel(
          child: Text('Belum ada perjalanan GPS dengan data lalu lintas untuk motor ini dalam 30 hari terakhir.',
              style: TextStyle(color: context.palette.muted)),
        );
      }
      final total = p.totalSeconds;
      Widget bar(String key, Color color) {
        final seconds = p.ridingSeconds[key] ?? 0;
        final share = total == 0 ? 0.0 : seconds / total;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            SizedBox(width: 56, child: Text(trafficLabels[key]!, style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: share, minHeight: 10, color: color, backgroundColor: context.palette.border),
              ),
            ),
            SizedBox(width: 48, child: Text('${(share * 100).round()}%', textAlign: TextAlign.right)),
          ]),
        );
      }

      return _panel(
        border: p.suggestHeavyTraffic ? context.palette.warning : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Dari ${p.analyzedTrips} perjalanan, ${formatTripDuration(Duration(seconds: total))} berkendara',
              style: TextStyle(color: context.palette.muted, fontSize: 12)),
          const SizedBox(height: 10),
          bar('lancar', context.palette.primary),
          bar('padat', context.palette.warning),
          bar('macet', context.palette.danger),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.terrain, size: 18, color: context.palette.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(p.uphillMeters == null
                  ? 'Tanjakan/turunan: HP belum memberi data ketinggian'
                  : 'Tanjakan ${formatTripKm(p.uphillMeters!)} · turunan ${formatTripKm(p.downhillMeters ?? 0)} dari ${formatTripKm(p.slopeDistanceMeters)}'),
            ),
          ]),
          if (p.suggestHeavyTraffic) ...[
            const SizedBox(height: 12),
            Text('${(p.macetShare * 100).round()}% waktu berkendaramu macet. Manual pabrikan menyebut macet tiap hari sebagai '
                'pemakaian berat, jadi servis sebaiknya di batas bawah interval.'),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: context.palette.warning),
              onPressed: _saving ? null : _useHeavyTraffic,
              child: Text(_saving ? 'Menyimpan...' : 'Pakai jadwal pemakaian berat'),
            ),
          ] else if (p.usageProfile == 'heavy_traffic') ...[
            const SizedBox(height: 8),
            Text('Profil "Sering macet" aktif: jadwal servis memakai batas bawah interval.',
                style: TextStyle(color: context.palette.muted, fontSize: 12)),
          ],
        ]),
      );
    },
  );
}

Widget _stat(String label, String value) => Expanded(
  child: Builder(builder: (context) => Column(
    children: [
      Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.palette.heading)),
      Text(label, style: TextStyle(fontSize: 12, color: context.palette.muted)),
    ],
  )),
);

// ---------------------------------------------------------------------------
// Beranda card
// ---------------------------------------------------------------------------

/// Trip status on Beranda: recording stats and "Selesai", or "Mulai perjalanan" as the manual fallback.
class TripCard extends ConsumerStatefulWidget {
  const TripCard({super.key});

  @override
  ConsumerState<TripCard> createState() => _TripCardState();
}

class _TripCardState extends ConsumerState<TripCard> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _syncTicker(bool recording) {
    if (recording && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
    } else if (!recording && _tick != null) {
      _tick!.cancel();
      _tick = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripControllerProvider);
    final controller = ref.read(tripControllerProvider.notifier);
    _syncTicker(trip.recording);
    if (!trip.loaded) return const SizedBox.shrink();

    final children = <Widget>[];
    if (trip.recording) {
      final elapsed = trip.startedAt == null ? Duration.zero : DateTime.now().difference(trip.startedAt!);
      final restSince = trip.restSince;
      children.addAll([
        Row(children: [
          Icon(trip.resting ? Icons.pause_circle_filled : Icons.fiber_manual_record,
              color: trip.resting ? context.palette.warning : context.palette.danger, size: trip.resting ? 18 : 14),
          const SizedBox(width: 6),
          Expanded(
            child: Text(trip.resting ? 'Istirahat, rekaman dijeda' : 'Sedang merekam perjalanan',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          if (trip.simulation) const _SimulationBadge(),
        ]),
        const SizedBox(height: 4),
        Text(
          restSince != null
              ? 'Berhenti sejak ${DateFormat('HH.mm').format(restSince)}. GPS dihemat, rekaman lanjut sendiri saat motor jalan lagi.'
              : trip.recordingSource == 'auto'
                  ? 'Mulai otomatis saat keluar dari lingkaran rumah.'
                  : 'Dimulai manual.',
          style: TextStyle(color: context.palette.muted, fontSize: 12),
        ),
        const SizedBox(height: 14),
        Row(children: [
          _stat('Jarak', formatTripKm(trip.distanceMeters)),
          _stat('Durasi', formatTripDuration(elapsed.isNegative ? Duration.zero : elapsed)),
          _stat('Kecepatan', '${trip.speedKmh.round()} km/j'),
        ]),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: context.palette.danger, minimumSize: const Size.fromHeight(46)),
          onPressed: () => controller.finish(),
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('Selesai'),
        ),
      ]);
    } else {
      final subtitle = trip.home == null
          ? 'Pasang titik rumah supaya perjalanan terekam otomatis.'
          : trip.autoEnabled
              ? 'Otomatis aktif: rekaman mulai saat kamu keluar dari lingkaran rumah.'
              : 'Rekam otomatis mati. Pakai tombol Mulai perjalanan.';
      children.addAll([
        Row(children: [
          Icon(Icons.route, color: context.palette.primary),
          const SizedBox(width: 8),
          const Expanded(child: Text('Perjalanan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          if (trip.simulation) const _SimulationBadge(),
        ]),
        const SizedBox(height: 4),
        Text(subtitle, style: TextStyle(color: context.palette.muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: context.palette.primary),
              onPressed: () => controller.startManual(),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Mulai perjalanan'),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: () => context.push('/trips/home'),
            icon: const Icon(Icons.home_outlined),
            label: Text(trip.home == null ? 'Titik rumah' : 'Atur'),
          ),
        ]),
      ]);
    }
    if (trip.unanswered.isNotEmpty) {
      final rides = rideCount(trip.unanswered);
      children.addAll([
        const SizedBox(height: 12),
        Material(
          color: context.palette.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            dense: true,
            leading: Icon(Icons.help_outline, color: context.palette.warning),
            title: Text('$rides perjalanan belum dipilih motornya'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showTripAnswerSheet(context, trip.unanswered.first),
          ),
        ),
      ]);
    }
    if (trip.notice case final notice?) {
      children.addAll([
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.info_outline, size: 18, color: context.palette.warning),
          const SizedBox(width: 6),
          Expanded(child: Text(notice, style: const TextStyle(fontSize: 12))),
          IconButton(visualDensity: VisualDensity.compact, tooltip: 'Tutup', onPressed: controller.clearNotice, icon: const Icon(Icons.close, size: 18)),
        ]),
      ]);
    }
    children.add(Align(
      alignment: Alignment.centerRight,
      child: TextButton(onPressed: () => context.push('/trips'), child: const Text('Riwayat perjalanan')),
    ));
    return _panel(
      border: trip.recording ? context.palette.danger : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _SimulationBadge extends StatelessWidget {
  const _SimulationBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: context.palette.warning.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
    child: Text('Simulasi', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.palette.warning)),
  );
}

// ---------------------------------------------------------------------------
// "Tadi pakai motor apa?"
// ---------------------------------------------------------------------------

/// Asks which motorcycle was used; true when answered. "Nanti saja" keeps the trip as "belum dipilih".
Future<bool> showTripAnswerSheet(BuildContext context, PendingTrip trip) async => await showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  backgroundColor: context.palette.surface,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => TripAnswerSheet(trip: trip),
) == true;

class TripAnswerSheet extends ConsumerStatefulWidget {
  const TripAnswerSheet({super.key, required this.trip});
  final PendingTrip trip;

  @override
  ConsumerState<TripAnswerSheet> createState() => _TripAnswerSheetState();
}

/// Marker for the "Bukan motor saya" choice.
const _notMine = '__not_mine__';

class _TripAnswerSheetState extends ConsumerState<TripAnswerSheet> {
  String? _choice;
  bool _saving = false;

  Future<void> _save() async {
    final choice = _choice;
    if (choice == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(tripControllerProvider.notifier).answer(widget.trip, choice == _notMine ? null : choice);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final motorcycles = ref.watch(motorcyclesProvider);
    final last = ref.watch(tripControllerProvider.select((s) => s.lastMotorcycleId));
    final trip = widget.trip;
    // A ride split by long stops is asked about once, for all its segments.
    final segments = [
      trip,
      ...ref.watch(tripControllerProvider.select((s) => s.unanswered)).where((p) => p.clientTripId != trip.clientTripId && p.sameJourney(trip)),
    ];
    final meters = segments.fold<int>(0, (sum, p) => sum + p.distanceMeters);
    final startedAt = segments.map((p) => p.startedAt).reduce((a, b) => a.isBefore(b) ? a : b);
    final endedAt = segments.map((p) => p.endedAt).reduce((a, b) => a.isAfter(b) ? a : b);
    final flagReason = segments.map((p) => p.flagReason).nonNulls.firstOrNull;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: motorcycles.when(
          loading: () => const SizedBox(height: 160, child: Center(child: CircularProgressIndicator())),
          error: (error, _) => SizedBox(height: 160, child: errorView(error, () => ref.invalidate(motorcyclesProvider))),
          data: (list) {
            // Default: the motorcycle used last time, else the only/first one.
            _choice ??= list.any((m) => m.id == last) ? last : list.firstOrNull?.id;
            Widget option(String value, String title, {String? subtitle, IconData icon = Icons.two_wheeler}) {
              final selected = _choice == value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: selected ? context.palette.primary.withValues(alpha: 0.08) : context.palette.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: selected ? context.palette.primary : context.palette.border),
                  ),
                  child: ListTile(
                    leading: Icon(icon, color: selected ? context.palette.primary : context.palette.muted),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: subtitle == null ? null : Text(subtitle),
                    trailing: Icon(selected ? Icons.check_circle : Icons.circle_outlined, color: selected ? context.palette.primary : context.palette.border),
                    onTap: () => setState(() => _choice = value),
                  ),
                ),
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Tadi pakai motor apa?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.palette.heading)),
                const SizedBox(height: 4),
                Text(
                  '${formatTripKm(meters)} · ${formatTripDuration(endedAt.difference(startedAt))} · ${_when.format(startedAt)}'
                  '${segments.length > 1 ? '\n${segments.length} bagian (dipisah berhenti lama), jawaban berlaku untuk semuanya' : ''}',
                  style: TextStyle(color: context.palette.muted),
                ),
                if (flagReason case final reason?) ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    Icon(Icons.warning_amber_rounded, color: context.palette.warning, size: 20),
                    const SizedBox(width: 6),
                    Expanded(child: Text('$reason. Mungkin bukan naik motor (mobil, kereta?).', style: const TextStyle(fontSize: 13))),
                  ]),
                ],
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final m in list)
                        option(m.id, m.title, subtitle: m.id == last ? 'Terakhir dipakai' : '${NumberFormat.decimalPattern('id_ID').format(m.odometerKm ?? 0)} km'),
                      option(_notMine, 'Bukan motor saya', subtitle: 'Km tidak ditambahkan ke motor mana pun', icon: Icons.block),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: context.palette.primary, minimumSize: const Size.fromHeight(48)),
                  onPressed: _saving || _choice == null ? null : _save,
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                ),
                TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: const Text('Nanti saja'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Pops "Tadi pakai motor apa?" as soon as a trip finishes, wherever the user is in the app.
class TripAskListener extends ConsumerWidget {
  const TripAskListener({super.key, required this.navigatorKey, required this.child});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(tripControllerProvider.select((s) => s.askVersion), (previous, next) {
      if (previous == null || next <= previous) return;
      final trip = ref.read(tripControllerProvider).unanswered.firstOrNull;
      final navContext = navigatorKey.currentContext;
      if (trip != null && navContext != null) showTripAnswerSheet(navContext, trip);
    });
    return child;
  }
}

// ---------------------------------------------------------------------------
// Titik rumah
// ---------------------------------------------------------------------------

class TripHomeScreen extends ConsumerStatefulWidget {
  const TripHomeScreen({super.key});

  @override
  ConsumerState<TripHomeScreen> createState() => _TripHomeScreenState();
}

class _TripHomeScreenState extends ConsumerState<TripHomeScreen> {
  final _map = MapController();
  LatLng? _point;
  double _radius = 300;
  bool _auto = true;
  bool _locating = false;
  bool _saving = false;
  bool _initialised = false;

  void _init(TripState trip) {
    if (_initialised) return;
    _initialised = true;
    if (trip.home case final home?) {
      _point = LatLng(home.lat, home.lng);
      _radius = home.radiusMeters;
      _auto = trip.autoEnabled;
    } else {
      // First time: start at the current location.
      WidgetsBinding.instance.addPostFrameCallback((_) => _useCurrent());
    }
  }

  Future<void> _useCurrent() async {
    setState(() => _locating = true);
    final fix = await ref.read(tripControllerProvider.notifier).currentLocation();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (fix != null) _point = LatLng(fix.lat, fix.lng);
    });
    if (fix != null) _map.move(LatLng(fix.lat, fix.lng), 16);
  }

  Future<void> _save() async {
    final point = _point;
    if (point == null) return;
    setState(() => _saving = true);
    await ref.read(tripControllerProvider.notifier).saveHome(
      HomeZone(lat: point.latitude, lng: point.longitude, radiusMeters: _radius),
      autoEnabled: _auto,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    final notice = ref.read(tripControllerProvider).notice;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(notice ?? 'Titik rumah disimpan di HP ini.'),
    ));
    if (notice == null && context.canPop()) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripControllerProvider);
    if (!trip.loaded) return Scaffold(appBar: AppBar(title: const Text('Titik rumah')), body: loadingView());
    _init(trip);
    final point = _point;
    final access = trip.access;
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(title: const Text('Titik rumah'), backgroundColor: context.palette.background),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: point ?? _fallbackCenter,
                    initialZoom: point == null ? 12 : 16,
                    onTap: (_, latLng) => setState(() => _point = latLng),
                  ),
                  children: [
                    _osmTiles(),
                    if (point != null) ...[
                      CircleLayer(circles: [
                        CircleMarker(
                          point: point,
                          radius: _radius,
                          useRadiusInMeter: true,
                          color: context.palette.primary.withValues(alpha: 0.15),
                          borderColor: context.palette.primary,
                          borderStrokeWidth: 2,
                        ),
                      ]),
                      MarkerLayer(markers: [
                        Marker(
                          point: point,
                          width: 44,
                          height: 44,
                          alignment: Alignment.topCenter,
                          child: Icon(Icons.home_rounded, color: context.palette.heading, size: 40),
                        ),
                      ]),
                    ],
                    _osmCredit(),
                  ],
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'trip-home-locate',
                    tooltip: 'Pakai lokasi saya sekarang',
                    backgroundColor: context.palette.surface,
                    onPressed: _locating ? null : _useCurrent,
                    child: _locating
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(Icons.my_location, color: context.palette.primary),
                  ),
                ),
                if (point == null)
                  Positioned(
                    left: 12,
                    right: 64,
                    top: 12,
                    child: Material(
                      color: context.palette.surface,
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      child: Padding(padding: EdgeInsets.all(10), child: Text('Ketuk peta untuk memasang titik rumah.')),
                    ),
                  ),
              ]),
            ),
            Container(
              color: context.palette.surface,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    const Text('Radius', style: TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text('${_radius.round()} m', style: TextStyle(fontWeight: FontWeight.w700, color: context.palette.primary)),
                  ]),
                  Slider(
                    min: HomeZone.minRadius,
                    max: HomeZone.maxRadius,
                    divisions: ((HomeZone.maxRadius - HomeZone.minRadius) / 50).round(),
                    value: _radius,
                    label: '${_radius.round()} m',
                    onChanged: (value) => setState(() => _radius = value),
                  ),
                  Text(
                    'Jarak di dalam lingkaran tidak ikut terhitung, jadi radius kecil (100–300 m) lebih akurat.',
                    style: TextStyle(fontSize: 12, color: context.palette.muted),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Rekam otomatis'),
                    subtitle: const Text('Mulai saat keluar lingkaran, selesai saat kembali. Tanpa konfirmasi.'),
                    value: _auto,
                    onChanged: (value) => setState(() => _auto = value),
                  ),
                  if (access == LocationAccess.whileInUse)
                    Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Izin lokasi hanya "saat aplikasi dipakai". Rekaman tetap jalan selama notifikasi perjalanan tampil. '
                        'Supaya lebih andal, izinkan lokasi "Selalu" di pengaturan aplikasi.',
                        style: TextStyle(fontSize: 12, color: context.palette.warning),
                      ),
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mode simulasi (uji)'),
                    subtitle: const Text('Memutar rute contoh keluar-masuk lingkaran tanpa naik motor.'),
                    value: trip.simulation,
                    onChanged: trip.recording ? null : (value) => ref.read(tripControllerProvider.notifier).setSimulation(value),
                  ),
                  Text('Titik rumah dan rute hanya disimpan di HP ini. Server hanya menerima ringkasan perjalanan.',
                      style: TextStyle(fontSize: 12, color: context.palette.muted)),
                  const SizedBox(height: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: context.palette.primary, minimumSize: const Size.fromHeight(48)),
                    onPressed: point == null || _saving ? null : _save,
                    child: Text(_saving ? 'Menyimpan...' : 'Simpan titik rumah'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Riwayat perjalanan
// ---------------------------------------------------------------------------

const _statusLabels = {'unassigned': 'Belum dipilih', 'assigned': 'Tercatat', 'not_mine': 'Bukan motor saya'};

class TripHistoryScreen extends ConsumerStatefulWidget {
  const TripHistoryScreen({super.key, this.motorcycleId});
  final String? motorcycleId;

  @override
  ConsumerState<TripHistoryScreen> createState() => _TripHistoryScreenState();
}

class _TripHistoryScreenState extends ConsumerState<TripHistoryScreen> {
  /// A motorcycle id, 'unassigned', 'not_mine', or null for all.
  late String? _filter = widget.motorcycleId;
  late Future<List<TripRecord>> _future = _load();

  Future<List<TripRecord>> _load() {
    final filter = _filter;
    final repo = ref.read(motorRepositoryProvider);
    if (filter == null) return repo.trips();
    if (filter == 'unassigned' || filter == 'not_mine') return repo.trips(status: filter);
    return repo.trips(motorcycleId: filter);
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() => _future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    final motorcycles = ref.watch(motorcyclesProvider).whenOrNull(data: (list) => list) ?? const <Motorcycle>[];
    final names = {for (final m in motorcycles) m.id: m.title};
    ref.listen(tripControllerProvider.select((s) => s.unanswered.length), (_, _) => _reload());
    Widget chip(String? value, String label) => ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) {
        _filter = value;
        _reload();
      },
    );
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(title: const Text('Riwayat perjalanan'), backgroundColor: context.palette.background),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Wrap(spacing: 8, children: [
                chip(null, 'Semua'),
                for (final m in motorcycles) chip(m.id, m.title),
                chip('unassigned', 'Belum dipilih'),
                chip('not_mine', 'Bukan motor saya'),
              ]),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<TripRecord>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) return Padding(padding: const EdgeInsets.only(top: 80), child: loadingView());
                if (snapshot.hasError) return errorView(snapshot.error!, _reload);
                final trips = snapshot.data!;
                if (trips.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Text('Belum ada perjalanan.', textAlign: TextAlign.center, style: TextStyle(color: context.palette.muted)),
                  );
                }
                return Column(children: [
                  for (final t in trips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: context.palette.surface,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: context.palette.border)),
                        child: ListTile(
                          leading: Icon(t.flagged ? Icons.warning_amber_rounded : Icons.route, color: t.flagged ? context.palette.warning : context.palette.primary),
                          title: Text('${formatTripKm(t.distanceMeters)} · ${formatTripDuration(Duration(seconds: t.durationSeconds))}'
                              '${trafficLabels[t.traffic] == null ? '' : ' · ${trafficLabels[t.traffic]}'}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${_when.format(t.startedAt)}\n'
                            '${t.status == 'assigned' ? names[t.motorcycleId] ?? 'Motor' : _statusLabels[t.status]}'
                            ' · rata-rata ${t.avgSpeedKmh.round()} km/j'
                            '${t.restSeconds >= 60 ? ' · istirahat ${formatTripDuration(Duration(seconds: t.restSeconds))}' : ''}',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await context.push('/trips/detail', extra: t);
                            if (mounted) _reload();
                          },
                        ),
                      ),
                    ),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class TripDetailScreen extends ConsumerStatefulWidget {
  const TripDetailScreen({super.key, required this.trip});
  final TripRecord trip;

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  late final Future<List<GeoFix>> _route = ref.read(tripControllerProvider.notifier).route(widget.trip.clientTripId);

  Future<void> _delete() async {
    final trip = widget.trip;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus perjalanan?'),
        content: Text(trip.status == 'assigned' && (trip.kmAdded ?? 0) > 0
            ? 'Km perjalanan ini dikurangi dari odometer hanya jika odometer belum berubah sejak perjalanan ini. Jika sudah berubah, km tetap.'
            : 'Perjalanan dan rutenya di HP ini akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final result = await ref.read(tripControllerProvider.notifier).delete(trip);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(result.reverted
            ? 'Perjalanan dihapus. Odometer dikurangi ${result.kmRemoved} km.'
            : trip.status == 'assigned' && (trip.kmAdded ?? 0) > 0
                ? 'Perjalanan dihapus. Odometer sudah berubah sejak itu, jadi km tidak dikurangi.'
                : 'Perjalanan dihapus.'),
      ));
      context.pop();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trip;
    final motorcycles = ref.watch(motorcyclesProvider).whenOrNull(data: (list) => list) ?? const <Motorcycle>[];
    final motor = motorcycles.where((m) => m.id == t.motorcycleId).firstOrNull;
    final pending = t.status == 'unassigned' ? PendingTrip.fromRecord(t) : null;
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        title: const Text('Detail perjalanan'),
        backgroundColor: context.palette.background,
        actions: [IconButton(tooltip: 'Hapus perjalanan', onPressed: _delete, icon: const Icon(Icons.delete_outline))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 260,
              child: FutureBuilder<List<GeoFix>>(
                future: _route,
                builder: (context, snapshot) {
                  final points = [for (final p in snapshot.data ?? const <GeoFix>[]) LatLng(p.lat, p.lng)];
                  if (snapshot.connectionState != ConnectionState.done) return loadingView();
                  if (points.length < 2) {
                    return ColoredBox(
                      color: context.palette.surface,
                      child: Center(child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Rute tidak tersimpan di HP ini. Server hanya menyimpan ringkasan.', textAlign: TextAlign.center),
                      )),
                    );
                  }
                  return FlutterMap(
                    options: MapOptions(initialCameraFit: CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: const EdgeInsets.all(28))),
                    children: [
                      _osmTiles(),
                      PolylineLayer(polylines: [Polyline(points: points, strokeWidth: 4, color: context.palette.primary)]),
                      MarkerLayer(markers: [
                        Marker(point: points.first, child: Icon(Icons.trip_origin, color: context.palette.good)),
                        Marker(point: points.last, child: Icon(Icons.flag, color: context.palette.danger)),
                      ]),
                      _osmCredit(),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          _panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_when.format(t.startedAt), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Row(children: [
                _stat('Jarak', formatTripKm(t.distanceMeters)),
                _stat('Durasi', formatTripDuration(Duration(seconds: t.durationSeconds))),
                _stat('Rata-rata', '${t.avgSpeedKmh.round()} km/j'),
              ]),
              const SizedBox(height: 12),
              Text('Kecepatan tertinggi ${t.maxSpeedKmh.round()} km/j · ${t.source == 'auto' ? 'rekam otomatis' : 'rekam manual'}',
                  style: TextStyle(color: context.palette.muted)),
              if (t.restSeconds >= 60) ...[
                const SizedBox(height: 6),
                Text('Istirahat ${formatTripDuration(Duration(seconds: t.restSeconds))} (tidak dihitung ke rata-rata)',
                    style: TextStyle(color: context.palette.muted)),
              ],
              const SizedBox(height: 12),
              _RoadLines(trip: t),
              const SizedBox(height: 6),
              Text(
                switch (t.status) {
                  'assigned' => '${motor?.title ?? 'Motor'} · ${t.kmAdded ?? 0} km ditambahkan ke odometer',
                  'not_mine' => 'Bukan motor saya · km tidak ditambahkan',
                  _ => 'Belum dipilih motornya',
                },
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (t.flagReason case final reason?) ...[
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.warning_amber_rounded, color: context.palette.warning, size: 20),
                  const SizedBox(width: 6),
                  Expanded(child: Text('$reason. Cek lagi apakah ini perjalanan motor.')),
                ]),
              ],
              if (pending != null) ...[
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: context.palette.primary),
                  onPressed: () async {
                    if (await showTripAnswerSheet(context, pending) && context.mounted) context.pop();
                  },
                  child: const Text('Pilih motor'),
                ),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}
