import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../data/api_client.dart';
import '../data/motor_catalog.dart';
import '../data/models.dart';
import '../providers/app_providers.dart';
import 'common.dart';
import 'delete_account.dart';
import 'diagnostic_screens.dart' show DiagnosticRouteArgs;
import 'motor_dashboard.dart' show AppBottomNav;
import 'user_avatar.dart';

final _currency = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);
final _date = DateFormat('d MMM yyyy', 'id_ID');

class SessionLoadingScreen extends ConsumerWidget {
  const SessionLoadingScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(authProvider);
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class MotorcycleFormScreen extends ConsumerStatefulWidget {
  const MotorcycleFormScreen({super.key, this.id});
  final String? id;
  @override
  ConsumerState<MotorcycleFormScreen> createState() =>
      _MotorcycleFormScreenState();
}

class _MotorcycleFormScreenState extends ConsumerState<MotorcycleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _year = TextEditingController();
  final _variant = TextEditingController();
  final _odometer = TextEditingController();
  String? _brand;
  String? _category;
  String? _model;
  String _usageProfile = 'normal';
  /// fuelSystem / frontBrakeType / rearBrakeType; null = "Belum tahu".
  final Map<String, String?> _facts = {for (final fact in ModelSpecs.factKeys) fact: null};
  /// What the spec table fixes for the chosen model and year; those facts are shown read-only.
  ModelSpecs? _specs;
  int _specsRequest = 0;
  bool _busy = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.id != null) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final motor = await ref
          .read(motorRepositoryProvider)
          .motorcycle(widget.id!);
      _brand = motor.brand;
      _model = motor.model;
      _category = motor.category;
      _usageProfile = motor.usageProfile;
      _facts['fuelSystem'] = motor.fuelSystem;
      _facts['frontBrakeType'] = motor.frontBrakeType;
      _facts['rearBrakeType'] = motor.rearBrakeType;
      _year.text = motor.productionYear?.toString() ?? '';
      _variant.text = motor.variant ?? '';
      _odometer.text = motor.odometerKm?.toString() ?? '';
    } catch (error) {
      if (mounted) showError(context, error, retry: _load);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    _refreshSpecs();
  }

  /// Looks up the facts fixed for the chosen model and year. Facts fixed by the previous choice are
  /// cleared first, so a changed model never keeps a value that belonged to another model.
  Future<void> _refreshSpecs() async {
    final request = ++_specsRequest;
    final brand = _brand, model = _model;
    ModelSpecs? specs;
    if (brand != null && model != null) {
      try {
        specs = await ref
            .read(motorRepositoryProvider)
            .modelSpecs(brand, model, int.tryParse(_year.text.trim()));
      } catch (_) {
        specs = null; // Offline: the fields stay editable and the API still applies the table on save.
      }
    }
    if (!mounted || request != _specsRequest) return;
    setState(() {
      for (final fact in ModelSpecs.factKeys) {
        if (_specs?[fact] != null) _facts[fact] = null;
        if (specs?[fact] != null) _facts[fact] = specs![fact];
      }
      _specs = specs;
    });
  }

  @override
  void dispose() {
    _year.dispose();
    _variant.dispose();
    _odometer.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final creating = widget.id == null;
    // The API requires productionYear and currentOdometer when creating, and
    // rejects unknown keys, so the payload must match the DTO exactly.
    final year = int.tryParse(_year.text.trim());
    if (creating && year == null) {
      setState(() => _busy = false);
      showError(
        context,
        const ApiException('Tahun produksi wajib diisi', statusCode: 400),
      );
      return;
    }
    final odometer = int.tryParse(_odometer.text.trim());
    if (creating && odometer == null) {
      setState(() => _busy = false);
      showError(
        context,
        const ApiException('Odometer saat ini wajib diisi', statusCode: 400),
      );
      return;
    }
    final derivedDriveType = _category == null
        ? null
        : (_category == 'matic' ? 'belt' : 'chain');
    final values = <String, dynamic>{
      'brand': _brand!.trim(),
      'model': _model!.trim(),
      if (_category != null) 'category': _category,
      if (derivedDriveType != null) 'driveType': derivedDriveType,
      if (year != null) 'productionYear': year,
      if (_variant.text.trim().isNotEmpty) 'variant': _variant.text.trim(),
      if (odometer != null) 'currentOdometer': odometer,
      'usageProfile': _usageProfile,
      // Unknown facts are left out on create so the API can fill what its data states.
      for (final fact in _facts.entries)
        if (!creating || fact.value != null) fact.key: fact.value,
    };
    try {
      final repo = ref.read(motorRepositoryProvider);
      if (widget.id == null) {
        await repo.createMotorcycle(values);
      } else {
        await repo.updateMotorcycle(widget.id!, values);
      }
      if (mounted) context.pop(true);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<String> _availableBrands() {
    final brands = List<String>.from(motorBrands);
    if (_brand != null && _brand!.isNotEmpty && !brands.contains(_brand)) {
      brands.add(_brand!);
    }
    return brands;
  }

  List<String> _availableModels() {
    final models = <String>[];
    if (_brand != null) {
      final byCategory = motorModelsByBrandAndCategory[_brand!];
      if (byCategory != null) {
        if (_category != null) {
          models.addAll(byCategory[_category!] ?? const []);
        } else {
          for (final list in byCategory.values) {
            models.addAll(list);
          }
        }
      }
    }
    if (_model != null && _model!.isNotEmpty && !models.contains(_model)) {
      models.add(_model!);
    }
    return models;
  }

  /// Year picker limited to the years the chosen model was sold (modelYears). Models outside the
  /// catalog (saved before it changed) keep the free year field.
  Widget _yearField() {
    final currentYear = DateTime.now().year;
    final years = yearsFor(_brand, _model);
    if (years == null) {
      return TextFormField(
        controller: _year,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Tahun produksi'),
        validator: _yearValidator,
      );
    }
    final saved = int.tryParse(_year.text.trim());
    final valid = saved != null && years.allows(saved, currentYear);
    return DropdownButtonFormField<int>(
      key: ValueKey('year-$_brand-$_model'),
      value: valid ? saved : null,
      isExpanded: true,
      menuMaxHeight: 320,
      // A saved year outside the model's years is flagged as soon as the form opens.
      autovalidateMode: saved != null && !valid ? AutovalidateMode.always : AutovalidateMode.disabled,
      decoration: InputDecoration(
        labelText: 'Tahun produksi',
        helperText: '$_brand $_model ${years.describe()}.',
        helperMaxLines: 2,
      ),
      items: [
        for (final y in years.years(currentYear))
          DropdownMenuItem(value: y, child: Text('$y')),
      ],
      onChanged: (value) {
        setState(() => _year.text = value?.toString() ?? '');
        _refreshSpecs();
      },
      validator: (value) {
        if (value != null) return null;
        if (saved != null) {
          return 'Tahun $saved tidak sesuai: $_brand $_model ${years.describe()}. Pilih tahun yang benar.';
        }
        return 'Wajib diisi';
      },
    );
  }

  /// A fact the spec table fixes is shown read-only; otherwise the user picks it (with the reason, if known).
  Widget _factField(String fact, String label, Map<String, String> options) {
    final fixed = _specs?[fact];
    if (fixed != null) {
      return InputDecorator(
        key: ValueKey('fixed-$fact'),
        decoration: InputDecoration(
          labelText: label,
          helperText: 'Sesuai data pabrikan',
          helperMaxLines: 2,
          suffixIcon: const Icon(Icons.lock_outline, size: 18),
          enabled: false,
        ),
        child: Text(options[fixed] ?? fixed),
      );
    }
    return _optionalChoice(
      // Rebuilt per model and year so a value cleared by a model change is shown cleared.
      key: ValueKey('choice-$fact-$_brand-$_model-${_year.text}'),
      label: label,
      value: _facts[fact],
      options: options,
      helper: _specs?.notes[fact],
      onChanged: (value) => setState(() => _facts[fact] = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brands = _availableBrands();
    final models = _availableModels();
    return PageScaffold(
      title: widget.id == null ? 'Tambah motor' : 'Ubah motor',
      body: _loading
          ? loadingView()
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  DropdownButtonFormField<String>(
                    value: _brand,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Merek',
                      hintText: 'Pilih merek motor',
                    ),
                    items: brands
                        .map(
                          (brand) => DropdownMenuItem(
                            value: brand,
                            child: Text(brand),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _brand = value;
                        _model = null;
                      });
                      _refreshSpecs();
                    },
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Kategori motor',
                      hintText: 'Pilih kategori motor',
                    ),
                    items: motorCategories
                        .map(
                          (cat) => DropdownMenuItem(
                            value: cat.code,
                            child: Text(
                              cat.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _category = value;
                        if (_brand != null && _category != null) {
                          final allowed =
                              motorModelsByBrandAndCategory[_brand!]?[_category!] ??
                              const <String>[];
                          if (_model != null && !allowed.contains(_model)) {
                            _model = null;
                          }
                        }
                      });
                      _refreshSpecs();
                    },
                    validator: widget.id == null ? _required : null,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey('model-${_brand ?? ''}-${_category ?? ''}'),
                    value: _model,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Jenis / model motor',
                      hintText: _brand == null
                          ? 'Pilih merek terlebih dahulu'
                          : _category == null
                          ? 'Pilih kategori terlebih dahulu'
                          : 'Pilih jenis motor',
                    ),
                    items: models
                        .map(
                          (model) => DropdownMenuItem(
                            value: model,
                            child: Text(model),
                          ),
                        )
                        .toList(),
                    onChanged: _brand == null || _category == null
                        ? null
                        : (value) {
                            setState(() {
                              _model = value;
                              final years = yearsFor(_brand, value);
                              final year = int.tryParse(_year.text.trim());
                              if (years != null && year != null && !years.allows(year, DateTime.now().year)) {
                                _year.clear();
                              }
                            });
                            _refreshSpecs();
                          },
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  _yearField(),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _variant,
                    decoration: const InputDecoration(
                      labelText: 'Varian (opsional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _odometer,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Odometer saat ini (km)',
                    ),
                    validator: _nonNegative,
                  ),
                  const SizedBox(height: 14),
                  _factField('fuelSystem', 'Sistem bahan bakar', fuelSystemLabels),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _factField('frontBrakeType', 'Rem depan', brakeTypeLabels)),
                      const SizedBox(width: 12),
                      Expanded(child: _factField('rearBrakeType', 'Rem belakang', brakeTypeLabels)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _usageProfile,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Profil pemakaian',
                      helperText:
                          'Pemakaian berat memakai batas bawah interval servis.',
                      helperMaxLines: 2,
                    ),
                    items: usageProfileLabels.entries
                        .map(
                          (entry) => DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _usageProfile = value ?? 'normal'),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: _busy
                        ? const CircularProgressIndicator()
                        : const Text('Simpan motor'),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Optional dropdown with a "Belum tahu" choice (null): unknown facts are never guessed.
Widget _optionalChoice({
  Key? key,
  required String label,
  required String? value,
  required Map<String, String> options,
  required ValueChanged<String?> onChanged,
  String? helper,
}) => DropdownButtonFormField<String?>(
  key: key,
  value: options.containsKey(value) ? value : null,
  isExpanded: true,
  decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 2),
  items: [
    const DropdownMenuItem<String?>(value: null, child: Text('Belum tahu')),
    for (final entry in options.entries)
      DropdownMenuItem<String?>(value: entry.key, child: Text(entry.value)),
  ],
  onChanged: onChanged,
);

