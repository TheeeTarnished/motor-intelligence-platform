import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/component_health.dart';
import '../data/models.dart';
import '../providers/app_providers.dart';
import 'common.dart';
import 'diagnostic_screens.dart' show DiagnosticRouteArgs;

/// Visual language of the redesign: white surfaces, navy/blue accent, green/orange/red status.
class AppPalette {
  static const primary = Color(0xFF0B3FB8);
  static const primaryDark = Color(0xFF082F8C);
  static const background = Color(0xFFF4F6FB);
  static const good = Color(0xFF16A34A);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFDC2626);
  static const muted = Color(0xFF6B7280);
  static const border = Color(0xFFE5E9F2);
}

final _km = NumberFormat.decimalPattern('id_ID');
final _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
final _day = DateFormat('d MMM yyyy', 'id_ID');
const _motorImage = 'assets/images/motorcycles/motorcycle_01.png';

String _enc(String value) => Uri.encodeComponent(value);

/// Status shown for a schedule. Colours follow the sourced due point only;
/// no "good/warning" thresholds are invented while they are undecided.
({String label, Color color, IconData icon}) scheduleStatus(MaintenanceSchedule schedule) {
  switch (schedule.status) {
    case 'overdue':
      return (label: 'Lewat jadwal', color: AppPalette.danger, icon: Icons.error_outline);
    case 'due':
      return (label: 'Jatuh tempo', color: AppPalette.warning, icon: Icons.schedule);
    case 'upcoming':
      return (label: 'Belum jatuh tempo', color: AppPalette.good, icon: Icons.check_circle_outline);
    default:
      return (label: 'Belum ada riwayat servis', color: AppPalette.muted, icon: Icons.help_outline);
  }
}

IconData componentIcon(String? code, String title) {
  final text = '${code ?? ''} $title'.toLowerCase();
  if (text.contains('oil') || text.contains('oli')) return Icons.water_drop_outlined;
  if (text.contains('brake') || text.contains('rem')) return Icons.album_outlined;
  if (text.contains('tire') || text.contains('ban')) return Icons.trip_origin;
  if (text.contains('battery') || text.contains('aki')) return Icons.battery_charging_full;
  if (text.contains('chain') || text.contains('rantai')) return Icons.link;
  if (text.contains('spark') || text.contains('busi')) return Icons.bolt;
  if (text.contains('filter')) return Icons.grid_view;
  if (text.contains('cool') || text.contains('pendingin')) return Icons.ac_unit;
  return Icons.settings_outlined;
}

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.index});
  final int index;

  @override
  Widget build(BuildContext context) => NavigationBar(
    selectedIndex: index,
    backgroundColor: Colors.white,
    indicatorColor: AppPalette.primary.withValues(alpha: 0.12),
    onDestinationSelected: (value) {
      if (value == index) return;
      context.go(const ['/home', '/motorcycles', '/profile'][value]);
    },
    destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: AppPalette.primary), label: 'Beranda'),
      NavigationDestination(icon: Icon(Icons.two_wheeler_outlined), selectedIcon: Icon(Icons.two_wheeler, color: AppPalette.primary), label: 'Motor'),
      NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: AppPalette.primary), label: 'Profil'),
    ],
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(16), this.borderColor});
  final Widget child;
  final EdgeInsets padding;
  final Color? borderColor;

  @override
  // A Material (not a decorated Container) so ListTile ink and backgrounds paint correctly.
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: borderColor ?? AppPalette.border),
    ),
    child: Padding(padding: padding, child: child),
  );
}

Widget _sectionLabel(String text, {Widget? trailing}) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
  child: Row(
    children: [
      Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppPalette.primaryDark))),
      ?trailing,
    ],
  ),
);

class _ConditionRing extends StatelessWidget {
  const _ConditionRing({required this.percent, required this.color});
  final int? percent;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 30,
    height: 30,
    child: CircularProgressIndicator(
      value: percent == null ? 0 : percent! / 100,
      strokeWidth: 4,
      color: color,
      backgroundColor: color.withValues(alpha: 0.15),
    ),
  );
}

/// Data for one motorcycle shown on the home and "Motor Saya" screens.
class _MotorBundle {
  _MotorBundle(this.motor, this.schedules, this.checklist, this.components);
  final Motorcycle motor;
  final ScheduleOverview schedules;
  final WeeklyChecklist? checklist;
  final List<ComponentHealth> components;

  int? get score => motorScore(components);
  DateTime? get updatedAt => components.map((c) => c.updatedAt).whereType<DateTime>().fold<DateTime?>(
        null, (latest, d) => latest == null || d.isAfter(latest) ? d : latest);
}

