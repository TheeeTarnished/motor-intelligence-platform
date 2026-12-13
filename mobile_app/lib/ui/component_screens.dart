import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../providers/app_providers.dart';
import 'common.dart';
import 'diagnostic_screens.dart' show DiagnosticRouteArgs;
import 'maintenance_screens.dart' show groupOrder;
import 'motor_dashboard.dart' show AppBottomNav;
import 'app_theme.dart';

/// Beranda "Ringkasan Komponen", Semua Komponen, Detail Komponen and Riwayat Komponen.
/// Every number comes from GET /motorcycles/:id/components/status, which states its basis;
/// the app never computes or invents a percentage itself.

final _km = NumberFormat.decimalPattern('id_ID');
final _day = DateFormat('d MMM yyyy', 'id_ID');
final _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
String _enc(String v) => Uri.encodeComponent(v);

const _soonColor = Color(0xFF2563EB);

/// Shown on Beranda at most.
const homeComponentLimit = 5;

Color componentStatusColor(BuildContext context, String status) => switch (status) {
  'replace' || 'overdue' => context.palette.danger,
  'check' => context.palette.warning,
  'soon' => _soonColor,
  'good' => context.palette.good,
  _ => context.palette.muted,
};

IconData componentIcon(String code) => switch (code) {
  'engine-oil' => Icons.oil_barrel_outlined,
  'oil-filter' || 'oil-strainer' => Icons.filter_alt_outlined,
  'spark-plug' => Icons.bolt_outlined,
  'air-filter' => Icons.air,
  'battery' => Icons.battery_charging_full_outlined,
  'tires' => Icons.tire_repair_outlined,
  'brakes' || 'front-brake-pad' || 'rear-brake-pad' => Icons.album_outlined,
  'brake-fluid' || 'clutch-fluid' || 'final-drive-oil' || 'front-fork-oil' => Icons.water_drop_outlined,
  'cooling-system' => Icons.thermostat_outlined,
  'chain-gears' || 'cam-chain' => Icons.link,
  'cvt' || 'v-belt' || 'cvt-pulley' || 'cvt-springs' => Icons.sync,
  'cvt-roller-slider' => Icons.radio_button_checked,
  'clutch' || 'clutch-housing' || 'cvt-clutch-shoe' => Icons.donut_large,
  'clutch-cable' || 'control-cables' => Icons.cable,
  'throttle-body' || 'fuel-pump' || 'carburetor' => Icons.local_gas_station_outlined,
  'valve-clearance' => Icons.tune,
  'wheel-bearing' || 'steering-bearing' || 'swingarm-bearing' => Icons.trip_origin,
  'transmission' => Icons.settings_outlined,
  'kpb-1' => Icons.verified_outlined,
  _ => Icons.build_outlined,
};

String _kmText(int km) => '${_km.format(km.abs())} km';

/// "± 1.600 km lagi", "Lewat 500 km", or null.
String? remainingKmText(ComponentStatus c) {
  final km = c.remainingKm;
  if (km == null) return null;
  return km < 0 ? 'Lewat ${_kmText(km)}' : '± ${_kmText(km)} lagi';
}

class ComponentIconBadge extends StatelessWidget {
  const ComponentIconBadge({super.key, required this.code, required this.color, this.size = 44});
  final String code;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
    child: Icon(componentIcon(code), color: color, size: size * 0.5),
  );
}

class PercentRing extends StatelessWidget {
  const PercentRing({super.key, required this.percent, required this.color, this.size = 46});
  final int percent;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(alignment: Alignment.center, children: [
      SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(
          value: percent.clamp(0, 100) / 100,
          strokeWidth: 4,
          color: color,
          backgroundColor: color.withValues(alpha: 0.15),
        ),
      ),
      Text('$percent%', style: TextStyle(fontSize: size * 0.24, fontWeight: FontWeight.w800, color: color)),
    ]),
  );
}