String? _required(String? value) =>
    value == null || value.trim().isEmpty ? 'Wajib diisi' : null;
String? _yearValidator(String? value) {
  final parsed = int.tryParse(value?.trim() ?? '');
  final maxYear = DateTime.now().year + 1;
  if (parsed == null || parsed < 1885 || parsed > maxYear) {
    return 'Masukkan tahun produksi 1885–$maxYear';
  }
  return null;
}
String? _nonNegative(String? value) =>
    value == null ||
        value.trim().isEmpty ||
        int.tryParse(value) == null ||
        int.parse(value) < 0
    ? 'Masukkan angka kilometer yang valid'
    : null;

class OdometerScreen extends ConsumerStatefulWidget {
  const OdometerScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<OdometerScreen> createState() => _OdometerScreenState();
}

class _OdometerScreenState extends ConsumerState<OdometerScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Catat odometer',
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Masukkan angka odometer saat ini. Data akan dikirim ke server.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Kilometer',
              suffixText: 'km',
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy
                ? null
                : () async {
                    final km = int.tryParse(_controller.text.trim());
                    if (km == null || km < 0) {
                      showError(
                        context,
                        const ApiException(
                          'Masukkan angka kilometer yang valid.',
                        ),
                      );
                      return;
                    }
                    setState(() => _busy = true);
                    try {
                      await ref
                          .read(motorRepositoryProvider)
                          .recordOdometer(widget.id, km);
                      if (context.mounted) context.pop();
                    } catch (error) {
                      if (context.mounted) showError(context, error);
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
            child: _busy
                ? const CircularProgressIndicator()
                : const Text('Simpan odometer'),
          ),
        ],
      ),
    ),
  );
}