Future<_MotorBundle> _loadBundle(WidgetRef ref, Motorcycle motor) async {
  final repo = ref.read(motorRepositoryProvider);
  final results = await Future.wait<Object?>([
    repo.scheduleOverview(motor.id),
    repo.weeklyChecklist(motor.id).then<Object?>((value) => value, onError: (_) => null),
    repo.diagnosticComponents().then<Object?>((value) => value, onError: (_) => <DiagnosticCatalogComponent>[]),
    repo.diagnosticHistory().then<Object?>((value) => value, onError: (_) => <Map<String, dynamic>>[]),
  ]);
  final overview = results[0]! as ScheduleOverview;
  return _MotorBundle(
    motor,
    overview,
    results[1] as WeeklyChecklist?,
    buildComponentHealth(
      motor: motor,
      catalog: results[2]! as List<DiagnosticCatalogComponent>,
      schedules: overview.schedules,
      history: results[3]! as List<Map<String, dynamic>>,
    ),
  );
}

({String label, Color color}) healthStyle(HealthStatus status) => switch (status) {
  HealthStatus.good => (label: 'Baik', color: AppPalette.good),
  HealthStatus.replaceSoon => (label: 'Perlu Diperiksa', color: AppPalette.warning),
  HealthStatus.replaceNow => (label: 'Perlu Diganti', color: AppPalette.danger),
  HealthStatus.unknown => (label: 'Belum dinilai', color: AppPalette.muted),
};

String _scoreLabel(int score) => switch (statusForPercent(score)) {
  HealthStatus.good => 'BAIK',
  HealthStatus.replaceSoon => 'PERLU PERHATIAN',
  _ => 'PERLU TINDAKAN',
};

String _updatedText(DateTime? at) {
  if (at == null) return 'Belum ada pemeriksaan';
  final local = at.toLocal();
  final now = DateTime.now();
  final sameDay = local.year == now.year && local.month == now.month && local.day == now.day;
  return sameDay ? 'Hari ini, ${DateFormat('HH:mm').format(local)}' : _day.format(local);
}