/// One Beranda row: icon, name, status, and the number with what it means.
class ComponentStatusRow extends StatelessWidget {
  const ComponentStatusRow({super.key, required this.item, this.onTap});
  final ComponentStatus item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = componentStatusColor(context, item.status);
    final percent = item.displayPercent;
    final detail = item.reasons.firstOrNull ?? remainingKmText(item);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          ComponentIconBadge(code: item.code, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(item.statusLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
              if (detail != null) Text(detail, style: TextStyle(color: context.palette.muted, fontSize: 12)),
            ]),
          ),
          if (percent != null) ...[
            const SizedBox(width: 8),
            Column(children: [
              PercentRing(percent: percent.value, color: color),
              const SizedBox(height: 2),
              Text(percent.isCondition ? 'kondisi' : 'sisa interval', style: TextStyle(fontSize: 10, color: context.palette.muted)),
            ]),
          ],
          if (onTap != null) Icon(Icons.chevron_right, color: context.palette.muted),
        ]),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
    color: context.palette.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: context.palette.border)),
    child: Padding(padding: padding, child: child),
  );
}

Widget _title(String text, {String? subtitle}) => Builder(builder: (context) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.palette.heading)),
    if (subtitle != null) Text(subtitle, style: TextStyle(fontSize: 12, color: context.palette.muted)),
  ]),
));

/// Beranda: only components that need attention soon (max. 5, priority order), then "Lihat Semua Komponen".
class ComponentSummaryPanel extends StatelessWidget {
  const ComponentSummaryPanel({super.key, required this.overview, required this.motorcycleId, required this.onOpen});
  final ComponentStatusOverview overview;
  final String motorcycleId;
  final Future<void> Function(String) onOpen;

  @override
  Widget build(BuildContext context) {
    final path = '/motorcycles/${_enc(motorcycleId)}/components';
    final items = overview.attention.take(homeComponentLimit).toList();
    final missing = overview.components.where((c) => c.status == 'no_data').length;
    final Widget body;
    if (!overview.reliable) {
      body = _Box(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.menu_book_outlined, color: context.palette.muted),
          const SizedBox(width: 12),
          Expanded(child: Text(overview.message ?? 'Data perawatan untuk motor ini belum tersedia.', style: TextStyle(color: context.palette.muted))),
        ]),
      );
    } else if (items.isEmpty) {
      body = _Box(
        child: Row(children: [
          Icon(Icons.check_circle_outline, color: context.palette.good),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              missing > 0
                  ? 'Belum ada komponen yang perlu perhatian. $missing komponen masih butuh catatan servis terakhir agar bisa dihitung.'
                  : 'Semua komponen aman · diperbarui di ${_km.format(overview.currentOdometer ?? 0)} km.',
            ),
          ),
        ]),
      );
    } else {
      body = _Box(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final c in items) ...[
            ComponentStatusRow(item: c, onTap: () => onOpen('$path/${_enc(c.componentId)}')),
            if (c != items.last) const Divider(height: 1, indent: 70),
          ],
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      body,
      const SizedBox(height: 10),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), foregroundColor: context.palette.primary),
        onPressed: () => onOpen(path),
        icon: const Icon(Icons.grid_view_rounded),
        label: Text(overview.attention.length > items.length
            ? 'Lihat Semua Komponen (${overview.attention.length - items.length} lagi perlu perhatian)'
            : 'Lihat Semua Komponen'),
      ),
    ]);
  }
}

abstract class _Reloading<T extends ConsumerStatefulWidget, D> extends ConsumerState<T> {
  late Future<D> future = load();
  Future<D> load();
  Future<void> reload() async {
    final next = load();
    setState(() {
      future = next;
    });
    await next;
  }

  Future<void> open(String path) async {
    await context.push(path);
    if (mounted) reload();
  }
}

// ---------------------------------------------------------------------------
// Semua Komponen
// ---------------------------------------------------------------------------

class ComponentsScreen extends ConsumerStatefulWidget {
  const ComponentsScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ComponentsScreen> createState() => _ComponentsScreenState();
}

class _ComponentsScreenState extends _Reloading<ComponentsScreen, ComponentStatusOverview> {
  @override
  Future<ComponentStatusOverview> load() => ref.read(motorRepositoryProvider).componentStatus(widget.id);

