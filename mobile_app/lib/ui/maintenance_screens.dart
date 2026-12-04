import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/component_health.dart' show DiagnosisSummary, componentApplies;
import '../data/models.dart';
import '../providers/app_providers.dart';
import 'common.dart';
import 'diagnostic_screens.dart' show DiagnosticRouteArgs;
import 'motor_dashboard.dart' show AppBottomNav, AppPalette;

final _km = NumberFormat.decimalPattern('id_ID');
final _day = DateFormat('d MMM yyyy', 'id_ID');
final _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
String _enc(String v) => Uri.encodeComponent(v);

/// Diagnostic questionnaires exist only for these parts.
const diagnosableComponentCodes = {'brakes', 'engine-oil', 'battery', 'tires', 'chain-gears', 'spark-plug', 'air-filter', 'cooling-system'};

({String label, Color color, IconData icon}) statusStyle(String? status) => switch (status) {
  'overdue' => (label: 'Terlewat', color: AppPalette.danger, icon: Icons.error_outline),
  'due' => (label: 'Jatuh tempo', color: AppPalette.warning, icon: Icons.schedule),
  'upcoming' => (label: 'Sesuai jadwal', color: AppPalette.good, icon: Icons.check_circle_outline),
  _ => (label: 'Perlu data servis terakhir', color: AppPalette.muted, icon: Icons.help_outline),
};

const _statusRank = {'overdue': 0, 'due': 1, 'upcoming': 2, 'unknown': 3};

String _range(int? min, int? max, String unit) {
  if (min == null) return '';
  final a = unit == 'km' ? _km.format(min) : '$min';
  if (max == null || max == min) return '$a $unit';
  return '$a–${unit == 'km' ? _km.format(max) : '$max'} $unit';
}

/// "2.000–4.000 km atau 2–3 bulan" exactly as the source states it.
String intervalText(MaintenanceSchedule s) {
  if (s.atKm != null) return 'Sekali di ${_km.format(s.atKm)} km';
  final parts = [
    _range(s.intervalKmMin, s.intervalKmMax, 'km'),
    _range(s.intervalMonthsMin, s.intervalMonthsMax, 'bulan'),
  ].where((p) => p.isNotEmpty).toList();
  return parts.isEmpty ? 'Saat ada gejala' : 'Tiap ${parts.join(' atau ')}';
}

/// One line saying what the status is based on.
String basisText(MaintenanceSchedule s) {
  final last = s.lastServiceAt == null
      ? 'Belum ada catatan servis'
      : 'Terakhir ${_day.format(s.lastServiceAt!.toLocal())}${s.lastServiceOdometer == null ? '' : ' · ${_km.format(s.lastServiceOdometer)} km'}';
  return '$last · ${intervalText(s)}';
}

String remainingText(MaintenanceSchedule s) {
  String km(int v) => '${_km.format(v.abs())} km';
  switch (s.status) {
    case 'overdue':
      if (s.remainingKm != null && s.remainingKm! < 0) return 'Lewat ${km(s.remainingKm!)}';
      if (s.remainingDays != null && s.remainingDays! < 0) return 'Lewat ${-s.remainingDays!} hari';
      return 'Sudah melewati batas interval';
    case 'due':
      final limit = [
        if (s.overdueOdometer != null) '${_km.format(s.overdueOdometer)} km',
        if (s.overdueDate != null) _day.format(s.overdueDate!.toLocal()),
      ].join(' / ');
      return limit.isEmpty ? 'Sudah masuk rentang interval' : 'Paling lambat $limit';
    case 'upcoming':
      final parts = [
        if (s.remainingKm != null) '${km(s.remainingKm!)} lagi',
        if (s.remainingDays != null) '${s.remainingDays} hari lagi',
      ];
      return parts.isEmpty ? 'Belum jatuh tempo' : parts.join(' atau ');
    default:
      return 'Catat servis terakhir agar jadwal bisa dihitung';
  }
}