// ---------------------------------------------------------------------------
// Beranda
// ---------------------------------------------------------------------------

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeData {
  _HomeData(this.motorcycles, this.bundle, this.unread);
  final List<Motorcycle> motorcycles;
  final _MotorBundle? bundle;
  final int unread;
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late Future<_HomeData> _future;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_HomeData> _load() async {
    final repo = ref.read(motorRepositoryProvider);
    final motorcycles = await repo.motorcycles();
    final notifications = await repo.notifications().catchError((_) => <AppNotification>[]);
    final selected = motorcycles.where((m) => m.id == _selectedId).firstOrNull ?? motorcycles.firstOrNull;
    final bundle = selected == null ? null : await _loadBundle(ref, selected);
    return _HomeData(motorcycles, bundle, notifications.where((n) => !n.read).length);
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    await next;
  }

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).whenOrNull(data: (u) => u);
    final firstName = (user?.name?.trim().isNotEmpty == true ? user!.name! : 'Pengendara').split(' ').first;
    return Scaffold(
      backgroundColor: AppPalette.background,
      bottomNavigationBar: const AppBottomNav(index: 0),
      body: SafeArea(
        child: FutureBuilder<_HomeData>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return loadingView(message: 'Memuat beranda...');
            if (snapshot.hasError) return errorView(snapshot.error!, _reload);
            final data = snapshot.data!;
            final bundle = data.bundle;
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Menu',
                        onPressed: () => _showMenu(context),
                        icon: const Icon(Icons.menu, size: 28),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Notifikasi',
                        onPressed: () => _open('/notifications'),
                        icon: Badge(
                          isLabelVisible: data.unread > 0,
                          label: Text('${data.unread}'),
                          child: const Icon(Icons.notifications_none, size: 28),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Halo, $firstName', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppPalette.primaryDark)),
                  const SizedBox(height: 2),
                  const Text('Selamat datang kembali!', style: TextStyle(color: AppPalette.muted)),
                  const SizedBox(height: 18),
                  if (bundle == null)
                    _EmptyMotorCard(onAdd: () => _open('/motorcycles/new'))
                  else ...[
                    if (data.motorcycles.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Wrap(
                          spacing: 8,
                          children: data.motorcycles
                              .map((m) => ChoiceChip(
                                    label: Text(m.title),
                                    selected: m.id == bundle.motor.id,
                                    onSelected: (_) {
                                      _selectedId = m.id;
                                      _reload();
                                    },
                                  ))
                              .toList(),
                        ),
                      ),
                    _ConditionSummaryCard(bundle: bundle, onTap: () => _open('/motorcycles/${_enc(bundle.motor.id)}')),
                    _sectionLabel('Ringkasan Komponen'),
                    _ComponentSummaryList(bundle: bundle, onOpen: _open),
                    const SizedBox(height: 16),
                    _RecommendationCard(bundle: bundle, onOpen: _open),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _showMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget item(IconData icon, String label, String path) => ListTile(
          leading: Icon(icon, color: AppPalette.primary),
          title: Text(label),
          onTap: () {
            Navigator.pop(sheetContext);
            _open(path);
          },
        );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              item(Icons.health_and_safety_outlined, 'Pemeriksaan komponen (AI)', '/diagnostics'),
              item(Icons.history, 'Riwayat pemeriksaan', '/diagnostics/history'),
              item(Icons.notifications_none, 'Notifikasi', '/notifications'),
              item(Icons.add, 'Tambah motor', '/motorcycles/new'),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyMotorCard extends StatelessWidget {
  const _EmptyMotorCard({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Belum ada motor', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('Tambahkan motor untuk mulai mencatat odometer, perawatan, dan biaya.'),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: const Text('Tambah motor')),
      ],
    ),
  );
}

class _ConditionSummaryCard extends StatelessWidget {
  const _ConditionSummaryCard({required this.bundle, required this.onTap});
  final _MotorBundle bundle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final score = bundle.score;
    final color = score == null ? AppPalette.muted : healthStyle(statusForPercent(score)).color;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: _Panel(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Kondisi Motor', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text(score == null ? 'BELUM DINILAI' : _scoreLabel(score),
                      style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18)),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: score == null ? '—' : '$score', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: Colors.black87)),
                    const TextSpan(text: '/100', style: TextStyle(fontSize: 18, color: AppPalette.primary, fontWeight: FontWeight.w600)),
                  ])),
                  const SizedBox(height: 8),
                  const Text('Terakhir diperbarui', style: TextStyle(fontSize: 12, color: AppPalette.muted)),
                  Text(_updatedText(bundle.updatedAt), style: const TextStyle(fontSize: 12, color: AppPalette.muted)),
                  if (score == null)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('Periksa komponen atau catat servis untuk melihat skor.', style: TextStyle(fontSize: 11, color: AppPalette.muted)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Image.asset(_motorImage, height: 130, fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(Icons.two_wheeler, size: 90, color: AppPalette.primary)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComponentSummaryList extends StatelessWidget {
  const _ComponentSummaryList({required this.bundle, required this.onOpen});
  final _MotorBundle bundle;
  final Future<void> Function(String) onOpen;

  @override
  Widget build(BuildContext context) {
    final components = bundle.components;
    if (components.isEmpty) return const _Panel(child: Text('Katalog komponen belum tersedia dari server.'));
    return _Panel(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (final health in components) ...[
            ListTile(
              leading: Icon(componentIcon(health.component.code, health.component.name), color: healthStyle(health.status).color),
              title: Text(health.component.name),
              subtitle: Text(healthStyle(health.status).label, style: TextStyle(color: healthStyle(health.status).color, fontSize: 12)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(health.percent == null ? '—' : '${health.percent}%', style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(width: 10),
                  _ConditionRing(percent: health.percent, color: healthStyle(health.status).color),
                ],
              ),
              onTap: () => onOpen('/motorcycles/${_enc(bundle.motor.id)}/components/${_enc(health.component.id)}'),
            ),
            if (health != components.last) const Divider(height: 1, indent: 16, endIndent: 16),
          ],
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.bundle, required this.onOpen});
  final _MotorBundle bundle;
  final Future<void> Function(String) onOpen;

  @override
  Widget build(BuildContext context) {
    final motorPath = '/motorcycles/${_enc(bundle.motor.id)}';
    final ranked = bundle.components.where((c) => c.percent != null).toList()..sort((a, b) => a.percent!.compareTo(b.percent!));
    final worst = ranked.firstOrNull;
    final String text;
    final String target;
    if (worst != null && worst.status != HealthStatus.good) {
      final remainingKm = worst.schedule?.remainingKm;
      final when = worst.status == HealthStatus.replaceNow
          ? 'sesegera mungkin'
          : remainingKm != null && remainingKm > 0
              ? 'dalam ${_km.format(remainingKm)} km ke depan'
              : 'dalam waktu dekat';
      text = '${worst.status == HealthStatus.replaceNow ? 'Ganti/periksa' : 'Periksa'} ${worst.component.name.toLowerCase()} $when';
      target = '$motorPath/components/${_enc(worst.component.id)}';
    } else if (bundle.checklist?.isDue == true) {
      text = 'Lakukan checklist mingguan: ban, lampu, rem, dan oli';
      target = '$motorPath/checklist';
    } else if (ranked.isEmpty) {
      text = 'Periksa kondisi komponen motormu lewat pemeriksaan awal';
      target = '/diagnostics';
    } else {
      text = 'Semua komponen yang dinilai dalam kondisi baik';
      target = motorPath;
    }
    return Material(
      color: AppPalette.primary,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onOpen(target),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Rekomendasi Hari Ini', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 6),
                    Text(text, style: const TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Daftar motor (tab Motor)
// ---------------------------------------------------------------------------

class MotorcyclesScreen extends ConsumerStatefulWidget {
  const MotorcyclesScreen({super.key});
  @override
  ConsumerState<MotorcyclesScreen> createState() => _MotorcyclesScreenState();
}

class _MotorcyclesScreenState extends ConsumerState<MotorcyclesScreen> {
  late Future<List<Motorcycle>> _future = ref.read(motorRepositoryProvider).motorcycles();

  Future<void> _reload() async {
    final next = ref.read(motorRepositoryProvider).motorcycles();
    setState(() {
      _future = next;
    });
    await next;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Motor Saya', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: AppPalette.background),
    bottomNavigationBar: const AppBottomNav(index: 1),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () async {
        await context.push('/motorcycles/new');
        if (mounted) _reload();
      },
      icon: const Icon(Icons.add),
      label: const Text('Tambah motor'),
    ),
    body: FutureBuilder<List<Motorcycle>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, _reload);
        final motorcycles = snapshot.data!;
        if (motorcycles.isEmpty) {
          return ListView(padding: const EdgeInsets.all(20), children: [
            _EmptyMotorCard(onAdd: () async {
              await context.push('/motorcycles/new');
              if (mounted) _reload();
            }),
          ]);
        }
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            itemCount: motorcycles.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _MotorHeroCard(
              motor: motorcycles[index],
              onTap: () async {
                await context.push('/motorcycles/${_enc(motorcycles[index].id)}');
                if (mounted) _reload();
              },
            ),
          ),
        );
      },
    ),
  );
}