  Widget _grid(List<ComponentStatus> items) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: items.length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 158),
    itemBuilder: (context, index) => _ComponentCard(
      item: items[index],
      onTap: () => open('/motorcycles/${_enc(widget.id)}/components/${_enc(items[index].componentId)}'),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.palette.background,
    appBar: AppBar(title: const Text('Komponen Motor', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: context.palette.background),
    body: FutureBuilder<ComponentStatusOverview>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, reload);
        final overview = snapshot.data!;
        if (!overview.reliable || overview.components.isEmpty) {
          return ListView(padding: const EdgeInsets.all(20), children: [
            _Box(child: Text(overview.message ?? 'Belum ada komponen yang bisa ditampilkan untuk motor ini.')),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => context.push('/diagnostics'),
              icon: const Icon(Icons.health_and_safety_outlined),
              label: const Text('Pemeriksaan komponen (AI)'),
            ),
          ]);
        }
        final attention = overview.attention;
        final rest = overview.components.where((c) => !c.needsAttention).toList();
        final groups = <String, List<ComponentStatus>>{};
        for (final c in rest) {
          groups.putIfAbsent(c.group ?? 'Lainnya', () => []).add(c);
        }
        int rank(String g) => groupOrder.contains(g) ? groupOrder.indexOf(g) : 99;
        final names = groups.keys.toList()..sort((a, b) => rank(a).compareTo(rank(b)));
        for (final list in groups.values) {
          list.sort((a, b) => a.name.compareTo(b.name));
        }
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              Text('${overview.components.length} komponen sesuai jenis dan spesifikasi motor ini',
                  style: TextStyle(color: context.palette.muted, fontSize: 12)),
              if (attention.isNotEmpty) ...[
                _title('Perlu perhatian', subtitle: 'Urut dari yang paling mendesak'),
                _grid(attention),
              ],
              for (final g in names) ...[
                _title(g),
                _grid(groups[g]!),
              ],
              Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'Kondisi hanya muncul setelah inspeksi AI disimpan. Tanpa inspeksi, angka yang tampil adalah sisa interval servis dari sumber, bukan kondisi.',
                  style: TextStyle(fontSize: 11, color: context.palette.muted),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _ComponentCard extends StatelessWidget {
  const _ComponentCard({required this.item, required this.onTap});
  final ComponentStatus item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = componentStatusColor(context, item.status);
    final percent = item.displayPercent;
    return Material(
      color: context.palette.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: item.needsAttention ? color.withValues(alpha: 0.6) : context.palette.border, width: item.needsAttention ? 1.5 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ComponentIconBadge(code: item.code, color: color, size: 38),
            const SizedBox(height: 8),
            Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.2)),
            const Spacer(),
            if (percent != null)
              Text.rich(TextSpan(children: [
                TextSpan(text: '${percent.value}%', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
                TextSpan(text: percent.isCondition ? '  kondisi' : '  sisa interval', style: TextStyle(fontSize: 10, color: context.palette.muted)),
              ])),
            Text(item.statusLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Detail Komponen
// ---------------------------------------------------------------------------

class ComponentDetailScreen extends ConsumerStatefulWidget {
  const ComponentDetailScreen({super.key, required this.motorcycleId, required this.componentId});
  final String motorcycleId;
  final String componentId;
  @override
  ConsumerState<ComponentDetailScreen> createState() => _ComponentDetailScreenState();
}

class _ComponentDetailScreenState extends _Reloading<ComponentDetailScreen, (Motorcycle, ComponentStatusOverview)> {
  bool _starting = false;

  @override
  Future<(Motorcycle, ComponentStatusOverview)> load() async {
    final repo = ref.read(motorRepositoryProvider);
    final results = await Future.wait<Object>([repo.motorcycle(widget.motorcycleId), repo.componentStatus(widget.motorcycleId)]);
    return (results[0] as Motorcycle, results[1] as ComponentStatusOverview);
  }

  Future<void> _startInspection(Motorcycle motor, ComponentStatus item) async {
    setState(() => _starting = true);
    try {
      final session = await ref.read(motorRepositoryProvider).startDiagnostic(motor.id, item.componentId);
      if (!mounted) return;
      // The questions come from the API session; this only names the part.
      final component = DiagnosticComponent(code: item.code, name: item.name, questions: const [], catalogId: item.componentId);
      await context.push('/diagnostics/interview/${_enc(item.code)}', extra: DiagnosticRouteArgs(motor, component, session));
      if (mounted) reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.palette.background,
    appBar: AppBar(title: const Text('Detail Komponen', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: context.palette.background),
    bottomNavigationBar: const AppBottomNav(index: 1),
    body: FutureBuilder<(Motorcycle, ComponentStatusOverview)>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, reload);
        final (motor, overview) = snapshot.data!;
        final item = overview.components.where((c) => c.componentId == widget.componentId).firstOrNull;
        if (item == null) {
          return ListView(padding: const EdgeInsets.all(20), children: [
            _Box(child: Text(overview.reliable
                ? 'Komponen ini tidak termasuk perawatan untuk motor ini.'
                : overview.message ?? 'Data perawatan untuk motor ini belum tersedia.')),
          ]);
        }
        final color = componentStatusColor(context, item.status);
        final base = '/motorcycles/${_enc(widget.motorcycleId)}';
        final recordPath = '$base/service/new?component=${_enc(item.componentId)}${item.nextTask == null ? '' : '&task=${item.nextTask}'}';
        final replace = item.nextTask == 'replace';
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Row(children: [
                ComponentIconBadge(code: item.code, color: color, size: 64),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.name, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: context.palette.heading)),
                    if (item.group != null) Text(item.group!, style: TextStyle(color: context.palette.muted)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                      child: Text(item.statusLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  ]),
                ),
              ]),
              if (item.description != null) ...[
                const SizedBox(height: 10),
                Text(item.description!, style: TextStyle(color: context.palette.muted)),
              ],
              const SizedBox(height: 16),
              _ConditionCard(item: item, color: color),
              if (item.diagnosable) ...[
                const SizedBox(height: 12),
                _InspectionCard(item: item, starting: _starting, onStart: () => _startInspection(motor, item), onOpenResult: (id) => open('/diagnostics/${_enc(id)}/result')),
              ],
              if (item.recommendation != null) ...[
                const SizedBox(height: 12),
                _Box(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.lightbulb_outline, color: color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Rekomendasi', style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(item.recommendation!),
                        for (final reason in item.reasons)
                          Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $reason', style: TextStyle(fontSize: 12, color: context.palette.muted))),
                      ]),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: context.palette.primary, minimumSize: const Size.fromHeight(50)),
                onPressed: () => open(recordPath),
                icon: Icon(replace ? Icons.autorenew : Icons.add_task),
                label: Text(replace ? 'Catat Penggantian' : 'Catat Servis'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => open('$base/components/${_enc(item.componentId)}/history'),
                icon: const Icon(Icons.history),
                label: const Text('Lihat Riwayat'),
              ),
              if (item.schedules.isNotEmpty || item.signs != null) ...[
                const SizedBox(height: 12),
                _TechnicalDetails(item: item),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _ConditionCard extends StatelessWidget {
  const _ConditionCard({required this.item, required this.color});
  final ComponentStatus item;
  final Color color;

  Widget _row(String label, String value, {String? note, Color? valueColor}) => Builder(builder: (context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(label, style: TextStyle(color: context.palette.muted))),
        Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: valueColor)),
      ]),
      if (note != null) Text(note, style: TextStyle(fontSize: 11, color: context.palette.muted)),
    ]),
  ));

  @override
  Widget build(BuildContext context) {
    final condition = item.conditionPercent;
    final inspection = item.inspection;
    final String? conditionNote = condition != null
        ? item.conditionBasis
        : inspection?.stale == true
            ? 'Inspeksi terakhir tidak dipakai lagi karena komponen sudah diservis setelahnya.'
            : item.diagnosable
                ? 'Lakukan inspeksi AI untuk mengetahui kondisi.'
                : null;
    final remaining = remainingKmText(item);
    return _Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Kondisi saat ini', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (condition != null) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('$condition%', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(width: 10),
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(item.statusLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: condition / 100, minHeight: 8, color: color, backgroundColor: color.withValues(alpha: 0.15)),
          ),
        ] else
          Text(inspection?.stale == true || inspection == null ? 'Belum diperiksa' : 'Data belum cukup',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.palette.muted)),
        if (conditionNote != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(conditionNote, style: TextStyle(fontSize: 12, color: context.palette.muted))),
        if (item.intervalPercent != null)
          _row('Sisa interval servis', '${item.intervalPercent}%${remaining == null ? '' : ' · $remaining'}',
              note: item.nextTaskLabel == null ? null : 'Menuju jadwal "${item.nextTaskLabel!.toLowerCase()} ${item.name.toLowerCase()}" dari sumber',
              valueColor: item.remainingKm != null && item.remainingKm! < 0 ? context.palette.danger : null)
        else if (item.schedules.isNotEmpty)
          _row('Sisa interval servis', 'Belum dapat dihitung', note: 'Catat servis atau penggantian terakhir komponen ini.'),
        if (item.intervalPercent != null && item.ridingWear != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(ridingWearNote(item.ridingWear!), style: TextStyle(fontSize: 12, color: context.palette.muted)),
          ),
        if (item.estimateDays != null)
          _row('Estimasi', '± ${item.estimateDays} hari lagi', note: 'Dari ${item.estimateBasis ?? 'riwayat odometer'}')
        else if (item.estimateMissing != null)
          _row('Estimasi', 'Belum cukup data', note: item.estimateMissing),
      ]),
    );
  }
}