String recommendationText(MaintenanceSchedule s) => switch (s.status) {
  'overdue' => '${s.taskTitle} sekarang. Jadwalnya sudah melewati batas atas interval dari sumber.',
  'due' => '${s.taskTitle} dalam waktu dekat. Sudah masuk rentang interval dari sumber.',
  'upcoming' => 'Belum perlu tindakan. ${remainingText(s)}.',
  _ => 'Catat kapan terakhir kali "${s.taskTitle.toLowerCase()}" dilakukan agar jadwal berikutnya bisa dihitung.',
};

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16), this.border});
  final Widget child;
  final EdgeInsets padding;
  final Color? border;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: border ?? AppPalette.border)),
    child: Padding(padding: padding, child: child),
  );
}

Widget _heading(String text, {String? subtitle}) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppPalette.primaryDark)),
      if (subtitle != null) Text(subtitle, style: const TextStyle(fontSize: 12, color: AppPalette.muted)),
    ],
  ),
);

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String? status;
  @override
  Widget build(BuildContext context) {
    final style = statusStyle(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: style.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(style.label, style: TextStyle(color: style.color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

/// Honest empty state when the schedule cannot be computed (category/model without data).
class ScheduleUnavailableCard extends StatelessWidget {
  const ScheduleUnavailableCard({super.key, required this.overview});
  final ScheduleOverview overview;
  @override
  Widget build(BuildContext context) => _Card(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.menu_book_outlined, color: AppPalette.muted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Jadwal servis belum dapat dihitung', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(overview.message ?? 'Data perawatan untuk motor ini belum tersedia.', style: const TextStyle(color: AppPalette.muted)),
            ],
          ),
        ),
      ],
    ),
  );
}

class ScheduleRow extends StatelessWidget {
  const ScheduleRow({super.key, required this.schedule, this.onTap});
  final MaintenanceSchedule schedule;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final style = statusStyle(schedule.status);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(style.icon, color: style.color, size: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(schedule.taskTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(remainingText(schedule), style: TextStyle(color: style.color, fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(basisText(schedule), style: const TextStyle(color: AppPalette.muted, fontSize: 12)),
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right, color: AppPalette.muted),
          ],
        ),
      ),
    );
  }
}

Widget _sourceFooter(ScheduleOverview overview) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
  child: Text(
    'Sumber: ${overview.sourceReference ?? '-'}${overview.sourceVersion == null ? '' : ' (versi ${overview.sourceVersion})'}. '
    '${overview.heavyUseApplied ? 'Profil pemakaian berat: batas bawah interval dipakai sebagai batas terlewat. ' : ''}'
    'Selalu cek juga buku servis motor Anda.',
    style: const TextStyle(fontSize: 11, color: AppPalette.muted),
  ),
);

/// Loads the motorcycle and its schedule overview together.
Future<(Motorcycle, ScheduleOverview)> loadMotorSchedule(WidgetRef ref, String id) async {
  final repo = ref.read(motorRepositoryProvider);
  final results = await Future.wait<Object>([repo.motorcycle(id), repo.scheduleOverview(id)]);
  return (results[0] as Motorcycle, results[1] as ScheduleOverview);
}