class _MotorHeroCard extends StatelessWidget {
  const _MotorHeroCard({required this.motor, this.onTap, this.onEdit});
  final Motorcycle motor;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => Material(
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [AppPalette.primary, AppPalette.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${motor.title}${motor.variant == null ? '' : ' ${motor.variant}'}', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text('${motor.productionYear ?? '-'}  •  ${motor.odometerKm == null ? '-' : '${_km.format(motor.odometerKm)} km'}', style: const TextStyle(color: Colors.white70)),
                    ],
                  ),
                ),
                if (onEdit != null)
                  OutlinedButton(
                    onPressed: onEdit,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Ubah'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: Image.asset(_motorImage, height: 150, fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(Icons.two_wheeler, size: 96, color: Colors.white)),
            ),
            const SizedBox(height: 4),
            Center(child: Text('Profil pemakaian: ${usageProfileLabel(motor.usageProfile)}', style: const TextStyle(color: Colors.white70, fontSize: 12))),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Detail motor ("Motor Saya")
// ---------------------------------------------------------------------------

class MotorcycleDetailScreen extends ConsumerStatefulWidget {
  const MotorcycleDetailScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<MotorcycleDetailScreen> createState() => _MotorcycleDetailScreenState();
}

class _MotorcycleDetailScreenState extends ConsumerState<MotorcycleDetailScreen> {
  late Future<_MotorBundle> _future = _load();
  bool _showAll = false;

  Future<_MotorBundle> _load() async {
    final motor = await ref.read(motorRepositoryProvider).motorcycle(widget.id);
    return _loadBundle(ref, motor);
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    await next;
  }

  String get _path => '/motorcycles/${_enc(widget.id)}';

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) _reload();
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus motor?'),
        content: const Text('Motor beserta riwayat perawatan, foto, dan tautan berbaginya akan dihapus dari akunmu.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref.read(motorRepositoryProvider).deleteMotorcycle(widget.id);
      if (mounted) context.go('/motorcycles');
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(
      title: const Text('Motor Saya', style: TextStyle(fontWeight: FontWeight.w700)),
      centerTitle: true,
      backgroundColor: AppPalette.background,
      actions: [
        PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'delete') _delete();
          },
          itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Hapus motor'))],
        ),
      ],
    ),
    bottomNavigationBar: const AppBottomNav(index: 1),
    body: FutureBuilder<_MotorBundle>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, _reload);
        final bundle = snapshot.data!;
        final components = bundle.components;
        final visible = _showAll ? components : components.take(6).toList();
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              _MotorHeroCard(motor: bundle.motor, onEdit: () => _open('$_path/edit')),
              _sectionLabel('Komponen Motor'),
              if (components.isEmpty)
                const _Panel(child: Text('Katalog komponen belum tersedia dari server.'))
              else
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.45,
                  children: visible.map((h) => _ComponentTile(health: h, onTap: () => _open('$_path/components/${_enc(h.component.id)}'))).toList(),
                ),
              if (components.length > 6) ...[
                const SizedBox(height: 12),
                _Panel(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    title: Center(child: Text(_showAll ? 'Tampilkan Lebih Sedikit' : 'Lihat Semua Komponen')),
                    trailing: Icon(_showAll ? Icons.expand_less : Icons.chevron_right),
                    onTap: () => setState(() {
                      _showAll = !_showAll;
                    }),
                  ),
                ),
              ],
              if (!bundle.schedules.reliable)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text('Belum ada data jadwal bersumber untuk motor ini; persentase berasal dari hasil pemeriksaan komponen.',
                      style: TextStyle(fontSize: 11, color: AppPalette.muted)),
                ),
              _sectionLabel('Kelola'),
              _MenuTile(icon: Icons.speed, title: 'Catat odometer', subtitle: 'Perbarui kilometer motor', onTap: () => _open('$_path/odometer')),
              _MenuTile(icon: Icons.build_outlined, title: 'Riwayat perawatan & foto', subtitle: 'Catat servis, penggantian, pemeriksaan, dan foto bukti', onTap: () => _open('$_path/maintenance')),
              _MenuTile(
                icon: Icons.checklist,
                title: 'Checklist mingguan',
                subtitle: bundle.checklist == null
                    ? 'Ban, lampu, rem, oli'
                    : bundle.checklist!.isDue
                        ? 'Sudah waktunya dicek'
                        : 'Berikutnya ${_day.format(bundle.checklist!.nextDueAt!.toLocal())}',
                highlight: bundle.checklist?.isDue == true,
                onTap: () => _open('$_path/checklist'),
              ),
              _MenuTile(icon: Icons.payments_outlined, title: 'Biaya perawatan', subtitle: 'Total per bulan & tahun dari riwayatmu', onTap: () => _open('$_path/costs')),
              _MenuTile(icon: Icons.ios_share, title: 'Bagikan riwayat servis', subtitle: 'Tautan baca-saja & unduh PDF', onTap: () => _open('$_path/share')),
            ],
          ),
        );
      },
    ),
  );
}

