import 'dart:convert';

import 'package:flutter/foundation.dart';

Object? _first(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    if (json.containsKey(key)) return json[key];
  }
  return null;
}

String? _string(Object? value) => value == null ? null : value.toString();

int? _int(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value');

num? _num(Object? value) =>
    value is num ? value : num.tryParse('${value ?? ''}');

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.tryParse(value.toString());

List<Map<String, dynamic>> _maps(Object? value) =>
    value is List ? value.whereType<Map>().map(_map).toList() : const [];

Map<String, dynamic> _map(Object? value) => value is Map
    ? value.map((key, value) => MapEntry(key.toString(), value))
    : <String, dynamic>{};

@immutable
class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    this.name,
    this.phone,
    this.avatarUpdatedAt,
  });

  final String id;
  final String email;
  final String? name;
  final String? phone;
  final DateTime? avatarUpdatedAt;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: _string(_first(json, ['id', 'userId', 'user_id'])) ?? '',
    email: _string(json['email']) ?? '',
    name: _string(json['name']),
    phone: _string(json['phone']),
    avatarUpdatedAt: _date(json['avatarUpdatedAt']),
  );
}

@immutable
class Motorcycle {
  const Motorcycle({
    required this.id,
    required this.brand,
    required this.model,
    this.productionYear,
    this.category,
    this.variant,
    this.odometerKm,
    this.driveType,
    this.coolingType,
    this.fuelSystem,
    this.frontBrakeType,
    this.rearBrakeType,
    this.usageProfile = 'normal',
  });

  final String id;
  final String brand;
  final String model;
  final int? productionYear;
  final String? category;
  final String? variant;
  final int? odometerKm;
  final String? driveType;
  final String? coolingType;
  /// fi | carburetor
  final String? fuelSystem;
  /// disc | drum
  final String? frontBrakeType;
  final String? rearBrakeType;
  final String usageProfile;

  String get title => '$brand $model';

  factory Motorcycle.fromJson(Map<String, dynamic> json) {
    final specs = _map(json['specifications']);
    return Motorcycle(
      id: _string(_first(json, ['id', 'motorcycleId', 'motorcycle_id'])) ?? '',
      brand: _string(json['brand']) ?? 'Merek tidak diketahui',
      model: _string(json['model']) ?? 'Model tidak diketahui',
      productionYear: _int(
        _first(json, ['productionYear', 'production_year', 'year']),
      ),
      category: _string(json['category']),
      variant: _string(json['variant']),
      odometerKm: _int(
        _first(json, [
          'currentOdometer',
          'odometerKm',
          'odometer_km',
          'odometer',
        ]),
      ),
      driveType: _string(
        _first(json, ['driveType', 'drive_type']) ?? specs['driveType'],
      ),
      coolingType: _string(
        _first(json, ['coolingType', 'cooling_type']) ?? specs['coolingType'],
      ),
      fuelSystem: _string(json['fuelSystem']),
      frontBrakeType: _string(json['frontBrakeType']),
      rearBrakeType: _string(json['rearBrakeType']),
      usageProfile: _string(json['usageProfile']) ?? 'normal',
    );
  }
}

/// Fuel system and brake types fixed for a model and production year (from the API's spec table).
/// A null fact is the user's choice; [notes] says why it is left open.
@immutable
class ModelSpecs {
  const ModelSpecs({this.covered = false, this.facts = const {}, this.notes = const {}});

  static const factKeys = ['fuelSystem', 'frontBrakeType', 'rearBrakeType'];

  final bool covered;
  final Map<String, String?> facts;
  final Map<String, String> notes;

  String? operator [](String fact) => facts[fact];

  factory ModelSpecs.fromJson(Map<String, dynamic> json) {
    final notes = _map(json['notes']);
    return ModelSpecs(
      covered: json['covered'] == true,
      facts: {for (final fact in factKeys) fact: _string(json[fact])},
      notes: {
        for (final entry in notes.entries)
          if (entry.value != null) entry.key: entry.value.toString(),
      },
    );
  }
}

@immutable
class MaintenanceRecord {
  const MaintenanceRecord({
    required this.id,
    required this.type,
    this.componentName,
    this.date,
    this.odometerKm,
    this.description,
    this.cost,
    this.photoCount = 0,
    this.items = const [],
  });

  final String id;
  final String type;
  /// (componentId, task, itemName) per item, for per-component history.
  final List<({String? componentId, String? task, String name})> items;
  final String? componentName;
  final DateTime? date;
  final int? odometerKm;
  final String? description;
  final num? cost;
  final int photoCount;