abstract class _ReloadingState<T extends ConsumerStatefulWidget, D> extends ConsumerState<T> {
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
// Jadwal Servis
// ---------------------------------------------------------------------------

class ServiceScheduleScreen extends ConsumerStatefulWidget {
  const ServiceScheduleScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ServiceScheduleScreen> createState() => _ServiceScheduleScreenState();
}

class _ServiceScheduleScreenState extends _ReloadingState<ServiceScheduleScreen, (Motorcycle, ScheduleOverview)> {
  @override
  Future<(Motorcycle, ScheduleOverview)> load() => loadMotorSchedule(ref, widget.id);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Jadwal Servis', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: AppPalette.background),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => open('/motorcycles/${_enc(widget.id)}/service/new'),
      icon: const Icon(Icons.add_task),
      label: const Text('Catat servis'),
    ),
    body: FutureBuilder<(Motorcycle, ScheduleOverview)>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView(message: 'Menghitung jadwal...');
        if (snapshot.hasError) return errorView(snapshot.error!, reload);
        final (motor, overview) = snapshot.data!;
        final motorPath = '/motorcycles/${_enc(widget.id)}';
        if (!overview.reliable) {
          return ListView(padding: const EdgeInsets.all(20), children: [ScheduleUnavailableCard(overview: overview)]);
        }
        Widget section(String title, String status, {String? subtitle}) {
          final items = overview.schedules.where((s) => s.status == status).toList();
          if (items.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heading('$title (${items.length})', subtitle: subtitle),
              _Card(
                padding: EdgeInsets.zero,
                border: status == 'overdue' ? AppPalette.danger.withValues(alpha: 0.4) : null,
                child: Column(children: [
                  for (final s in items) ...[
                    ScheduleRow(schedule: s, onTap: s.componentId == null ? null : () => open('$motorPath/components/${_enc(s.componentId!)}')),
                    if (s != items.last) const Divider(height: 1, indent: 50),
                  ],
                ]),
              ),
            ],
          );
        }
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
            children: [
              Text('${motor.title} · ${_km.format(motor.odometerKm ?? 0)} km', style: const TextStyle(color: AppPalette.muted)),
              section('Terlewat', 'overdue'),
              section('Jatuh tempo', 'due'),
              section('Berikutnya', 'upcoming'),
              section('Perlu data servis terakhir', 'unknown', subtitle: 'Sistem tidak menebak kapan servis terakhir dilakukan.'),
              if (overview.symptomChecks.isNotEmpty) ...[
                _heading('Cek saat ada gejala'),
                _Card(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final s in overview.symptomChecks)
                      ListTile(
                        leading: const Icon(Icons.visibility_outlined, color: AppPalette.primary),
                        title: Text(s.title),
                        subtitle: Text(s.signs ?? 'Saat ada gejala'),
                        onTap: s.componentId == null ? null : () => open('$motorPath/components/${_enc(s.componentId!)}'),
                      ),
                  ]),
                ),
              ],
              if (overview.notes.any((s) => s.missingFacts.isNotEmpty)) ...[
                _heading('Lengkapi data motor', subtitle: 'Tugas ini baru bisa dijadwalkan setelah data motor diisi.'),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final s in overview.notes.where((s) => s.missingFacts.isNotEmpty))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text('• ${s.taskTitle} (${intervalText(s).toLowerCase()}): isi ${s.missingFacts.join(' dan ')}.', style: const TextStyle(fontSize: 13)),
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Ubah data motor'),
                          onPressed: () => open('$motorPath/edit'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (overview.notes.any((s) => s.missingFacts.isEmpty)) ...[
                _heading('Sesuai tipe komponen motor Anda', subtitle: 'Tidak dijadwalkan karena tergantung tipe komponen.'),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final s in overview.notes.where((s) => s.missingFacts.isEmpty))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text('• ${s.taskTitle} (${intervalText(s).toLowerCase()}): ${s.sourceNote ?? ''}', style: const TextStyle(fontSize: 13)),
                        ),
                    ],
                  ),
                ),
              ],
              _sourceFooter(overview),
            ],
          ),
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Komponen
// ---------------------------------------------------------------------------

/// Parts of the motorcycle with their most urgent scheduled task.
class ComponentSummary {
  ComponentSummary(this.componentId, this.name, this.group, this.description, this.tasks);
  final String componentId;
  final String name;
  final String group;
  final String? description;
  final List<MaintenanceSchedule> tasks;

  MaintenanceSchedule? get mostUrgent {
    final scheduled = tasks.where((t) => t.atKm == null || t.status != null).toList()
      ..sort((a, b) => (_statusRank[a.status] ?? 4).compareTo(_statusRank[b.status] ?? 4));
    return scheduled.firstOrNull;
  }