class MaintenanceScreen extends ConsumerStatefulWidget {
  const MaintenanceScreen({
    super.key,
    required this.id,
    this.initialComponentId,
    this.initialType,
  });
  final String id;

  /// Set by "Catat Penggantian" on the component detail screen: opens the form directly.
  final String? initialComponentId;
  final String? initialType;
  @override
  ConsumerState<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends ConsumerState<MaintenanceScreen> {
  late Future<List<MaintenanceRecord>> _records;
  late Future<ScheduleOverview> _schedules;
  late Future<List<Map<String, dynamic>>> _inspections;
  late final Future<List<DiagnosticCatalogComponent>> _components = ref
      .read(motorRepositoryProvider)
      .diagnosticComponents();
  @override
  void initState() {
    super.initState();
    _load();
    if (widget.initialComponentId != null || widget.initialType != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _create();
      });
    }
  }

  void _load() {
    final repo = ref.read(motorRepositoryProvider);
    _records = repo.maintenanceRecords(widget.id);
    _schedules = repo.scheduleOverview(widget.id);
    _inspections = repo.inspections(widget.id);
  }

  Future<void> _reload() async {
    setState(_load);
    await Future.wait([_records, _schedules, _inspections]);
  }

  Future<void> _create() async {
    final components = await _components.catchError(
      (_) => <DiagnosticCatalogComponent>[],
    );
    if (!mounted) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _MaintenanceForm(
        components: components,
        initialComponentId: widget.initialComponentId,
        initialType: widget.initialType,
      ),
    );
    if (result == null) return;
    try {
      final repo = ref.read(motorRepositoryProvider);
      final isInspection = result['inspection'] == true;
      final componentName = result['componentName']?.toString();
      final componentId = result['componentId']?.toString();
      final notes = result['notes']?.toString();
      final odometerValue = result['odometerValue'] as int?;
      if (isInspection) {
        await repo.createInspection(widget.id, {
          'inspectedAt': result['inspectedAt'],
          if (odometerValue != null) 'odometerValue': odometerValue,
          if (notes != null) 'notes': notes,
          'items': [
            {
              'itemName': componentName?.isNotEmpty == true
                  ? componentName!
                  : 'Pemeriksaan umum',
              if (componentId != null) 'componentId': componentId,
              'result': 'good',
            },
          ],
        });
      } else {
        await repo.createMaintenanceRecord(widget.id, {
          'type': result['type'] ?? 'maintenance',
          'performedAt': result['performedAt'],
          if (odometerValue != null) 'odometerValue': odometerValue,
          if (result['cost'] != null) 'cost': result['cost'],
          if (notes != null) 'notes': notes,
          'items': [
            {
              'itemName': componentName?.isNotEmpty == true
                  ? componentName!
                  : 'Servis umum',
              if (componentId != null) 'componentId': componentId,
              'action': result['type'] ?? 'maintenance',
            },
          ],
        });
      }
      await _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Perawatan & jadwal',
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _create,
      icon: const Icon(Icons.add),
      label: const Text('Catat perawatan'),
    ),
    body: RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SectionTitle(
            'Jadwal pemeliharaan',
            subtitle: 'Jadwal hanya dapat dipercaya jika sumber dan perhitungannya tersedia.',
          ),
          FutureBuilder<ScheduleOverview>(
            future: _schedules,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done)
                return const LinearProgressIndicator();
              if (snapshot.hasError)
                return _inlineError(snapshot.error!, _reload);
              final overview = snapshot.data!;
              final reliable = overview.schedules
                  .where((item) => item.isReliable)
                  .toList();
              if (reliable.isEmpty)
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      overview.message ??
                          'Belum ada data bersumber untuk motor ini. Jadwal tidak dihitung dan tidak ada interval yang diasumsikan.',
                    ),
                  ),
                );
              return Column(
                children: reliable.map((item) {
                  final details = <String>[
                    if (item.dueDate != null)
                      'Tanggal: ${_date.format(item.dueDate!)}',
                    if (item.dueOdometer != null)
                      'Odometer: ${item.dueOdometer} km',
                    if (item.sourceReference != null)
                      'Sumber: ${item.sourceReference}${item.sourceVersion == null ? '' : ' (versi ${item.sourceVersion})'}',
                    if (item.sourceNote != null) item.sourceNote!,
                  ];
                  return Card(
                    child: ListTile(
                      title: Text(item.title),
                      subtitle: Text(details.join('\n')),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 24),
          const SectionTitle(
            'Riwayat perawatan',
            subtitle: 'Catatan perawatan dan penggantian yang kamu masukkan.',
          ),
          FutureBuilder<List<MaintenanceRecord>>(
            future: _records,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done)
                return const LinearProgressIndicator();
              if (snapshot.hasError)
                return _inlineError(snapshot.error!, _reload);
              final items = snapshot.data ?? [];
              if (items.isEmpty)
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Belum ada catatan perawatan.'),
                  ),
                );
              return Column(
                children: items.map((item) {
                  final details = <String>[
                    item.type,
                    if (item.date != null) _date.format(item.date!),
                    if (item.odometerKm != null) '${item.odometerKm} km',
                    if (item.description?.isNotEmpty == true) item.description!,
                  ];
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.build_circle_outlined),
                      title: Text(item.componentName ?? item.type),
                      subtitle: Text(details.join(' • ')),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (item.cost != null)
                            Text(_currency.format(item.cost)),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.photo_camera_outlined, size: 16),
                              const SizedBox(width: 4),
                              Text('${item.photoCount}'),
                            ],
                          ),
                        ],
                      ),
                      onTap: () async {
                        await context.push(
                          '/motorcycles/${Uri.encodeComponent(widget.id)}/records/${Uri.encodeComponent(item.id)}/photos',
                        );
                        if (mounted) _reload();
                      },
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 24),
          const SectionTitle('Riwayat pemeriksaan'),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _inspections,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done)
                return const LinearProgressIndicator();
              if (snapshot.hasError)
                return _inlineError(snapshot.error!, _reload);
              final items = snapshot.data ?? [];
              if (items.isEmpty)
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Belum ada riwayat pemeriksaan dari server.'),
                  ),
                );
              return Column(
                children: items.map((item) {
                  final itemsRaw = item['items'];
                  final firstItem = itemsRaw is List && itemsRaw.isNotEmpty && itemsRaw.first is Map
                      ? (itemsRaw.first as Map)
                      : const <String, dynamic>{};
                  final component =
                      item['componentName'] ??
                      item['component_name'] ??
                      firstItem['itemName'] ??
                      firstItem['item_name'] ??
                      'Pemeriksaan';
                  final dateText =
                      item['inspectedAt'] ??
                      item['inspected_at'] ??
                      item['date'] ??
                      item['maintenanceDate'] ??
                      item['maintenance_date'] ??
                      '';
                  final date = DateTime.tryParse('$dateText');
                  final description =
                      item['notes'] ??
                      item['description'] ??
                      firstItem['notes'] ??
                      '';
                  return Card(
                    child: ListTile(
                      title: Text('$component'),
                      subtitle: Text([
                        if (date != null) _date.format(date),
                        if ('$description'.trim().isNotEmpty) '$description',
                      ].join('\n')),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 80),
        ],
      ),
    ),
  );
}