  factory MaintenanceRecord.fromJson(Map<String, dynamic> json) {
    final component = _map(json['component']);
    // The API stores `performedAt` / `odometerValue` / `notes` and keeps the
    // component label inside `items[]`; legacy key names are accepted too so
    // older payloads still render.
    final dateText = _string(
      _first(json, [
        'performedAt',
        'performed_at',
        'maintenanceDate',
        'maintenance_date',
        'date',
      ]),
    );
    final items = json['items'];
    final firstItem = items is List && items.isNotEmpty && items.first is Map
        ? _map(items.first)
        : const <String, dynamic>{};
    return MaintenanceRecord(
      id: _string(json['id']) ?? '',
      type: _string(json['type']) ?? 'Perawatan',
      componentName: _string(
        _first(json, ['componentName', 'component_name']) ??
            firstItem['itemName'] ??
            firstItem['item_name'] ??
            component['name'],
      ),
      date: dateText == null ? null : DateTime.tryParse(dateText),
      odometerKm: _int(
        _first(json, ['odometerValue', 'odometer_value', 'odometerKm', 'odometer_km']),
      ),
      description: _string(
        _first(json, ['notes', 'description']) ?? firstItem['notes'],
      ),
      // Prisma serialises Decimal columns as strings, e.g. "85000".
      cost: _num(_first(json, ['cost', 'costAmount'])),
      photoCount: _int(_map(json['_count'])['photos']) ?? 0,
      items: _maps(json['items'])
          .map((item) => (
                componentId: _string(item['componentId']),
                task: _string(item['task']),
                name: _string(item['itemName']) ?? '',
              ))
          .toList(),
    );
  }
}

@immutable
class MaintenanceSchedule {
  const MaintenanceSchedule({
    required this.id,
    required this.title,
    this.status,
    this.dueDate,
    this.dueOdometer,
    this.sourceReference,
    this.computed,
    this.ruleId,
    this.componentId,
    this.componentCode,
    this.sourceVersion,
    this.sourceNote,
    this.conditionPercent,
    this.remainingKm,
    this.remainingDays,
    this.usageCondition,
    this.usageProfileApplied = false,
    this.lastServiceAt,
    this.lastServiceOdometer,
    this.task,
    this.taskLabel,
    this.componentGroup,
    this.componentDescription,
    this.overdueOdometer,
    this.overdueDate,
    this.intervalKmMin,
    this.intervalKmMax,
    this.intervalMonthsMin,
    this.intervalMonthsMax,
    this.atKm,
    this.signs,
    this.heavyUseApplied = false,
    this.missingFacts = const [],
  });

  final String id;
  final String title;
  final String? status;
  final DateTime? dueDate;
  final int? dueOdometer;
  final String? sourceReference;
  final bool? computed;
  final String? ruleId;
  final String? componentId;
  final String? componentCode;
  final String? sourceVersion;
  final String? sourceNote;
  final int? conditionPercent;
  final int? remainingKm;
  final int? remainingDays;
  final String? usageCondition;
  final bool usageProfileApplied;
  final DateTime? lastServiceAt;
  final int? lastServiceOdometer;
  /// inspect | clean | adjust | replace | service (category rules); null for older per-model rules.
  final String? task;
  final String? taskLabel;
  final String? componentGroup;
  final String? componentDescription;
  final int? overdueOdometer;
  final DateTime? overdueDate;
  final int? intervalKmMin;
  final int? intervalKmMax;
  final int? intervalMonthsMin;
  final int? intervalMonthsMax;
  final int? atKm;
  final String? signs;
  final bool heavyUseApplied;
  /// Motor facts the user still has to fill in before this task can be scheduled (e.g. "jenis rem depan").
  final List<String> missingFacts;

  /// e.g. "Ganti oli mesin"; falls back to the component name for older rules.
  String get taskTitle => taskLabel == null ? title : '$taskLabel ${title[0].toLowerCase()}${title.substring(1)}';

  bool get isReliable =>
      sourceReference?.trim().isNotEmpty == true && computed != false;