class _InspectionCard extends StatelessWidget {
  const _InspectionCard({required this.item, required this.starting, required this.onStart, required this.onOpenResult});
  final ComponentStatus item;
  final bool starting;
  final VoidCallback onStart;
  final ValueChanged<String> onOpenResult;

  @override
  Widget build(BuildContext context) {
    final i = item.inspection;
    final when = i?.completedAt == null ? null : _day.format(i!.completedAt!.toLocal());
    return _Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: context.palette.primary, borderRadius: BorderRadius.circular(6)),
            child: const Text('AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          const Expanded(child: Text('AI Inspeksi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          if (i != null && !i.stale) ...[
            Text('Selesai', style: TextStyle(color: context.palette.good, fontSize: 12)),
            const SizedBox(width: 4),
            Icon(Icons.check_circle, color: context.palette.good, size: 18),
          ],
        ]),
        const SizedBox(height: 10),
        if (i == null)
          const Text('Belum ada inspeksi tersimpan. Jawab beberapa pertanyaan tentang gejala komponen ini, satu per satu.')
        else ...[
          Text(
            [
              if (when != null) 'Diperiksa $when',
              if (i.odometerKm != null) 'di ${_km.format(i.odometerKm)} km',
              if (i.symptomPercent != null) 'skor gejala ${i.symptomPercent}%',
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: context.palette.muted),
          ),
          if (i.stale)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Komponen sudah diservis setelah inspeksi ini, jadi hasilnya tidak lagi dipakai.', style: TextStyle(color: context.palette.warning)),
            ),
          if (i.recheck)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Inspeksi sudah lebih dari 30 hari atau 1.000 km. Sebaiknya periksa ulang.', style: TextStyle(color: context.palette.warning)),
            ),
          if (i.findings.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Temuan', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            for (final f in i.findings.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.chevron_right, size: 18, color: context.palette.primary),
                  const SizedBox(width: 4),
                  Expanded(child: Text(f)),
                ]),
              ),
          ] else if (i.summary != null) ...[
            const SizedBox(height: 8),
            Text(i.summary!),
          ],
          TextButton(onPressed: () => onOpenResult(i.sessionId), child: const Text('Lihat laporan lengkap')),
        ],
        const SizedBox(height: 4),
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          onPressed: starting ? null : onStart,
          icon: starting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.health_and_safety_outlined),
          label: Text(i == null ? 'Mulai Inspeksi AI' : 'Periksa ulang'),
        ),
        const SizedBox(height: 6),
        Text('Pemeriksaan awal berdasarkan jawaban Anda, bukan pemeriksaan fisik oleh mekanik.', style: TextStyle(fontSize: 11, color: context.palette.muted)),
      ]),
    );
  }
}

