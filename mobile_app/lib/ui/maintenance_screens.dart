import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../providers/app_providers.dart';
import 'common.dart';
import 'app_theme.dart';

final _km = NumberFormat.decimalPattern('id_ID');
final _day = DateFormat('d MMM yyyy', 'id_ID');
String _enc(String v) => Uri.encodeComponent(v);

({String label, Color color, IconData icon}) statusStyle(BuildContext context, String? status) => switch (status) {
  'overdue' => (label: 'Terlewat', color: context.palette.danger, icon: Icons.error_outline),
  'due' => (label: 'Jatuh tempo', color: context.palette.warning, icon: Icons.schedule),
  'upcoming' => (label: 'Sesuai jadwal', color: context.palette.good, icon: Icons.check_circle_outline),
  _ => (label: 'Perlu data servis terakhir', color: context.palette.muted, icon: Icons.help_outline),
};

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
    color: context.palette.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: border ?? context.palette.border)),
    child: Padding(padding: padding, child: child),
  );
}

Widget _heading(String text, {String? subtitle}) => Builder(builder: (context) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.palette.heading)),
      if (subtitle != null) Text(subtitle, style: TextStyle(fontSize: 12, color: context.palette.muted)),
    ],
  ),
));

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String? status;
  @override
  Widget build(BuildContext context) {
    final style = statusStyle(context, status);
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
        Icon(Icons.menu_book_outlined, color: context.palette.muted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Jadwal servis belum dapat dihitung', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(overview.message ?? 'Data perawatan untuk motor ini belum tersedia.', style: TextStyle(color: context.palette.muted)),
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
    final style = statusStyle(context, schedule.status);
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
                  Text(basisText(schedule), style: TextStyle(color: context.palette.muted, fontSize: 12)),
                ],
              ),
            ),
            if (onTap != null) Icon(Icons.chevron_right, color: context.palette.muted),
          ],
        ),
      ),
    );
  }
}

Widget _sourceFooter(ScheduleOverview overview) => Builder(builder: (context) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
  child: Text(
    'Sumber: ${overview.sourceReference ?? '-'}${overview.sourceVersion == null ? '' : ' (versi ${overview.sourceVersion})'}. '
    '${overview.heavyUseApplied ? 'Profil pemakaian berat: batas bawah interval dipakai sebagai batas terlewat. ' : ''}'
    'Selalu cek juga buku servis motor Anda.',
    style: TextStyle(fontSize: 11, color: context.palette.muted),
  ),
));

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
    backgroundColor: context.palette.background,
    appBar: AppBar(title: const Text('Jadwal Servis', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: context.palette.background),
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
                border: status == 'overdue' ? context.palette.danger.withValues(alpha: 0.4) : null,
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
              Text('${motor.title} · ${_km.format(motor.odometerKm ?? 0)} km', style: TextStyle(color: context.palette.muted)),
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
                        leading: Icon(Icons.visibility_outlined, color: context.palette.primary),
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

/// Display order of component groups (Jadwal Servis, Catat Servis, Semua Komponen).
const groupOrder = ['Mesin', 'CVT & transmisi', 'Kopling & transmisi', 'Penggerak roda', 'Rem', 'Kelistrikan', 'Roda & suspensi', 'Pendingin', 'Servis berkala'];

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
    backgroundColor: context.palette.background,
    appBar: AppBar(title: const Text('Catat Servis', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: context.palette.background),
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
                    leading: Icon(Icons.calendar_today, color: context.palette.primary),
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
                child: Text(g, style: TextStyle(fontWeight: FontWeight.w700, color: context.palette.muted)),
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
              style: FilledButton.styleFrom(backgroundColor: context.palette.primary, minimumSize: const Size.fromHeight(50)),
              onPressed: _busy ? null : () => _save(motor, tasks),
              child: _busy ? const CircularProgressIndicator() : const Text('Simpan servis'),
            ),
          ],
        );
      },
    ),
  );
}