  DateTime? get lastServiceAt => tasks.map((t) => t.lastServiceAt).whereType<DateTime>().fold<DateTime?>(
        null, (latest, d) => latest == null || d.isAfter(latest) ? d : latest);
}

const groupOrder = ['Mesin', 'CVT & transmisi', 'Kopling & transmisi', 'Penggerak roda', 'Rem', 'Kelistrikan', 'Roda & suspensi', 'Pendingin', 'Servis berkala'];

List<ComponentSummary> summarizeComponents(ScheduleOverview overview) {
  final byId = <String, ComponentSummary>{};
  for (final s in [...overview.schedules, ...overview.symptomChecks, ...overview.notes]) {
    final id = s.componentId;
    if (id == null) continue;
    byId.putIfAbsent(id, () => ComponentSummary(id, s.title, s.componentGroup ?? 'Lainnya', s.componentDescription, [])).tasks.add(s);
  }
  final list = byId.values.toList()
    ..sort((a, b) {
      final g = (groupOrder.indexOf(a.group) == -1 ? 99 : groupOrder.indexOf(a.group))
          .compareTo(groupOrder.indexOf(b.group) == -1 ? 99 : groupOrder.indexOf(b.group));
      return g != 0 ? g : a.name.compareTo(b.name);
    });
  return list;
}

class ComponentsScreen extends ConsumerStatefulWidget {
  const ComponentsScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ComponentsScreen> createState() => _ComponentsScreenState();
}

class _ComponentsScreenState extends _ReloadingState<ComponentsScreen, (Motorcycle, ScheduleOverview)> {
  List<DiagnosticCatalogComponent> _catalog = const [];

  @override
  Future<(Motorcycle, ScheduleOverview)> load() async {
    final result = await loadMotorSchedule(ref, widget.id);
    if (!result.$2.reliable) {
      // Without schedule data the parts list still shows (with no status), so details and AI stay reachable.
      final all = await ref.read(motorRepositoryProvider).diagnosticComponents().catchError((_) => <DiagnosticCatalogComponent>[]);
      _catalog = all.where((c) => componentApplies(c, result.$1)).toList();
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Komponen Motor', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: AppPalette.background),
    body: FutureBuilder<(Motorcycle, ScheduleOverview)>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, reload);
        final (_, overview) = snapshot.data!;
        if (!overview.reliable) {
          return ListView(padding: const EdgeInsets.all(20), children: [
            ScheduleUnavailableCard(overview: overview),
            if (_catalog.isNotEmpty) ...[
              _heading('Komponen'),
              _Card(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final c in _catalog)
                    ListTile(
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Jadwal belum dapat dihitung', style: TextStyle(fontSize: 12, color: AppPalette.muted)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => open('/motorcycles/${_enc(widget.id)}/components/${_enc(c.id)}'),
                    ),
                ]),
              ),
            ],
          ]);
        }
        final components = summarizeComponents(overview);
        final groups = <String, List<ComponentSummary>>{};
        for (final c in components) {
          groups.putIfAbsent(c.group, () => []).add(c);
        }
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              for (final entry in groups.entries) ...[
                _heading(entry.key),
                _Card(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final c in entry.value) ...[
                      ListTile(
                        title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (c.description != null) Text(c.description!, style: const TextStyle(fontSize: 12)),
                            const SizedBox(height: 4),
                            Text(
                              c.mostUrgent?.status == null
                                  ? 'Cek saat ada gejala'
                                  : c.mostUrgent!.status == 'unknown'
                                      ? 'Belum ada catatan servis'
                                      : '${c.mostUrgent!.taskTitle}: ${remainingText(c.mostUrgent!)}',
                              style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                            ),
                          ],
                        ),
                        trailing: c.mostUrgent?.status == null ? null : StatusChip(c.mostUrgent!.status),
                        onTap: () => open('/motorcycles/${_enc(widget.id)}/components/${_enc(c.componentId)}'),
                      ),
                      if (c != entry.value.last) const Divider(height: 1, indent: 16),
                    ],
                  ]),
                ),
              ],
              _sourceFooter(overview),
            ],
          ),
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Detail Perawatan
// ---------------------------------------------------------------------------