Widget _inlineError(Object error, VoidCallback retry) => Card(
  child: ListTile(
    title: Text(ApiClient.toApiException(error).message),
    trailing: IconButton(onPressed: retry, icon: const Icon(Icons.refresh)),
  ),
);

class _MaintenanceForm extends StatefulWidget {
  const _MaintenanceForm({
    this.components = const [],
    this.initialComponentId,
    this.initialType,
  });
  final List<DiagnosticCatalogComponent> components;
  final String? initialComponentId;
  final String? initialType;
  @override
  State<_MaintenanceForm> createState() => _MaintenanceFormState();
}

class _MaintenanceFormState extends State<_MaintenanceForm> {
  final _component = TextEditingController();
  String? _componentId;
  final _description = TextEditingController();
  final _km = TextEditingController();
  final _cost = TextEditingController();
  String _type = 'maintenance';
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.components.any((c) => c.id == widget.initialComponentId)) {
      _componentId = widget.initialComponentId;
    }
    if (const ['maintenance', 'inspection', 'replacement']
        .contains(widget.initialType)) {
      _type = widget.initialType!;
    }
  }

  @override
  void dispose() {
    _component.dispose();
    _description.dispose();
    _km.dispose();
    _cost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      24,
      20,
      MediaQuery.of(context).viewInsets.bottom + 24,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Catat riwayat', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _type,
            decoration: const InputDecoration(labelText: 'Jenis catatan'),
            items: const [
              DropdownMenuItem(value: 'maintenance', child: Text('Perawatan')),
              DropdownMenuItem(value: 'inspection', child: Text('Pemeriksaan')),
              DropdownMenuItem(
                value: 'replacement',
                child: Text('Penggantian'),
              ),
            ],
            onChanged: (value) => setState(() => _type = value ?? _type),
          ),
          const SizedBox(height: 12),
          if (widget.components.isNotEmpty)
            DropdownButtonFormField<String?>(
              value: _componentId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Komponen',
                helperText: 'Memilih komponen membuat catatan ini menjadi dasar jadwal.',
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Servis umum / lainnya'),
                ),
                ...widget.components.map(
                  (c) => DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
                ),
              ],
              onChanged: (value) => setState(() => _componentId = value),
            )
          else
            TextField(
              controller: _component,
              decoration: const InputDecoration(labelText: 'Komponen'),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            decoration: const InputDecoration(labelText: 'Keterangan'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _km,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Odometer (km)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _cost,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Biaya (opsional)'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final value = await showDatePicker(
                context: context,
                firstDate: DateTime(1990),
                lastDate: DateTime.now().add(const Duration(days: 1)),
                initialDate: _date,
              );
              if (value != null) setState(() => _date = value);
            },
            icon: const Icon(Icons.calendar_today),
            label: Text(DateFormat('d MMM yyyy', 'id_ID').format(_date)),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () {
              final km = int.tryParse(_km.text.trim());
              final cost = num.tryParse(_cost.text.trim());
              final notes = _description.text.trim();
              final selected = widget.components
                  .where((c) => c.id == _componentId)
                  .firstOrNull;
              final component = selected?.name ?? _component.text.trim();
              final at = _date.toIso8601String();
              // The form emits the API DTO field names directly; routing to
              // maintenance-records vs inspections happens in the caller.
              Navigator.pop(context, {
                'inspection': _type == 'inspection',
                if (_type != 'inspection') 'type': _type,
                if (component.isNotEmpty) 'componentName': component,
                if (selected != null) 'componentId': selected.id,
                if (notes.isNotEmpty) 'notes': notes,
                if (km != null) 'odometerValue': km,
                if (cost != null) 'cost': cost,
                if (_type == 'inspection') 'inspectedAt': at,
                if (_type != 'inspection') 'performedAt': at,
              });
            },
            child: const Text('Simpan catatan'),
          ),
        ],
      ),
    ),
  );
}

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final profile = ref.read(authProvider).whenOrNull(data: (user) => user);
    if (profile != null && _name.text.isEmpty) {
      _name.text = profile.name ?? '';
      _phone.text = profile.phone ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(authProvider);
    final profile = profileState.whenOrNull(data: (user) => user);
    if (profileState.isLoading && profile == null)
      return const PageScaffold(
        title: 'Profil',
        body: Center(child: CircularProgressIndicator()),
      );
    if (profile == null)
      return const PageScaffold(
        title: 'Profil',
        body: Center(child: Text('Profil tidak tersedia.')),
      );
    return PageScaffold(
      title: 'Profil',
      bottomNavigationBar: const AppBottomNav(index: 2),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => onProfilePhotoTap(context, ref),
                  child: const UserAvatar(radius: 48),
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: IconButton.filled(
                    tooltip: 'Foto profil',
                    onPressed: () => onProfilePhotoTap(context, ref),
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Informasi akun', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          TextFormField(
            initialValue: profile.email,
            readOnly: true,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nama'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Nomor telepon (opsional)',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _saving
                ? null
                : () async {
                    if (_name.text.trim().isEmpty) {
                      showError(
                        context,
                        const ApiException('Nama wajib diisi.'),
                      );
                      return;
                    }
                    setState(() => _saving = true);
                    try {
                      await ref
                          .read(authProvider.notifier)
                          .updateProfile(
                            name: _name.text.trim(),
                            phone: _phone.text.trim(),
                          );
                      if (mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Profil diperbarui.')),
                        );
                    } catch (error) {
                      if (mounted) showError(context, error);
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            child: _saving
                ? const CircularProgressIndicator()
                : const Text('Simpan profil'),
          ),
          const SizedBox(height: 24),
          Text('Tampilan', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          const ThemeModePicker(),
          const SizedBox(height: 6),
          Text('Disimpan di HP ini. Halaman masuk dan daftar tetap terang.',
              style: TextStyle(fontSize: 12, color: context.palette.muted)),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
          const SizedBox(height: 8),
          DeleteAccountButton(onDeleted: () => context.go('/login')),
        ],
      ),
    );
  }
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  late Future<List<AppNotification>> _future;
  @override
  void initState() {
    super.initState();
    _future = ref.read(motorRepositoryProvider).notifications();
  }

  Future<void> _reload() async {
    setState(() {
      _future = ref.read(motorRepositoryProvider).notifications();
    });
    await _future;
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Pengingat',
    body: FutureBuilder<List<AppNotification>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return loadingView();
        if (snapshot.hasError) return errorView(snapshot.error!, _reload);
        final notifications = snapshot.data ?? [];
        if (notifications.isEmpty)
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada pengingat dari server. Pengingat lokal belum dibuat.',
              ),
            ),
          );
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: notifications.map((item) {
              final details = <String>[
                if (item.body != null) item.body!,
                if (item.createdAt != null) _date.format(item.createdAt!),
              ];
              return Card(
                child: ListTile(
                  leading: Icon(
                    item.read
                        ? Icons.notifications_none
                        : Icons.notifications_active_outlined,
                  ),
                  title: Text(item.title),
                  subtitle: Text(details.join('\n')),
                  trailing: item.read
                      ? null
                      : TextButton(
                          onPressed: () async {
                            try {
                              await ref
                                  .read(motorRepositoryProvider)
                                  .markNotificationRead(item.id);
                              await _reload();
                            } catch (error) {
                              if (mounted) showError(context, error);
                            }
                          },
                          child: const Text('Tandai dibaca'),
                        ),
                ),
              );
            }).toList(),
          ),
        );
      },
    ),
  );
}