  factory MaintenanceSchedule.fromJson(Map<String, dynamic> json) {
    final component = _map(json['component']);
    // The API nests the component under `rule.component` and reports due state
    // as `dueStatus`; `source` is an object carrying `reference` + `version`.
    final rule = _map(json['rule']);
    final ruleComponent = _map(rule['component']);
    final source = _first(json, [
      'sourceReference',
      'source_reference',
      'source',
    ]);
    final dateText = _string(
      _first(json, ['dueDate', 'due_date', 'nextDueDate', 'next_due_date']),
    );
    return MaintenanceSchedule(
      id: _string(json['id']) ?? '',
      title:
          _string(
            _first(json, ['title', 'name', 'componentName']) ??
                component['name'] ??
                ruleComponent['name'],
          ) ??
          'Jadwal perawatan',
      status: _string(_first(json, ['dueStatus', 'due_status', 'status'])),
      dueDate: dateText == null ? null : DateTime.tryParse(dateText),
      dueOdometer: _int(
        _first(json, ['dueOdometer', 'due_odometer', 'dueMileage', 'due_mileage']),
      ),
      sourceReference: source is Map
          ? _string(_first(_map(source), ['reference', 'title', 'url']))
          : _string(source),
      computed: json['computed'] is bool ? json['computed'] as bool : null,
      ruleId: _string(json['ruleId'] ?? rule['id']),
      componentId: _string(json['componentId'] ?? rule['componentId'] ?? ruleComponent['id'] ?? component['id']),
      componentCode: _string(component['code'] ?? ruleComponent['code']),
      sourceVersion: source is Map ? _string(_map(source)['version']) : null,
      sourceNote: source is Map ? _string(_map(source)['note']) : null,
      conditionPercent: _int(json['conditionPercent']),
      remainingKm: _int(json['remainingKm']),
      remainingDays: _int(json['remainingDays']),
      usageCondition: _string(json['usageCondition']),
      usageProfileApplied: json['usageProfileApplied'] == true,
      lastServiceAt: _date(_map(json['lastService'] ?? json['lastRecord'])['performedAt']),
      lastServiceOdometer: _int(_map(json['lastService'] ?? json['lastRecord'])['odometerValue']),
      task: _string(json['task']),
      taskLabel: _string(json['taskLabel']),
      componentGroup: _string(component['group']),
      componentDescription: _string(component['description']),
      overdueOdometer: _int(json['overdueOdometer']),
      overdueDate: _date(json['overdueDate']),
      intervalKmMin: _int(_map(json['interval'])['kmMin']),
      intervalKmMax: _int(_map(json['interval'])['kmMax']),
      intervalMonthsMin: _int(_map(json['interval'])['monthsMin']),
      intervalMonthsMax: _int(_map(json['interval'])['monthsMax']),
      atKm: _int(_map(json['interval'])['atKm']),
      signs: _string(json['signs']),
      heavyUseApplied: json['heavyUseApplied'] == true,
      missingFacts: (json['missingFacts'] is List ? json['missingFacts'] as List : const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    this.body,
    this.read = false,
    this.createdAt,
  });

  final String id;
  final String title;
  final String? body;
  final bool read;
  final DateTime? createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final dateText = _string(_first(json, ['createdAt', 'created_at']));
    return AppNotification(
      id: _string(json['id']) ?? '',
      title: _string(_first(json, ['title', 'subject'])) ?? 'Pengingat',
      body: _string(_first(json, ['body', 'message', 'description'])),
      read: _first(json, ['read', 'isRead', 'is_read']) == true,
      createdAt: dateText == null ? null : DateTime.tryParse(dateText),
    );
  }
}

@immutable
class DiagnosticCatalogComponent {
  const DiagnosticCatalogComponent({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
  });

  final String id;
  final String code;
  final String name;
  final String category;

  factory DiagnosticCatalogComponent.fromJson(Map<String, dynamic> json) =>
      DiagnosticCatalogComponent(
        id: _string(_first(json, ['id', 'componentId', 'component_id'])) ?? '',
        code: _string(json['code']) ?? '',
        name: _string(json['name']) ?? '',
        category: _string(json['category']) ?? '',
      );
}

@immutable
class DiagnosticQuestion {
  const DiagnosticQuestion({
    required this.id,
    required this.text,
    this.options = const [],
    this.answerType = 'single_choice',
    this.sequence,
    this.isFollowUp = false,
    this.answered = false,
  });

  final String id;
  final String text;
  final List<String> options;
  final String answerType;
  final int? sequence;
  final bool isFollowUp;
  final bool answered;

  factory DiagnosticQuestion.fromJson(
    Map<String, dynamic> json, {
    bool followUp = false,
  }) {
    final rawOptions = _first(json, ['options', 'optionsJson', 'options_json']);
    final options = rawOptions is String
        ? _decodeStringList(rawOptions)
        : rawOptions is List
        ? rawOptions.map((value) => value.toString()).toList()
        : const <String>[];
    final questionType =
        _string(
          _first(json, [
            'answerType',
            'answer_type',
            'questionType',
            'question_type',
            'type',
          ]),
        ) ??
        'free_text';
    return DiagnosticQuestion(
      id: _string(_first(json, ['id', 'questionId', 'question_id'])) ?? '',
      text:
          _string(
            _first(json, ['question', 'text', 'questionText', 'question_text']),
          ) ??
          '',
      options: options,
      answerType: questionType,
      sequence: _int(
        _first(json, ['sequence', 'sequenceNumber', 'sequence_number']),
      ),
      isFollowUp: followUp || _isFollowUp(json),
      answered:
          _first(json, ['answered', 'isAnswered', 'is_answered']) == true ||
          (json['answers'] is List && (json['answers'] as List).isNotEmpty),
    );
  }
}

List<String> _decodeStringList(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List)
      return decoded.map((value) => value.toString()).toList();
  } catch (_) {
    // Invalid/opaque catalog data is not presented as answer choices.
  }
  return const [];
}

bool _isFollowUp(Map<String, dynamic> question) =>
    _string(_first(question, ['generatedBy', 'generated_by'])) == 'llm';

@immutable
class DiagnosticSession {
  const DiagnosticSession({
    required this.id,
    this.status,
    this.currentQuestion,
    this.questions = const [],
    this.followUpCount = 0,
    this.result,
  });

  final String id;
  final String? status;
  final DiagnosticQuestion? currentQuestion;
  final List<DiagnosticQuestion> questions;
  final int followUpCount;
  final Map<String, dynamic>? result;