class _ComponentTile extends StatelessWidget {
  const _ComponentTile({required this.health, this.onTap});
  final ComponentHealth health;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = healthStyle(health.status);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: _Panel(
        borderColor: health.status == HealthStatus.replaceSoon || health.status == HealthStatus.replaceNow ? style.color.withValues(alpha: 0.6) : null,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Icon(componentIcon(health.component.code, health.component.name), size: 32, color: health.status == HealthStatus.unknown ? Colors.black54 : style.color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(health.component.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(health.percent == null ? '—' : '${health.percent}%', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: style.color)),
                  Text(style.label, maxLines: 1, style: TextStyle(fontSize: 12, color: style.color)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.icon, required this.title, required this.subtitle, required this.onTap, this.highlight = false});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: _Panel(
      padding: EdgeInsets.zero,
      borderColor: highlight ? AppPalette.warning : null,
      child: ListTile(
        leading: Icon(icon, color: AppPalette.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: TextStyle(color: highlight ? AppPalette.warning : AppPalette.muted)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Detail komponen
// ---------------------------------------------------------------------------

class ComponentDetailScreen extends ConsumerStatefulWidget {
  const ComponentDetailScreen({super.key, required this.motorcycleId, required this.componentId});
  final String motorcycleId;
  final String componentId;
  @override
  ConsumerState<ComponentDetailScreen> createState() => _ComponentDetailScreenState();
}

class _ComponentDetailScreenState extends ConsumerState<ComponentDetailScreen> {
  late Future<_MotorBundle> _future = _load();
  bool _starting = false;

  Future<_MotorBundle> _load() async {
    final motor = await ref.read(motorRepositoryProvider).motorcycle(widget.motorcycleId);
    return _loadBundle(ref, motor);
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    await next;
  }

  Future<void> _startInspection(Motorcycle motor, DiagnosticCatalogComponent catalog) async {
    final component = DiagnosticComponent.forCatalog(catalog)?.bind(catalog);
    if (component == null) {
      showError(context, StateError('Belum ada daftar pertanyaan untuk komponen ini.'));
      return;
    }
    setState(() {
      _starting = true;
    });
    try {
      final session = await ref.read(motorRepositoryProvider).startDiagnostic(motor.id, catalog.id);
      if (!mounted) return;
      await context.push('/diagnostics/interview/${_enc(catalog.code)}', extra: DiagnosticRouteArgs(motor, component, session));
      if (mounted) _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) {
        setState(() {
          _starting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Detail Komponen', style: TextStyle(fontWeight: FontWeight.w700)), centerTitle: true, backgroundColor: AppPalette.background),
    bottomNavigationBar: const AppBottomNav(index: 1),
    body: FutureBuilder<_MotorBundle>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, _reload);
        final bundle = snapshot.data!;
        final health = bundle.components.where((c) => c.component.id == widget.componentId).firstOrNull;
        if (health == null) return errorView(StateError('Komponen tidak berlaku untuk motor ini.'), _reload);
        final style = healthStyle(health.status);
        final schedule = health.schedule;
        final diagnosis = health.diagnosis;
        final motorPath = '/motorcycles/${_enc(widget.motorcycleId)}';
        final remaining = <String>[
          if (schedule?.remainingKm != null)
            schedule!.remainingKm! >= 0 ? '± ${_km.format(schedule.remainingKm)} km' : 'lewat ${_km.format(-schedule.remainingKm!)} km',
          if (schedule?.remainingDays != null)
            schedule!.remainingDays! >= 0 ? '${schedule.remainingDays} hari' : 'lewat ${-schedule.remainingDays!} hari',
        ];
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Center(
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12)]),
                  child: Icon(componentIcon(health.component.code, health.component.name), size: 46, color: health.status == HealthStatus.unknown ? AppPalette.primary : style.color),
                ),
              ),
              const SizedBox(height: 10),
              Center(child: Text(health.component.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppPalette.primaryDark))),
              Center(child: Text(style.label, style: TextStyle(color: style.color, fontWeight: FontWeight.w600))),
              const SizedBox(height: 16),
              _Panel(
                child: Column(
                  children: [
                    Row(children: [
                      const Expanded(child: Text('Kondisi Saat Ini')),
                      Text(health.percent == null ? '—' : '${health.percent}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(value: (health.percent ?? 0) / 100, minHeight: 8, color: style.color, backgroundColor: AppPalette.border),
                    ),
                    const Divider(height: 24),
                    _kv('Sisa Umur', remaining.isEmpty ? 'Belum ada jadwal bersumber' : remaining.join(' / ')),
                    _kv('Estimasi Penggantian', schedule?.dueDate != null
                        ? _day.format(schedule!.dueDate!.toLocal())
                        : schedule?.dueOdometer != null
                            ? 'Pada ${_km.format(schedule!.dueOdometer)} km'
                            : 'Belum bisa diestimasi'),
                    _kv('Dasar penilaian', switch (health.source) {
                      'diagnosis' => 'Pemeriksaan ${_updatedText(health.updatedAt)}',
                      'schedule' => 'Catatan servis & interval manual',
                      _ => 'Belum ada',
                    }),
                    if (schedule?.sourceReference != null)
                      _kv('Sumber jadwal', '${schedule!.sourceReference}${schedule.sourceVersion == null ? '' : ' (${schedule.sourceVersion})'}'),
                    if (schedule?.usageProfileApplied == true)
                      _kv('Pemakaian berat', 'Aturan ${usageProfileLabel(schedule!.usageCondition)} dari sumber'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _AiInspectionCard(diagnosis: diagnosis, starting: _starting, onStart: () => _startInspection(bundle.motor, health.component)),
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppPalette.primary, minimumSize: const Size.fromHeight(50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () async {
                  await context.push('$motorPath/maintenance?component=${_enc(health.component.id)}&type=replacement');
                  if (mounted) _reload();
                },
                child: const Text('Catat Penggantian'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => context.push('$motorPath/maintenance'),
                child: const Text('Lihat Riwayat'),
              ),
            ],
          ),
        );
      },
    ),
  );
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
    return _Panel(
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

Widget _kv(String key, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: Text(key, style: const TextStyle(color: AppPalette.muted))),
      const SizedBox(width: 12),
      Flexible(child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
    ],
  ),
);

// ---------------------------------------------------------------------------
// Checklist mingguan
// ---------------------------------------------------------------------------

class WeeklyChecklistScreen extends ConsumerStatefulWidget {
  const WeeklyChecklistScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<WeeklyChecklistScreen> createState() => _WeeklyChecklistScreenState();
}

class _WeeklyChecklistScreenState extends ConsumerState<WeeklyChecklistScreen> {
  late Future<WeeklyChecklist> _future = ref.read(motorRepositoryProvider).weeklyChecklist(widget.id);
  final Map<String, String> _results = {};
  final Map<String, TextEditingController> _notes = {};
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in _notes.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit(WeeklyChecklist checklist) async {
    if (_results.length != checklist.items.length) {
      showError(context, StateError('Tandai semua item terlebih dahulu.'));
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(motorRepositoryProvider).submitWeeklyChecklist(
        widget.id,
        results: _results,
        notes: {for (final e in _notes.entries) e.key: e.value.text},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Checklist mingguan tersimpan.')));
      context.pop();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Checklist Mingguan'), backgroundColor: AppPalette.background),
    body: FutureBuilder<WeeklyChecklist>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) {
          return errorView(snapshot.error!, () => setState(() {
      _future = ref.read(motorRepositoryProvider).weeklyChecklist(widget.id);
    }));
        }
        final checklist = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _Panel(
              child: Text(
                checklist.lastCompletedAt == null
                    ? 'Belum pernah dilakukan. Periksa secara visual, tanpa AI. Hasil disimpan sebagai riwayat pemeriksaan.'
                    : 'Terakhir: ${_day.format(checklist.lastCompletedAt!.toLocal())}. ${checklist.isDue ? 'Sudah waktunya dicek lagi.' : 'Berikutnya ${_day.format(checklist.nextDueAt!.toLocal())}.'}',
              ),
            ),
            const SizedBox(height: 12),
            for (final item in checklist.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(item.guidance, style: const TextStyle(color: AppPalette.muted)),
                      if (checklist.lastResults[item.label] != null)
                        Text('Hasil terakhir: ${checklist.lastResults[item.label] == 'ok' ? 'Baik' : 'Perlu perhatian'}', style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 10),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'ok', label: Text('Baik'), icon: Icon(Icons.check)),
                          ButtonSegment(value: 'needs_attention', label: Text('Perlu perhatian'), icon: Icon(Icons.warning_amber)),
                        ],
                        emptySelectionAllowed: true,
                        selected: {?_results[item.code]},
                        onSelectionChanged: (value) => setState(() {
                          if (value.isEmpty) {
                            _results.remove(item.code);
                          } else {
                            _results[item.code] = value.first;
                          }
                        }),
                      ),
                      if (_results[item.code] == 'needs_attention') ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: _notes.putIfAbsent(item.code, TextEditingController.new),
                          decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppPalette.primary, minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : () => _submit(checklist),
              child: _busy ? const CircularProgressIndicator() : const Text('Simpan checklist'),
            ),
          ],
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Biaya
// ---------------------------------------------------------------------------

const _typeLabels = {'maintenance': 'Perawatan', 'replacement': 'Penggantian', 'inspection': 'Pemeriksaan'};

class CostScreen extends ConsumerStatefulWidget {
  const CostScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<CostScreen> createState() => _CostScreenState();
}

class _CostScreenState extends ConsumerState<CostScreen> {
  late Future<CostSummary> _future = ref.read(motorRepositoryProvider).costSummary(widget.id);

  String _monthLabel(String key) {
    final date = DateTime.tryParse('$key-01');
    return date == null ? key : DateFormat('MMMM yyyy', 'id_ID').format(date);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Biaya Perawatan'), backgroundColor: AppPalette.background),
    body: FutureBuilder<CostSummary>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) {
          return errorView(snapshot.error!, () => setState(() {
      _future = ref.read(motorRepositoryProvider).costSummary(widget.id);
    }));
        }
        final summary = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: AppPalette.primary, borderRadius: BorderRadius.circular(18)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total biaya tercatat', style: TextStyle(color: Colors.white70)),
                  Text(_rupiah.format(summary.total), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                  Text('${summary.pricedRecordCount} dari ${summary.recordCount} catatan memiliki biaya', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  if (summary.averagePerMonth != null) ...[
                    const SizedBox(height: 10),
                    Text('Rata-rata ${_rupiah.format(summary.averagePerMonth)} / bulan', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    Text('Perkiraan dari riwayatmu sendiri selama ${summary.monthsCovered} bulan.', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ],
              ),
            ),
            if (summary.pricedRecordCount == 0)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: _Panel(child: Text('Belum ada catatan dengan biaya. Isi kolom biaya saat mencatat perawatan.')),
              ),
            if (summary.byMonth.isNotEmpty) ...[
              _sectionLabel('Per bulan'),
              _bucketPanel(summary.byMonth, _monthLabel),
            ],
            if (summary.byYear.isNotEmpty) ...[
              _sectionLabel('Per tahun'),
              _bucketPanel(summary.byYear, (label) => label),
            ],
            if (summary.byType.isNotEmpty) ...[
              _sectionLabel('Per jenis'),
              _bucketPanel(summary.byType, (label) => _typeLabels[label] ?? label),
            ],
          ],
        );
      },
    ),
  );

  Widget _bucketPanel(List<CostBucket> buckets, String Function(String) label) => _Panel(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Column(children: [for (final bucket in buckets) _kv(label(bucket.label), _rupiah.format(bucket.total))]),
  );
}