class MaintenanceDetailScreen extends ConsumerStatefulWidget {
  const MaintenanceDetailScreen({super.key, required this.motorcycleId, required this.componentId});
  final String motorcycleId;
  final String componentId;
  @override
  ConsumerState<MaintenanceDetailScreen> createState() => _MaintenanceDetailScreenState();
}

class _MaintenanceDetailScreenState
    extends _ReloadingState<MaintenanceDetailScreen, (Motorcycle, ScheduleOverview, List<MaintenanceRecord>)> {
  bool _starting = false;
  DiagnosisSummary? _diagnosis;
  DiagnosticCatalogComponent? _catalog;

  @override
  Future<(Motorcycle, ScheduleOverview, List<MaintenanceRecord>)> load() async {
    final repo = ref.read(motorRepositoryProvider);
    final (motor, overview) = await loadMotorSchedule(ref, widget.motorcycleId);
    final records = await repo.maintenanceRecords(widget.motorcycleId);
    // Latest real diagnosis for this part (AI Inspeksi card); optional, never blocks the page.
    final catalog = await repo.diagnosticComponents().catchError((_) => <DiagnosticCatalogComponent>[]);
    final history = await repo.diagnosticHistory().catchError((_) => <Map<String, dynamic>>[]);
    _catalog = catalog.where((c) => c.id == widget.componentId).firstOrNull;
    final summaries = history
        .where((h) => '${h['motorcycleId']}' == widget.motorcycleId && '${h['componentId']}' == widget.componentId)
        .map(DiagnosisSummary.fromHistoryEntry)
        .whereType<DiagnosisSummary>()
        .toList()
      ..sort((a, b) => (b.completedAt ?? DateTime(0)).compareTo(a.completedAt ?? DateTime(0)));
    _diagnosis = summaries.firstOrNull;
    return (motor, overview, records);
  }

  Future<void> _startInspection(Motorcycle motor, DiagnosticCatalogComponent catalog) async {
    final component = DiagnosticComponent.forCatalog(catalog)?.bind(catalog);
    if (component == null) {
      showError(context, StateError('Belum ada daftar pertanyaan untuk komponen ini.'));
      return;
    }
    setState(() => _starting = true);
    try {
      final session = await ref.read(motorRepositoryProvider).startDiagnostic(motor.id, catalog.id);
      if (!mounted) return;
      await context.push('/diagnostics/interview/${_enc(catalog.code)}', extra: DiagnosticRouteArgs(motor, component, session));
      if (mounted) reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Detail Perawatan', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: AppPalette.background),
    bottomNavigationBar: const AppBottomNav(index: 1),
    body: FutureBuilder<(Motorcycle, ScheduleOverview, List<MaintenanceRecord>)>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, reload);
        final (motor, overview, records) = snapshot.data!;
        final component = summarizeComponents(overview).where((c) => c.componentId == widget.componentId).firstOrNull;
        if (component == null) {
          final catalog = _catalog;
          return ListView(padding: const EdgeInsets.all(20), children: [
            if (catalog != null) ...[
              Text(catalog.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppPalette.primaryDark)),
              const SizedBox(height: 12),
            ],
            overview.reliable
                ? const _Card(child: Text('Komponen ini tidak termasuk perawatan untuk motor ini.'))
                : ScheduleUnavailableCard(overview: overview),
            if (catalog != null && diagnosableComponentCodes.contains(catalog.code)) ...[
              const SizedBox(height: 12),
              _AiInspectionCard(diagnosis: _diagnosis, starting: _starting, onStart: () => _startInspection(motor, catalog)),
            ],
          ]);
        }
        final scheduled = component.tasks.where((t) => t.status != null || t.atKm != null).toList()
          ..sort((a, b) => (_statusRank[a.status] ?? 4).compareTo(_statusRank[b.status] ?? 4));
        final urgent = component.mostUrgent;
        final history = records.where((r) => r.items.any((i) => i.componentId == widget.componentId)).toList();
        final code = component.tasks.firstOrNull?.componentCode;
        final recordPath = '/motorcycles/${_enc(widget.motorcycleId)}/service/new?component=${_enc(widget.componentId)}'
            '${urgent?.task == null ? '' : '&task=${urgent!.task}'}';
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text(component.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppPalette.primaryDark)),
              Text(component.group, style: const TextStyle(color: AppPalette.muted)),
              if (component.description != null) ...[
                const SizedBox(height: 8),
                Text(component.description!),
              ],
              if (urgent != null && urgent.status != null) ...[
                const SizedBox(height: 16),
                _Card(
                  border: statusStyle(urgent.status).color.withValues(alpha: 0.5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(statusStyle(urgent.status).icon, color: statusStyle(urgent.status).color),
                      const SizedBox(width: 12),
                      Expanded(child: Text(recommendationText(urgent), style: const TextStyle(fontWeight: FontWeight.w600))),
                    ],
                  ),
                ),
              ],
              if (scheduled.isNotEmpty) ...[
                _heading('Kebutuhan perawatan'),
                _Card(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final t in scheduled) ...[
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(child: Text(t.taskTitle, style: const TextStyle(fontWeight: FontWeight.w700))),
                              StatusChip(t.status),
                            ]),
                            const SizedBox(height: 6),
                            Text(intervalText(t), style: const TextStyle(fontSize: 13)),
                            Text(remainingText(t), style: TextStyle(fontSize: 13, color: statusStyle(t.status).color, fontWeight: FontWeight.w600)),
                            Text(basisText(t), style: const TextStyle(fontSize: 12, color: AppPalette.muted)),
                          ],
                        ),
                      ),
                      if (t != scheduled.last) const Divider(height: 1),
                    ],
                  ]),
                ),
              ],
              if (component.tasks.any((t) => t.signs != null)) ...[
                _heading('Tanda harus segera diperiksa'),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final signs in component.tasks.map((t) => t.signs).whereType<String>().toSet())
                        Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $signs')),
                    ],
                  ),
                ),
              ],
              _heading('Riwayat servis komponen ini'),
              if (history.isEmpty)
                const _Card(child: Text('Belum ada catatan servis untuk komponen ini.'))
              else
                _Card(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final r in history.take(10))
                      ListTile(
                        leading: const Icon(Icons.build_circle_outlined, color: AppPalette.primary),
                        title: Text(r.items.where((i) => i.componentId == widget.componentId).map((i) => i.name).join(', ')),
                        subtitle: Text([
                          if (r.date != null) _day.format(r.date!.toLocal()),
                          if (r.odometerKm != null) '${_km.format(r.odometerKm)} km',
                        ].join(' · ')),
                        trailing: r.cost == null ? null : Text(_rupiah.format(r.cost)),
                      ),
                  ]),
                ),
              if (code != null && diagnosableComponentCodes.contains(code) && _catalog != null) ...[
                const SizedBox(height: 12),
                _AiInspectionCard(diagnosis: _diagnosis, starting: _starting, onStart: () => _startInspection(motor, _catalog!)),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppPalette.primary, minimumSize: const Size.fromHeight(50)),
                onPressed: () => open(recordPath),
                icon: const Icon(Icons.add_task),
                label: const Text('Catat servis'),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Sumber: ${component.tasks.first.sourceReference ?? '-'}${component.tasks.first.sourceVersion == null ? '' : ' (versi ${component.tasks.first.sourceVersion})'}',
                  style: const TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Catat Servis