  factory DiagnosticSession.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'];
    final questions = rawQuestions is List
        ? rawQuestions.whereType<Map>().map((item) {
            final question = DiagnosticQuestion.fromJson(_map(item));
            return DiagnosticQuestion(
              id: question.id,
              text: question.text,
              options: question.options,
              answerType: question.answerType,
              sequence: question.sequence,
              answered: question.answered,
              isFollowUp: question.isFollowUp,
            );
          }).toList()
        : const <DiagnosticQuestion>[];
    final nextRaw = _first(json, ['nextQuestion', 'next_question']);
    final currentRaw = _first(json, ['currentQuestion', 'current_question']);
    final questionRaw = nextRaw ?? currentRaw;
    final resultRaw = json['result'];
    final nextQuestion = questionRaw is Map
        ? DiagnosticQuestion.fromJson(
            _map(questionRaw),
            followUp: _isFollowUp(_map(questionRaw)),
          )
        : null;
    final lastQuestion = questions.isEmpty ? null : questions.last;
    final currentQuestion =
        nextQuestion ??
        (lastQuestion != null && !lastQuestion.answered ? lastQuestion : null);
    final action = _string(json['action']);
    return DiagnosticSession(
      id: _string(_first(json, ['id', 'sessionId', 'session_id'])) ?? '',
      status:
          _string(json['status']) ??
          (action == 'complete' ? 'completed' : null),
      currentQuestion: currentQuestion,
      questions: questions,
      followUpCount:
          _int(_first(json, ['followUpCount', 'follow_up_count'])) ??
          questions.where((question) => question.isFollowUp).length,
      result: resultRaw is Map ? _map(resultRaw) : null,
    );
  }
}

@immutable
class DiagnosticComponent {
  const DiagnosticComponent({
    required this.code,
    required this.name,
    required this.questions,
    this.catalogId,
  });

  final String code;
  final String name;
  final List<DiagnosticQuestion> questions;
  final String? catalogId;

  DiagnosticComponent bind(DiagnosticCatalogComponent catalog) =>
      DiagnosticComponent(
        code: catalog.code,
        name: catalog.name,
        questions: questions,
        catalogId: catalog.id,
      );