// ---------------------------------------------------------------------------
// Bagikan riwayat servis + PDF
// ---------------------------------------------------------------------------

class ShareHistoryScreen extends ConsumerStatefulWidget {
  const ShareHistoryScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ShareHistoryScreen> createState() => _ShareHistoryScreenState();
}

class _ShareHistoryScreenState extends ConsumerState<ShareHistoryScreen> {
  late Future<List<ShareLink>> _future = ref.read(motorRepositoryProvider).shareLinks(widget.id);
  int _days = 30;
  bool _busy = false;
  String? _newUrl;

  Future<void> _reload() async {
    final next = ref.read(motorRepositoryProvider).shareLinks(widget.id);
    setState(() {
      _future = next;
    });
    await next;
  }

  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      final repo = ref.read(motorRepositoryProvider);
      final link = await repo.createShareLink(widget.id, _days);
      final url = link.path == null ? null : repo.absoluteUrl(link.path!);
      if (url != null) await Clipboard.setData(ClipboardData(text: url));
      setState(() => _newUrl = url);
      await _reload();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tautan dibuat dan disalin.')));
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke(ShareLink link) async {
    try {
      await ref.read(motorRepositoryProvider).revokeShareLink(widget.id, link.id);
      await _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _downloadPdf() async {
    setState(() => _busy = true);
    try {
      final bytes = await ref.read(motorRepositoryProvider).serviceHistoryPdf(widget.id);
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Simpan PDF riwayat servis',
        fileName: 'riwayat-servis.pdf',
        bytes: bytes,
        mimeType: 'application/pdf',
      );
      if (mounted && saved != null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PDF riwayat servis tersimpan.')));
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Bagikan Riwayat Servis'), backgroundColor: AppPalette.background),
    body: RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const _Panel(
            child: Text('Tautan dan PDF hanya berisi data motor dan riwayat servis. Nama pemilik, plat nomor, catatan pribadi, foto, dan biaya tidak ikut dibagikan.'),
          ),
          _sectionLabel('Unduh PDF'),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.primary, minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _downloadPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Unduh PDF riwayat servis'),
          ),
          _sectionLabel('Tautan baca-saja'),
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Masa berlaku'),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 7, label: Text('7 hari')),
                    ButtonSegment(value: 30, label: Text('30 hari')),
                    ButtonSegment(value: 90, label: Text('90 hari')),
                  ],
                  selected: {_days},
                  onSelectionChanged: (value) => setState(() => _days = value.first),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(onPressed: _busy ? null : _create, icon: const Icon(Icons.link), label: const Text('Buat tautan')),
                if (_newUrl != null) ...[
                  const SizedBox(height: 12),
                  const Text('Tautan baru (sudah disalin, hanya ditampilkan sekali):', style: TextStyle(fontSize: 12, color: AppPalette.muted)),
                  SelectableText(_newUrl!, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  const Text('Catatan: alamat localhost hanya bisa dibuka di komputer ini. Untuk dibagikan ke orang lain, API perlu bisa diakses dari internet.',
                      style: TextStyle(fontSize: 11, color: AppPalette.muted)),
                ],
              ],
            ),
          ),
          _sectionLabel('Tautan yang pernah dibuat'),
          FutureBuilder<List<ShareLink>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
              if (snapshot.hasError) return errorView(snapshot.error!, _reload);
              final links = snapshot.data!;
              if (links.isEmpty) return const _Panel(child: Text('Belum ada tautan.'));
              return Column(
                children: [
                  for (final link in links)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _Panel(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: Icon(link.active ? Icons.link : Icons.link_off, color: link.active ? AppPalette.good : AppPalette.muted),
                          title: Text(link.active ? 'Aktif' : (link.revokedAt != null ? 'Dicabut' : 'Kedaluwarsa')),
                          subtitle: Text('Dibuat ${link.createdAt == null ? '-' : _day.format(link.createdAt!.toLocal())} • berlaku s.d. ${link.expiresAt == null ? '-' : _day.format(link.expiresAt!.toLocal())}'),
                          trailing: link.active ? TextButton(onPressed: () => _revoke(link), child: const Text('Cabut')) : null,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Foto bukti servis
// ---------------------------------------------------------------------------

class RecordPhotosScreen extends ConsumerStatefulWidget {
  const RecordPhotosScreen({super.key, required this.motorcycleId, required this.recordId});
  final String motorcycleId;
  final String recordId;
  @override
  ConsumerState<RecordPhotosScreen> createState() => _RecordPhotosScreenState();
}

class _RecordPhotosScreenState extends ConsumerState<RecordPhotosScreen> {
  static const _maxPhotos = 5;
  static const _maxBytes = 5 * 1024 * 1024;
  late Future<List<ServicePhoto>> _future = _load();
  bool _busy = false;

  Future<List<ServicePhoto>> _load() => ref.read(motorRepositoryProvider).photos(widget.motorcycleId, widget.recordId);

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    await next;
  }

  Future<void> _add() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Pilih foto bukti servis',
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = await file.readAsBytes();
    if (bytes.length > _maxBytes) {
      if (mounted) showError(context, StateError('Ukuran foto maksimal 5 MB.'));
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(motorRepositoryProvider).uploadPhoto(widget.motorcycleId, widget.recordId, bytes, file.name);
      await _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(ServicePhoto photo) async {
    try {
      await ref.read(motorRepositoryProvider).deletePhoto(widget.motorcycleId, widget.recordId, photo.id);
      await _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.background,
    appBar: AppBar(title: const Text('Foto Bukti Servis'), backgroundColor: AppPalette.background),
    body: FutureBuilder<List<ServicePhoto>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, _reload);
        final photos = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _Panel(child: Text('JPG, PNG, atau WebP, maksimal 5 MB per foto dan 5 foto per catatan. Foto hanya bisa dilihat olehmu.')),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppPalette.primary, minimumSize: const Size.fromHeight(48)),
              onPressed: _busy || photos.length >= _maxPhotos ? null : _add,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(photos.length >= _maxPhotos ? 'Batas 5 foto tercapai' : 'Tambah foto (${photos.length}/$_maxPhotos)'),
            ),
            const SizedBox(height: 16),
            if (photos.isEmpty) const _Panel(child: Text('Belum ada foto untuk catatan ini.')),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [
                for (final photo in photos)
                  Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: FutureBuilder(
                          future: ref.read(motorRepositoryProvider).photoBytes(widget.motorcycleId, widget.recordId, photo.id),
                          builder: (context, image) => image.hasData
                              ? Image.memory(image.data!, fit: BoxFit.cover)
                              : Container(color: AppPalette.border, child: image.hasError ? const Icon(Icons.broken_image) : null),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: IconButton.filledTonal(
                          tooltip: 'Hapus foto',
                          onPressed: () => _delete(photo),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}