// ---------------------------------------------------------------------------

class RecordServiceScreen extends ConsumerStatefulWidget {
  const RecordServiceScreen({super.key, required this.motorcycleId, this.componentId, this.task});
  final String motorcycleId;
  final String? componentId;
  final String? task;
  @override
  ConsumerState<RecordServiceScreen> createState() => _RecordServiceScreenState();
}

class _RecordServiceScreenState extends _ReloadingState<RecordServiceScreen, (Motorcycle, ScheduleOverview)> {
  final _selected = <String>{};
  final _km = TextEditingController();
  final _cost = TextEditingController();
  final _workshop = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();
  bool _busy = false;
  bool _initialised = false;

  @override
  Future<(Motorcycle, ScheduleOverview)> load() => loadMotorSchedule(ref, widget.motorcycleId);

  @override
  void dispose() {
    _km.dispose();
    _cost.dispose();
    _workshop.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _key(MaintenanceSchedule s) => '${s.componentId}|${s.task}';

  void _init(Motorcycle motor, List<MaintenanceSchedule> tasks) {
    if (_initialised) return;
    _initialised = true;
    _km.text = '${motor.odometerKm ?? ''}';
    for (final t in tasks) {
      if (t.componentId == widget.componentId && (widget.task == null || t.task == widget.task)) {
        _selected.add(_key(t));
        if (widget.task == null) break;
      }
    }
  }

  Future<void> _save(Motorcycle motor, List<MaintenanceSchedule> tasks) async {
    final chosen = tasks.where((t) => _selected.contains(_key(t))).toList();
    if (chosen.isEmpty) {
      showError(context, StateError('Pilih minimal satu pekerjaan servis.'));
      return;
    }
    final km = int.tryParse(_km.text.trim());
    if (km == null || km < 0) {
      showError(context, StateError('Isi odometer saat servis.'));
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(motorRepositoryProvider);
      // The API only accepts a service at or below the current odometer; move the odometer first when it is higher.
      if (km > (motor.odometerKm ?? 0)) await repo.recordOdometer(motor.id, km);
      final cost = num.tryParse(_cost.text.trim());
      await repo.createMaintenanceRecord(motor.id, {
        'type': chosen.any((t) => t.task == 'replace') ? 'replacement' : 'maintenance',
        'performedAt': _date.toIso8601String(),
        'odometerValue': km,
        if (cost != null) 'cost': cost,
        if (_workshop.text.trim().isNotEmpty) 'workshopName': _workshop.text.trim(),
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
        'items': [
          for (final t in chosen)
            {'componentId': t.componentId, 'task': t.task, 'itemName': t.taskTitle, 'action': t.task ?? 'service'},
        ],
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Servis tersimpan. Jadwal berikutnya sudah diperbarui.')));
      context.pop(true);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Catat Servis', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: AppPalette.background),
    body: FutureBuilder<(Motorcycle, ScheduleOverview)>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, reload);
        final (motor, overview) = snapshot.data!;
        if (!overview.reliable) {
          return ListView(padding: const EdgeInsets.all(20), children: [
            ScheduleUnavailableCard(overview: overview),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => context.pushReplacement('/motorcycles/${_enc(widget.motorcycleId)}/maintenance'),
              icon: const Icon(Icons.edit_note),
              label: const Text('Catat servis umum'),
            ),
          ]);
        }
        final tasks = [...overview.schedules.where((s) => s.task != null && s.atKm == null), ...overview.notes, ...overview.symptomChecks]
          ..sort((a, b) => a.taskTitle.compareTo(b.taskTitle));
        _init(motor, tasks);
        final groups = <String, List<MaintenanceSchedule>>{};
        for (final t in tasks) {
          groups.putIfAbsent(t.componentGroup ?? 'Lainnya', () => []).add(t);
        }
        final orderedGroups = groups.keys.toList()
          ..sort((a, b) => (groupOrder.indexOf(a) == -1 ? 99 : groupOrder.indexOf(a)).compareTo(groupOrder.indexOf(b) == -1 ? 99 : groupOrder.indexOf(b)));
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            _Card(
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today, color: AppPalette.primary),
                    title: const Text('Tanggal servis'),
                    subtitle: Text(_day.format(_date)),
                    onTap: () async {
                      final picked = await showDatePicker(context: context, firstDate: DateTime(1990), lastDate: DateTime.now(), initialDate: _date);
                      if (picked != null) setState(() => _date = picked);
                    },
                  ),
                  TextField(controller: _km, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Odometer saat servis (km)')),
                ],
              ),
            ),
            _heading('Pekerjaan yang dilakukan', subtitle: '${_selected.length} dipilih'),
            for (final g in orderedGroups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                child: Text(g, style: const TextStyle(fontWeight: FontWeight.w700, color: AppPalette.muted)),
              ),
              _Card(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final t in groups[g]!)
                    CheckboxListTile(
                      value: _selected.contains(_key(t)),
                      title: Text(t.taskTitle),
                      subtitle: Text(intervalText(t), style: const TextStyle(fontSize: 12)),
                      onChanged: (v) => setState(() => v == true ? _selected.add(_key(t)) : _selected.remove(_key(t))),
                    ),
                ]),
              ),
            ],
            _heading('Detail (opsional)'),
            _Card(
              child: Column(children: [
                TextField(controller: _cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Biaya (Rp)')),
                const SizedBox(height: 10),
                TextField(controller: _workshop, decoration: const InputDecoration(labelText: 'Bengkel')),
                const SizedBox(height: 10),
                TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Catatan')),
              ]),
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppPalette.primary, minimumSize: const Size.fromHeight(50)),
              onPressed: _busy ? null : () => _save(motor, tasks),
              child: _busy ? const CircularProgressIndicator() : const Text('Simpan servis'),
            ),
          ],
        );
      },
    ),
  );
}