  static DiagnosticComponent? forCatalog(DiagnosticCatalogComponent catalog) {
    final normalized = catalog.code.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '',
    );
    final key = _catalogAliases[normalized];
    final definition = key == null ? null : _definitions[key];
    return definition?.bind(catalog);
  }

  static const Map<String, String> _catalogAliases = {
    // Only canonical seeded component codes are selectable. Descriptions and
    // names must not cause custom catalog components to appear here.
    'brakes': 'brakes',
    'engineoil': 'engine-oil',
    'battery': 'battery',
    'tires': 'tires',
    'chaingears': 'chain-gears',
    'sparkplug': 'spark-plug',
    'airfilter': 'air-filter',
    'coolingsystem': 'cooling-system',
  };

  static final Map<String, DiagnosticComponent> _definitions = {
    for (final component in _allDefinitions) component.code: component,
  };

  static final List<DiagnosticComponent> _allDefinitions = [
    DiagnosticComponent(
      code: 'brakes',
      name: 'Sistem rem',
      questions: _questions('rem', [
        (
          'Bagaimana rasanya ketika kamu menekan tuas rem?',
          ['Normal', 'Terlalu dalam', 'Terlalu keras', 'Lembek'],
        ),
        (
          'Apakah pengereman terasa kurang pakem?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Apakah terdengar bunyi ketika rem digunakan?',
          ['Tidak ada', 'Berdecit', 'Bergesekan', 'Bunyi lainnya'],
        ),
        (
          'Apakah motor terasa bergetar ketika melakukan pengereman?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Kapan terakhir kali sistem rem diperiksa atau kampas rem diganti?',
          [
            'Kurang dari 1 bulan',
            '1–6 bulan',
            'Lebih dari 6 bulan',
            'Tidak ingat',
          ],
        ),
      ]),
    ),
    DiagnosticComponent(
      code: 'engine-oil',
      name: 'Oli mesin',
      questions: _questions('oli', [
        (
          'Kapan terakhir kali kamu mengganti oli mesin?',
          [
            'Kurang dari 1 bulan',
            '1–3 bulan',
            'Lebih dari 3 bulan',
            'Tidak ingat',
          ],
        ),
        (
          'Berapa kilometer motor berjalan sejak penggantian oli terakhir?',
          const [],
        ),
        (
          'Apakah volume oli pernah terlihat berkurang?',
          ['Ya', 'Tidak', 'Belum pernah diperiksa'],
        ),
        (
          'Apakah mesin terasa lebih kasar dari biasanya?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Apakah mesin terdengar lebih berisik dari biasanya?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
      ]),
    ),
    DiagnosticComponent(
      code: 'battery',
      name: 'Aki',
      questions: _questions('aki', [
        (
          'Apakah motor sulit dinyalakan menggunakan starter elektrik?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Apakah lampu utama terlihat lebih redup dari biasanya?',
          ['Ya', 'Tidak', 'Tidak tahu'],
        ),
        (
          'Apakah klakson terdengar lebih lemah?',
          ['Ya', 'Tidak', 'Tidak tahu'],
        ),
        (
          'Apakah panel indikator pernah mati atau berkedip tidak normal?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Kapan terakhir kali aki diganti?',
          [
            'Kurang dari 6 bulan',
            '6–12 bulan',
            'Lebih dari 1 tahun',
            'Tidak ingat',
          ],
        ),
      ]),
    ),
    DiagnosticComponent(
      code: 'tires',
      name: 'Ban',
      questions: _questions('ban', [
        (
          'Bagaimana kondisi permukaan ban saat dilihat?',
          ['Normal', 'Mulai gundul', 'Retak', 'Benjol'],
        ),
        ('Apakah tekanan ban terasa berkurang?', ['Ya', 'Tidak', 'Tidak tahu']),
        ('Apakah ban pernah mengalami kebocoran?', ['Ya', 'Tidak']),
        (
          'Apakah motor terasa kurang stabil ketika dikendarai?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Kapan terakhir kali tekanan dan kondisi ban diperiksa?',
          [
            'Kurang dari 1 minggu',
            '1–4 minggu',
            'Lebih dari 1 bulan',
            'Tidak ingat',
          ],
        ),
      ]),
    ),
    DiagnosticComponent(
      code: 'chain-gears',
      name: 'Rantai dan gear',
      questions: _questions('rantai', [
        ('Apakah rantai motor terlihat kendur?', ['Ya', 'Tidak', 'Tidak tahu']),
        (
          'Apakah terdengar suara berisik dari area rantai ketika motor berjalan?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Apakah rantai terasa tersendat ketika roda berputar?',
          ['Ya', 'Tidak', 'Tidak tahu'],
        ),
        (
          'Apakah gigi gear terlihat aus atau tidak rata?',
          ['Ya', 'Tidak', 'Belum diperiksa'],
        ),
        (
          'Kapan terakhir kali rantai dibersihkan dan dilumasi?',
          [
            'Kurang dari 1 minggu',
            '1–4 minggu',
            'Lebih dari 1 bulan',
            'Tidak ingat',
          ],
        ),
      ]),
    ),
    DiagnosticComponent(
      code: 'spark-plug',
      name: 'Busi',
      questions: _questions('busi', [
        ('Apakah motor sulit dinyalakan?', ['Ya', 'Tidak', 'Kadang-kadang']),
        (
          'Apakah mesin sering mati sendiri ketika langsam?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Apakah tarikan motor terasa lebih lemah dari biasanya?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Apakah mesin terasa tersendat ketika akselerasi?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Kapan terakhir kali busi diperiksa atau diganti?',
          [
            'Kurang dari 6 bulan',
            '6–12 bulan',
            'Lebih dari 1 tahun',
            'Tidak ingat',
          ],
        ),
      ]),
    ),
    DiagnosticComponent(
      code: 'air-filter',
      name: 'Filter udara',
      questions: _questions('filter', [
        (
          'Kapan terakhir kali filter udara dibersihkan atau diganti?',
          [
            'Kurang dari 1 bulan',
            '1–3 bulan',
            'Lebih dari 3 bulan',
            'Tidak ingat',
          ],
        ),
        (
          'Apakah motor sering digunakan di jalan berdebu?',
          ['Sering', 'Kadang-kadang', 'Jarang'],
        ),
        (
          'Apakah tarikan motor terasa lebih berat dari biasanya?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Apakah konsumsi bahan bakar terasa lebih boros?',
          ['Ya', 'Tidak', 'Tidak tahu'],
        ),
        (
          'Apakah filter udara pernah diperiksa secara langsung?',
          ['Ya, bersih', 'Ya, kotor', 'Belum pernah diperiksa'],
        ),
      ]),
    ),
    DiagnosticComponent(
      code: 'cooling-system',
      name: 'Sistem pendingin',
      questions: _questions('pendingin', [
        (
          'Apakah indikator suhu mesin pernah menunjukkan kondisi panas berlebih?',
          ['Ya', 'Tidak', 'Tidak tahu'],
        ),
        (
          'Apakah mesin terasa lebih panas dari biasanya?',
          ['Ya', 'Tidak', 'Kadang-kadang'],
        ),
        (
          'Apakah pernah melihat cairan pendingin menetes dari motor?',
          ['Ya', 'Tidak', 'Tidak tahu'],
        ),
        (
          'Apakah volume cairan pendingin pernah terlihat berkurang?',
          ['Ya', 'Tidak', 'Belum pernah diperiksa'],
        ),
        (
          'Kapan terakhir kali sistem pendingin diperiksa atau cairan pendingin diganti?',
          [
            'Kurang dari 6 bulan',
            '6–12 bulan',
            'Lebih dari 1 tahun',
            'Tidak ingat',
          ],
        ),
      ]),
    ),
  ];

  static List<DiagnosticComponent> get all => _allDefinitions;

  static List<DiagnosticQuestion> _questions(
    String prefix,
    List<(String, List<String>)> source,
  ) => List.generate(source.length, (index) {
    final entry = source[index];
    return DiagnosticQuestion(
      id: '${prefix}_${index + 1}',
      text: entry.$1,
      options: entry.$2,
      answerType: entry.$2.isEmpty ? 'free_text' : 'single_choice',
    );
  });
}