String _intervalText(Map<String, dynamic> interval) {
  int? n(String k) => interval[k] is num ? (interval[k] as num).toInt() : null;
  if (n('atKm') != null) return 'Sekali di ${_km.format(n('atKm'))} km';
  String range(int? min, int? max, String unit) {
    if (min == null) return '';
    final a = unit == 'km' ? _km.format(min) : '$min';
    if (max == null || max == min) return '$a $unit';
    return '$a–${unit == 'km' ? _km.format(max) : '$max'} $unit';
  }
  final parts = [range(n('kmMin'), n('kmMax'), 'km'), range(n('monthsMin'), n('monthsMax'), 'bulan')].where((p) => p.isNotEmpty).toList();
  return parts.isEmpty ? 'Saat ada gejala' : 'Tiap ${parts.join(' atau ')}';
}

class _TechnicalDetails extends StatelessWidget {
  const _TechnicalDetails({required this.item});
  final ComponentStatus item;

  @override
  Widget build(BuildContext context) {
    final source = item.schedules.map((s) => s['source']).whereType<Map>().firstOrNull;
    return _Box(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: const Text('Detail teknis', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('Interval dari sumber dan tanda bahaya', style: TextStyle(fontSize: 12)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final s in item.schedules)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${s['taskLabel'] ?? 'Servis'} ${item.name.toLowerCase()}: '
                  '${s['interval'] is Map ? _intervalText((s['interval'] as Map).cast<String, dynamic>()) : '-'}',
                ),
              ),
            if (item.signs != null) ...[
              const Text('Tanda harus segera diperiksa', style: TextStyle(fontWeight: FontWeight.w700)),
              Text('• ${item.signs}'),
            ],
            if (source != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Sumber: ${source['reference'] ?? '-'}${source['version'] == null ? '' : ' (versi ${source['version']})'}',
                    style: TextStyle(fontSize: 11, color: context.palette.muted)),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Riwayat Komponen
// ---------------------------------------------------------------------------

class ComponentHistoryScreen extends ConsumerStatefulWidget {
  const ComponentHistoryScreen({super.key, required this.motorcycleId, required this.componentId});
  final String motorcycleId;
  final String componentId;
  @override
  ConsumerState<ComponentHistoryScreen> createState() => _ComponentHistoryScreenState();
}

class _ComponentHistoryScreenState extends _Reloading<ComponentHistoryScreen, List<ComponentHistoryEntry>> {
  @override
  Future<List<ComponentHistoryEntry>> load() => ref.read(motorRepositoryProvider).componentHistory(widget.motorcycleId, widget.componentId);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.palette.background,
    appBar: AppBar(title: const Text('Riwayat Komponen', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: context.palette.background),
    body: FutureBuilder<List<ComponentHistoryEntry>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, reload);
        final entries = snapshot.data!;
        if (entries.isEmpty) {
          return ListView(padding: const EdgeInsets.all(20), children: const [
            _Box(child: Text('Belum ada servis atau inspeksi tersimpan untuk komponen ini.')),
          ]);
        }
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final e = entries[index];
              final meta = [
                if (e.date != null) _day.format(e.date!.toLocal()),
                if (e.odometerKm != null) '${_km.format(e.odometerKm)} km',
              ].join(' · ');
              if (e.isInspection) {
                return _Box(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: context.palette.primary, child: Text('AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                    title: Text('Inspeksi AI${e.verdictLabel == null ? '' : ' · ${e.verdictLabel}'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([meta, if (e.symptomPercent != null) 'Skor gejala ${e.symptomPercent}%', if (e.safetyWarning) 'Peringatan keselamatan']
                        .where((s) => s.isNotEmpty)
                        .join('\n')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open('/diagnostics/${_enc(e.id)}/result'),
                  ),
                );
              }
              return _Box(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: Color(0x1A0B3FB8), child: Icon(Icons.build_outlined, color: context.palette.primary)),
                  title: Text(e.title?.isNotEmpty == true ? e.title! : 'Servis', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([meta, if (e.workshopName != null) e.workshopName!, if (e.notes != null) e.notes!].where((s) => s.isNotEmpty).join('\n')),
                  trailing: e.cost == null ? null : Text(_rupiah.format(e.cost)),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

/// "Termasuk +12 km keausan karena macet dan turunan ..." for the interval row.
String ridingWearNote(({int extraKm, List<String> reasons}) wear) {
  final reasons = wear.reasons.isEmpty
      ? 'kondisi jalan'
      : wear.reasons.length == 1
          ? wear.reasons.first
          : '${wear.reasons.sublist(0, wear.reasons.length - 1).join(', ')} dan ${wear.reasons.last}';
  return 'Termasuk +${wear.extraKm} km keausan karena $reasons dari perjalanan GPS. '
      'Batasnya mengikuti interval pemakaian berat di sumber servis.';
}