String _updatedText(DateTime? at) {
  if (at == null) return 'Belum ada pemeriksaan';
  final local = at.toLocal();
  final now = DateTime.now();
  final sameDay = local.year == now.year && local.month == now.month && local.day == now.day;
  return sameDay ? 'Hari ini, ${DateFormat('HH:mm').format(local)}' : _day.format(local);
}

/// "AI Inspeksi" card from the reference design, filled only with a real saved diagnosis.
class _AiInspectionCard extends StatelessWidget {
  const _AiInspectionCard({required this.diagnosis, required this.starting, required this.onStart});
  final DiagnosisSummary? diagnosis;
  final bool starting;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final d = diagnosis;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppPalette.primary, borderRadius: BorderRadius.circular(6)),
              child: const Text('AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            const Expanded(child: Text('AI Inspeksi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            if (d != null) ...[
              const Text('Selesai', style: TextStyle(color: AppPalette.good, fontSize: 12)),
              const SizedBox(width: 4),
              const Icon(Icons.check_circle, color: AppPalette.good, size: 18),
            ],
          ]),
          const SizedBox(height: 12),
          if (d == null)
            const Text('Belum ada pemeriksaan untuk komponen ini. Jawab beberapa pertanyaan gejala untuk mendapatkan persentase kondisi dan rekomendasi.')
          else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppPalette.primary.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.smart_toy_outlined, color: AppPalette.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(d.summary ?? 'Hasil pemeriksaan tersimpan.', style: const TextStyle(color: AppPalette.primaryDark))),
                ],
              ),
            ),
            if (d.symptoms.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(d.aiExplanation ? 'Hasil Analisis AI' : 'Temuan dari jawaban', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              for (final symptom in d.symptoms.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.check_circle, color: AppPalette.good, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(symptom)),
                  ]),
                ),
            ],
            if (d.recommendation != null) ...[
              const SizedBox(height: 10),
              const Text('Rekomendasi', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(d.recommendation!),
            ],
            const SizedBox(height: 8),
            Text(
              '${d.aiExplanation ? 'Penjelasan oleh AI' : 'Tanpa analisis AI'} • ${_updatedText(d.completedAt)} • pemeriksaan awal, bukan diagnosis mekanik',
              style: const TextStyle(fontSize: 11, color: AppPalette.muted),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: starting ? null : onStart,
            icon: const Icon(Icons.health_and_safety_outlined),
            label: Text(d == null ? 'Periksa sekarang' : 'Periksa ulang'),
          ),
        ],
      ),
    );
  }
}