const usageProfileLabels = <String, String>{
  'normal': 'Normal',
  'heavy_traffic': 'Sering macet',
  'flood': 'Sering melewati banjir',
  'rough_road': 'Jalan rusak',
  'commercial': 'Komersial (ojek/kurir)',
};

String usageProfileLabel(String? code) =>
    usageProfileLabels[code ?? 'normal'] ?? (code ?? 'Normal');

/// `GET /motorcycles/:id/schedules`: `reliable` is false when no sourced rule matches.
@immutable
class ScheduleOverview {
  const ScheduleOverview({
    required this.reliable,
    required this.schedules,
    this.message,
    this.usageProfile = 'normal',
    this.category,
    this.coverage,
    this.coolingType,
    this.sourceReference,
    this.sourceVersion,
    this.heavyUseApplied = false,
    this.symptomChecks = const [],
    this.notes = const [],
  });

  final bool reliable;
  final List<MaintenanceSchedule> schedules;
  final String? message;
  final String usageProfile;
  final String? category;
  /// covered | model_not_covered | category_without_data | category_unknown (null for older per-model rules).
  final String? coverage;
  final String? coolingType;
  final String? sourceReference;
  final String? sourceVersion;
  final bool heavyUseApplied;
  /// Items the source says to check only when symptoms appear (no schedule).
  final List<MaintenanceSchedule> symptomChecks;
  /// Type-dependent tasks shown as notes without a schedule.
  final List<MaintenanceSchedule> notes;

  int count(String status) => schedules.where((s) => s.status == status).length;

  factory ScheduleOverview.fromJson(Object? raw) {
    if (raw is List) {
      return ScheduleOverview(
        reliable: raw.isNotEmpty,
        schedules: raw.whereType<Map>().map((e) => MaintenanceSchedule.fromJson(_map(e))).toList(),
      );
    }
    final json = _map(raw);
    return ScheduleOverview(
      reliable: json['reliable'] == true,
      message: _string(json['message']),
      usageProfile: _string(json['usageProfile']) ?? 'normal',
      schedules: _maps(json['schedules']).map(MaintenanceSchedule.fromJson).toList(),
      category: _string(json['category']),
      coverage: _string(json['coverage']),
      coolingType: _string(json['coolingType']),
      sourceReference: _string(_map(json['source'])['reference']),
      sourceVersion: _string(_map(json['source'])['version']),
      heavyUseApplied: json['heavyUseApplied'] == true,
      symptomChecks: _maps(json['symptomChecks']).map(MaintenanceSchedule.fromJson).toList(),
      notes: _maps(json['notes']).map(MaintenanceSchedule.fromJson).toList(),
    );
  }
}

@immutable
class CostBucket {
  const CostBucket(this.label, this.total);
  final String label;
  final num total;
}

@immutable
class CostSummary {
  const CostSummary({
    required this.total,
    required this.recordCount,
    required this.pricedRecordCount,
    required this.byMonth,
    required this.byYear,
    required this.byType,
    this.averagePerMonth,
    this.monthsCovered,
  });

  final num total;
  final int recordCount;
  final int pricedRecordCount;
  final List<CostBucket> byMonth;
  final List<CostBucket> byYear;
  final List<CostBucket> byType;
  final num? averagePerMonth;
  final int? monthsCovered;

  factory CostSummary.fromJson(Map<String, dynamic> json) {
    List<CostBucket> buckets(String key, String labelKey) => _maps(json[key])
        .map((e) => CostBucket(_string(e[labelKey]) ?? '-', _num(e['total']) ?? 0))
        .toList();
    final estimate = _map(json['estimate']);
    return CostSummary(
      total: _num(json['total']) ?? 0,
      recordCount: _int(json['recordCount']) ?? 0,
      pricedRecordCount: _int(json['pricedRecordCount']) ?? 0,
      byMonth: buckets('byMonth', 'month'),
      byYear: buckets('byYear', 'year'),
      byType: buckets('byType', 'type'),
      averagePerMonth: _num(estimate['averagePerMonth']),
      monthsCovered: _int(estimate['monthsCovered']),
    );
  }
}

@immutable
class ChecklistItem {
  const ChecklistItem({required this.code, required this.label, required this.guidance});
  final String code;
  final String label;
  final String guidance;

  factory ChecklistItem.fromJson(Map<String, dynamic> json) => ChecklistItem(
    code: _string(json['code']) ?? '',
    label: _string(json['label']) ?? '',
    guidance: _string(json['guidance']) ?? '',
  );
}

@immutable
class WeeklyChecklist {
  const WeeklyChecklist({
    required this.items,
    required this.isDue,
    this.lastCompletedAt,
    this.nextDueAt,
    this.lastResults = const {},
  });

  final List<ChecklistItem> items;
  final bool isDue;
  final DateTime? lastCompletedAt;
  final DateTime? nextDueAt;
  /// itemName -> result ('ok' | 'needs_attention') from the last submission.
  final Map<String, String> lastResults;