class DiagnosticStartScreen extends ConsumerStatefulWidget {
  const DiagnosticStartScreen({super.key});
  @override
  ConsumerState<DiagnosticStartScreen> createState() =>
      _DiagnosticStartScreenState();
}

class _DiagnosticStartScreenState extends ConsumerState<DiagnosticStartScreen> {
  late Future<List<Motorcycle>> _motorcycles;
  Future<List<DiagnosticCatalogComponent>>? _componentsFuture;
  String? _motorId;
  DiagnosticComponent? _component;
  @override
  void initState() {
    super.initState();
    _motorcycles = ref.read(motorRepositoryProvider).motorcycles();
  }

  void _loadComponents(Motorcycle motorcycle) {
    _componentsFuture = ref
        .read(motorRepositoryProvider)
        .diagnosticComponents(
          driveType: motorcycle.driveType,
          coolingType: motorcycle.coolingType,
        );
    _component = null;
  }

  Future<void> _reloadMotorcycles() async {
    final refreshedMotorcycles = ref
        .read(motorRepositoryProvider)
        .motorcycles();
    setState(() {
      _motorcycles = refreshedMotorcycles;
    });
    await refreshedMotorcycles;
  }

  bool _isKnownCompatible(
    DiagnosticComponent component,
    Motorcycle motorcycle,
  ) {
    if (component.code == 'chain-gears') {
      final drive = motorcycle.driveType?.toLowerCase().trim();
      if (drive == null || drive.isEmpty || drive == 'unknown') return false;
      return RegExp(r'chain|rantai').hasMatch(drive) &&
          !RegExp(r'cvt|belt|sabuk').hasMatch(drive);
    }
    if (component.code == 'cooling-system') {
      final cooling = motorcycle.coolingType?.toLowerCase().trim();
      if (cooling == null || cooling.isEmpty || cooling == 'unknown')
        return false;
      return RegExp(r'liquid|water|cairan|radiator').hasMatch(cooling) &&
          !RegExp(r'air.?cooled|udara').hasMatch(cooling);
    }
    return true;
  }