  factory WeeklyChecklist.fromJson(Map<String, dynamic> json) => WeeklyChecklist(
    items: _maps(json['items']).map(ChecklistItem.fromJson).toList(),
    isDue: json['isDue'] == true,
    lastCompletedAt: _date(json['lastCompletedAt']),
    nextDueAt: _date(json['nextDueAt']),
    lastResults: {
      for (final item in _maps(_map(json['lastResult'])['items']))
        _string(item['itemName']) ?? '': _string(item['result']) ?? '',
    },
  );
}

@immutable
class ShareLink {
  const ShareLink({
    required this.id,
    required this.expiresAt,
    required this.active,
    this.createdAt,
    this.revokedAt,
    this.token,
    this.path,
  });

  final String id;
  final DateTime? expiresAt;
  final bool active;
  final DateTime? createdAt;
  final DateTime? revokedAt;
  /// Only present right after creation; the server stores just its hash.
  final String? token;
  final String? path;

  factory ShareLink.fromJson(Map<String, dynamic> json) => ShareLink(
    id: _string(json['id']) ?? '',
    expiresAt: _date(json['expiresAt']),
    active: json['active'] is bool ? json['active'] as bool : json['revokedAt'] == null,
    createdAt: _date(json['createdAt']),
    revokedAt: _date(json['revokedAt']),
    token: _string(json['token']),
    path: _string(json['path']),
  );
}

@immutable
class ServicePhoto {
  const ServicePhoto({required this.id, required this.mimeType, required this.sizeBytes});
  final String id;
  final String mimeType;
  final int sizeBytes;

  factory ServicePhoto.fromJson(Map<String, dynamic> json) => ServicePhoto(
    id: _string(json['id']) ?? '',
    mimeType: _string(json['mimeType']) ?? '',
    sizeBytes: _int(json['sizeBytes']) ?? 0,
  );
}


/// Last saved AI inspection of a component, as used for its condition.
@immutable
class ComponentInspection {
  const ComponentInspection({
    required this.sessionId,
    this.completedAt,
    this.odometerKm,
    this.symptomPercent,
    this.safetyWarning = false,
    this.daysAgo,
    this.kmAgo,
    this.stale = false,
    this.recheck = false,
    this.verdictLabel,
    this.summary,
    this.findings = const [],
  });

  final String sessionId;
  final DateTime? completedAt;
  final int? odometerKm;
  final int? symptomPercent;
  final bool safetyWarning;
  final int? daysAgo;
  final int? kmAgo;
  /// The part was serviced after this inspection, so it no longer counts.
  final bool stale;
  /// No sourced rule and the inspection is older than 30 days / 1,000 km.
  final bool recheck;
  final String? verdictLabel;
  final String? summary;
  final List<String> findings;

  factory ComponentInspection.fromJson(Map<String, dynamic> json) => ComponentInspection(
    sessionId: _string(json['sessionId']) ?? '',
    completedAt: _date(json['completedAt']),
    odometerKm: _int(json['odometerValue']),
    symptomPercent: _int(json['symptomPercent']),
    safetyWarning: json['safetyWarning'] == true,
    daysAgo: _int(json['daysAgo']),
    kmAgo: _int(json['kmAgo']),
    stale: json['stale'] == true,
    recheck: json['recheck'] == true,
    verdictLabel: _string(json['verdictLabel']),
    summary: _string(json['summary']),
    findings: [
      for (final symptom in _maps(json['possibleSymptoms']))
        [
          _string(symptom['name']),
          ...(symptom['evidence'] is List ? (symptom['evidence'] as List).map((e) => '$e') : const <String>[]),
        ].whereType<String>().join(' — '),
    ],
  );
}

/// One component of one motorcycle: status, interval left and (only with a saved inspection) condition.
@immutable
class ComponentStatus {
  const ComponentStatus({
    required this.componentId,
    required this.code,
    required this.name,
    required this.status,
    required this.statusLabel,
    this.group,
    this.description,
    this.priority,
    this.reasons = const [],
    this.conditionPercent,
    this.conditionBasis,
    this.intervalPercent,
    this.remainingKm,
    this.remainingDays,
    this.estimateDays,
    this.estimateBasis,
    this.estimateMissing,
    this.nextTask,
    this.nextTaskLabel,
    this.recommendation,
    this.inspection,
    this.diagnosable = false,
    this.signs,
    this.schedules = const [],
  });

  final String componentId;
  final String code;
  final String name;
  /// replace | overdue | check | soon | good | as_needed | no_data | unchecked
  final String status;
  final String statusLabel;
  final String? group;
  final String? description;
  /// 1 Perlu Diganti, 2 Terlambat Servis, 3 Perlu Diperiksa, 4 Mendekati Jadwal; null = not on Beranda.
  final int? priority;
  final List<String> reasons;
  final int? conditionPercent;
  final String? conditionBasis;
  final int? intervalPercent;
  final int? remainingKm;
  final int? remainingDays;
  final int? estimateDays;
  final String? estimateBasis;
  /// Set by the API when the km/day estimate needs more odometer history.
  final String? estimateMissing;
  final String? nextTask;
  final String? nextTaskLabel;
  final String? recommendation;
  final ComponentInspection? inspection;
  final bool diagnosable;
  final String? signs;
  final List<Map<String, dynamic>> schedules;

  bool get needsAttention => priority != null;

  /// Extra km the schedule counts for this part because of macet / tanjakan / turunan (the most worn
  /// schedule of the part); null when riding added nothing.
  ({int extraKm, List<String> reasons})? get ridingWear {
    ({int extraKm, List<String> reasons})? best;
    for (final schedule in schedules) {
      final wear = _map(schedule['ridingWear']);
      final extra = _int(wear['extraKm']) ?? 0;
      if (extra > 0 && (best == null || extra > best.extraKm)) {
        best = (extraKm: extra, reasons: wear['reasons'] is List ? (wear['reasons'] as List).map((e) => '$e').toList() : const <String>[]);
      }
    }
    return best;
  }

  /// The number to show and what it means: condition when inspected, otherwise the interval left.
  ({int value, bool isCondition})? get displayPercent {
    if (conditionPercent != null) return (value: conditionPercent!, isCondition: true);
    if (intervalPercent != null) return (value: intervalPercent!, isCondition: false);
    return null;
  }

  factory ComponentStatus.fromJson(Map<String, dynamic> json) {
    final next = _map(json['nextTask']);
    final inspection = json['inspection'];
    return ComponentStatus(
      componentId: _string(json['componentId']) ?? '',
      code: _string(json['code']) ?? '',
      name: _string(json['name']) ?? 'Komponen',
      status: _string(json['status']) ?? 'unchecked',
      statusLabel: _string(json['statusLabel']) ?? 'Belum diperiksa',
      group: _string(json['group']),
      description: _string(json['description']),
      priority: _int(json['priority']),
      reasons: json['reasons'] is List ? (json['reasons'] as List).map((e) => '$e').toList() : const [],
      conditionPercent: _int(json['conditionPercent']),
      conditionBasis: _string(json['conditionBasis']),
      intervalPercent: _int(json['intervalPercent']),
      remainingKm: _int(json['remainingKm']),
      remainingDays: _int(json['remainingDays']),
      estimateDays: _int(json['estimateDays']),
      estimateBasis: _string(json['estimateBasis']),
      estimateMissing: _string(json['estimateMissing']),
      nextTask: _string(next['task']),
      nextTaskLabel: _string(next['label']),
      recommendation: _string(json['recommendation']),
      inspection: inspection is Map ? ComponentInspection.fromJson(_map(inspection)) : null,
      diagnosable: json['diagnosable'] == true,
      signs: _string(json['signs']),
      schedules: _maps(json['schedules']),
    );
  }
}

@immutable
class ComponentStatusOverview {
  const ComponentStatusOverview({required this.reliable, this.message, this.currentOdometer, this.kmPerDay, this.components = const []});
  final bool reliable;
  final String? message;
  final int? currentOdometer;
  final num? kmPerDay;
  /// Already in Beranda order (priority, then the lower number).
  final List<ComponentStatus> components;

  List<ComponentStatus> get attention => components.where((c) => c.needsAttention).toList();

  factory ComponentStatusOverview.fromJson(Map<String, dynamic> json) => ComponentStatusOverview(
    reliable: json['reliable'] != false,
    message: _string(json['message']),
    currentOdometer: _int(json['currentOdometer']),
    kmPerDay: _num(json['kmPerDay']),
    components: _maps(json['components']).map(ComponentStatus.fromJson).where((c) => c.componentId.isNotEmpty).toList(),
  );
}

/// A service or a saved AI inspection of one component.
@immutable
class ComponentHistoryEntry {
  const ComponentHistoryEntry({
    required this.kind,
    required this.id,
    this.date,
    this.odometerKm,
    this.title,
    this.workshopName,
    this.cost,
    this.notes,
    this.symptomPercent,
    this.conditionPercent,
    this.verdictLabel,
    this.safetyWarning = false,
    this.summary,
  });

  /// service | inspection
  final String kind;
  final String id;
  final DateTime? date;
  final int? odometerKm;
  final String? title;
  final String? workshopName;
  final num? cost;
  final String? notes;
  final int? symptomPercent;
  final int? conditionPercent;
  final String? verdictLabel;
  final bool safetyWarning;
  final String? summary;

  bool get isInspection => kind == 'inspection';

  factory ComponentHistoryEntry.fromJson(Map<String, dynamic> json) => ComponentHistoryEntry(
    kind: _string(json['kind']) ?? 'service',
    id: _string(json['id']) ?? '',
    date: _date(json['date']),
    odometerKm: _int(json['odometerValue']),
    title: _string(json['title']),
    workshopName: _string(json['workshopName']),
    cost: _num(json['cost']),
    notes: _string(json['notes']),
    symptomPercent: _int(json['symptomPercent']),
    conditionPercent: _int(json['conditionPercent']),
    verdictLabel: _string(json['verdictLabel']),
    safetyWarning: json['safetyWarning'] == true,
    summary: _string(json['summary']),
  );
}