  Widget _catalogError(Object error, Motorcycle motorcycle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(ApiClient.toApiException(error).message),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => setState(() => _loadComponents(motorcycle)),
        icon: const Icon(Icons.refresh),
        label: const Text('Coba muat katalog lagi'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Pemeriksaan awal',
    body: FutureBuilder<List<Motorcycle>>(
      future: _motorcycles,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return loadingView();
        if (snapshot.hasError)
          return errorView(snapshot.error!, _reloadMotorcycles);
        final motorcycles = snapshot.data ?? [];
        if (motorcycles.isEmpty)
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Tambahkan motor terlebih dahulu untuk memulai pemeriksaan.',
              ),
            ),
          );
        final selected =
            motorcycles.where((item) => item.id == _motorId).firstOrNull ??
            motorcycles.first;
        if (_motorId != selected.id) {
          _motorId = selected.id;
          _loadComponents(selected);
        } else if (_componentsFuture == null) {
          _loadComponents(selected);
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Pilih motor dan komponen yang ingin diperiksa. Pertanyaan akan diajukan satu per satu.',
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              value: _motorId,
              decoration: const InputDecoration(labelText: 'Motor'),
              items: motorcycles
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.title),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                final motorcycle = motorcycles
                    .where((item) => item.id == value)
                    .firstOrNull;
                if (motorcycle == null) return;
                setState(() {
                  _motorId = value;
                  _loadComponents(motorcycle);
                });
              },
            ),
            const SizedBox(height: 20),
            const SectionTitle('Komponen'),
            FutureBuilder<List<DiagnosticCatalogComponent>>(
              future: _componentsFuture,
              builder: (context, componentSnapshot) {
                if (componentSnapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (componentSnapshot.hasError) {
                  return _catalogError(componentSnapshot.error!, selected);
                }
                final compatible = (componentSnapshot.data ?? [])
                    .map(DiagnosticComponent.forCatalog)
                    .whereType<DiagnosticComponent>()
                    .where(
                      (component) => _isKnownCompatible(component, selected),
                    )
                    .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (compatible.isEmpty)
                      const Text(
                        'Katalog API tidak memiliki komponen diagnosis yang diketahui dan sesuai dengan spesifikasi motor ini.',
                      ),
                    ...compatible.map(
                      (component) => Card(
                        color: _component?.catalogId == component.catalogId
                            ? Theme.of(context).colorScheme.primaryContainer
                            : null,
                        child: RadioListTile<String>(
                          value: component.catalogId ?? component.code,
                          groupValue: _component == null
                              ? null
                              : (_component!.catalogId ?? _component!.code),
                          title: Text(component.name),
                          subtitle: Text(
                            '${component.questions.length} pertanyaan dasar',
                          ),
                          onChanged: (_) =>
                              setState(() => _component = component),
                        ),
                      ),
                    ),
                    if (selected.driveType == null ||
                        selected.driveType == 'unknown' ||
                        selected.coolingType == null ||
                        selected.coolingType == 'unknown')
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Builder(
                          builder: (context) {
                            final missing = [
                              if (selected.driveType == null ||
                                  selected.driveType == 'unknown')
                                'tipe penggerak',
                              if (selected.coolingType == null ||
                                  selected.coolingType == 'unknown')
                                'sistem pendingin',
                            ].join(' dan ');
                            final label =
                                '${missing[0].toUpperCase()}${missing.substring(1)}';
                            return Text(
                              '$label belum diketahui. Komponen yang relevansinya belum dapat dipastikan tidak ditampilkan.',
                              style: TextStyle(color: context.palette.muted),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _component == null
                  ? null
                  : () => _start(selected, _component!),
              child: const Text('Mulai pemeriksaan'),
            ),
          ],
        );
      },
    ),
  );

  Future<void> _start(
    Motorcycle motorcycle,
    DiagnosticComponent component,
  ) async {
    try {
      final componentId = component.catalogId;
      if (componentId == null || componentId.isEmpty) {
        throw const ApiException('ID komponen katalog API tidak tersedia.');
      }
      final session = await ref
          .read(motorRepositoryProvider)
          .startDiagnostic(motorcycle.id, componentId);
      if (session.id.isEmpty)
        throw const ApiException(
          'Server tidak mengembalikan ID sesi diagnosis.',
        );
      if (mounted)
        context.push(
          '/diagnostics/interview/${Uri.encodeComponent(component.code)}',
          extra: DiagnosticRouteArgs(motorcycle, component, session),
        );
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }
}
