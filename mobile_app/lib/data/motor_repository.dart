import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../trip/trip_models.dart';
import 'models.dart';
import 'api_client.dart';

class MotorRepository {
  MotorRepository(this._api);

  final ApiClient _api;

  Future<UserProfile> profile() async =>
      UserProfile.fromJson(_object(await _api.get('/users/me')));

  Future<UserProfile> updateProfile(Map<String, dynamic> values) async =>
      UserProfile.fromJson(
        _object(await _api.patch('/users/me', data: values)),
      );

  /// Profile photo bytes, or null when the user has none (404).
  Future<Uint8List?> avatarBytes() async {
    try {
      return await _bytes('/users/me/avatar');
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> uploadAvatar(Uint8List bytes, String fileName) async => _api.dio.put<dynamic>(
    '/users/me/avatar',
    data: FormData.fromMap({'photo': MultipartFile.fromBytes(bytes, filename: fileName)}),
  );

  Future<void> deleteAvatar() async => _api.delete('/users/me/avatar');

  Future<List<Motorcycle>> motorcycles() async =>
      _list(await _api.get('/motorcycles'))
          .map((item) => Motorcycle.fromJson(_object(item)))
          .toList();

  Future<Motorcycle> motorcycle(String id) async => Motorcycle.fromJson(
    _object(await _api.get('/motorcycles/${_segment(id)}')),
  );

  Future<ModelSpecs> modelSpecs(String brand, String model, int? year) async =>
      ModelSpecs.fromJson(_object(await _api.get(
        '/motorcycles/specs',
        queryParameters: {'brand': brand, 'model': model, if (year != null) 'year': year},
      )));

  Future<Motorcycle> createMotorcycle(Map<String, dynamic> values) async =>
      Motorcycle.fromJson(
        _object(await _api.post('/motorcycles', data: values)),
      );

  Future<Motorcycle> updateMotorcycle(
    String id,
    Map<String, dynamic> values,
  ) async => Motorcycle.fromJson(
    _object(await _api.patch('/motorcycles/${_segment(id)}', data: values)),
  );

  Future<void> deleteMotorcycle(String id) async =>
      _api.delete('/motorcycles/${_segment(id)}');

  Future<void> recordOdometer(
    String id,
    int odometerKm, {
    DateTime? recordedAt,
  }) async => _api.post(
    '/motorcycles/${_segment(id)}/odometer',
    data: {
      'odometerValue': odometerKm,
      if (recordedAt != null) 'recordedAt': recordedAt.toIso8601String(),
    },
  );

  Future<List<MaintenanceRecord>> maintenanceRecords(String id) async =>
      _list(await _api.get('/motorcycles/${_segment(id)}/maintenance-records'))
          .map((item) => MaintenanceRecord.fromJson(_object(item)))
          .toList();

  Future<MaintenanceRecord> createMaintenanceRecord(
    String id,
    Map<String, dynamic> values,
  ) async => MaintenanceRecord.fromJson(
    _object(
      await _api.post(
        '/motorcycles/${_segment(id)}/maintenance-records',
        data: values,
      ),
    ),
  );

  Future<void> createInspection(
    String id,
    Map<String, dynamic> values,
  ) async => _api.post(
    '/motorcycles/${_segment(id)}/inspections',
    data: values,
  );

  Future<List<Map<String, dynamic>>> inspections(String id) async =>
      _list(await _api.get('/motorcycles/${_segment(id)}/inspections'))
          .map(_object)
          .toList();

  Future<List<MaintenanceSchedule>> schedules(String id) async =>
      (await scheduleOverview(id)).schedules;

  Future<ScheduleOverview> scheduleOverview(String id) async =>
      ScheduleOverview.fromJson(
        await _api.get('/motorcycles/${_segment(id)}/schedules'),
      );

  Future<ComponentStatusOverview> componentStatus(String id) async =>
      ComponentStatusOverview.fromJson(
        _object(await _api.get('/motorcycles/${_segment(id)}/components/status')),
      );

  Future<List<ComponentHistoryEntry>> componentHistory(String motorcycleId, String componentId) async =>
      _maps(_object(await _api.get(
        '/motorcycles/${_segment(motorcycleId)}/components/${_segment(componentId)}/history',
      ))['entries'])
          .map(ComponentHistoryEntry.fromJson)
          .toList();

  Future<CostSummary> costSummary(String id) async => CostSummary.fromJson(
    _object(await _api.get('/motorcycles/${_segment(id)}/maintenance-costs')),
  );

  Future<WeeklyChecklist> weeklyChecklist(String id) async =>
      WeeklyChecklist.fromJson(
        _object(await _api.get('/motorcycles/${_segment(id)}/weekly-checklist')),
      );

  Future<void> submitWeeklyChecklist(
    String id, {
    required Map<String, String> results,
    Map<String, String> notes = const {},
    int? odometerValue,
  }) async => _api.post(
    '/motorcycles/${_segment(id)}/weekly-checklist',
    data: {
      if (odometerValue != null) 'odometerValue': odometerValue,
      'items': [
        for (final entry in results.entries)
          {
            'code': entry.key,
            'result': entry.value,
            if ((notes[entry.key] ?? '').trim().isNotEmpty)
              'notes': notes[entry.key]!.trim(),
          },
      ],
    },
  );

  Future<List<ShareLink>> shareLinks(String id) async =>
      _list(await _api.get('/motorcycles/${_segment(id)}/share-links'))
          .map((item) => ShareLink.fromJson(_object(item)))
          .toList();

  Future<ShareLink> createShareLink(String id, int expiresInDays) async =>
      ShareLink.fromJson(
        _object(
          await _api.post(
            '/motorcycles/${_segment(id)}/share-links',
            data: {'expiresInDays': expiresInDays},
          ),
        ),
      );

  Future<void> revokeShareLink(String id, String linkId) async => _api.delete(
    '/motorcycles/${_segment(id)}/share-links/${_segment(linkId)}',
  );

  /// Absolute URL for a server path such as `/api/v1/public/...`.
  String absoluteUrl(String path) =>
      Uri.parse(_api.dio.options.baseUrl).resolve(path).toString();

  Future<Uint8List> serviceHistoryPdf(String id) =>
      _bytes('/motorcycles/${_segment(id)}/service-history/pdf');

  Future<List<ServicePhoto>> photos(String motorcycleId, String recordId) async =>
      _list(await _api.get(_photosPath(motorcycleId, recordId)))
          .map((item) => ServicePhoto.fromJson(_object(item)))
          .toList();

  Future<ServicePhoto> uploadPhoto(
    String motorcycleId,
    String recordId,
    Uint8List bytes,
    String fileName,
  ) async => ServicePhoto.fromJson(
    _object(
      await _api.post(
        _photosPath(motorcycleId, recordId),
        data: FormData.fromMap({
          'photo': MultipartFile.fromBytes(bytes, filename: fileName),
        }),
      ),
    ),
  );

  Future<Uint8List> photoBytes(
    String motorcycleId,
    String recordId,
    String photoId,
  ) => _bytes('${_photosPath(motorcycleId, recordId)}/${_segment(photoId)}');

  Future<void> deletePhoto(
    String motorcycleId,
    String recordId,
    String photoId,
  ) async => _api.delete(
    '${_photosPath(motorcycleId, recordId)}/${_segment(photoId)}',
  );

  static String _photosPath(String motorcycleId, String recordId) =>
      '/motorcycles/${_segment(motorcycleId)}/maintenance-records/${_segment(recordId)}/photos';

  Future<Uint8List> _bytes(String path) async {
    final response = await _api.dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const []);
  }

  Future<List<AppNotification>> notifications() async =>
      _list(await _api.get('/notifications'))
          .map((item) => AppNotification.fromJson(_object(item)))
          .toList();

  Future<void> markNotificationRead(String id) async =>
      _api.patch('/notifications/${_segment(id)}/read', data: const {});

  Future<List<DiagnosticCatalogComponent>> diagnosticComponents({
    String? driveType,
    String? coolingType,
  }) async =>
      _list(
            await _api.get(
              '/components',
              queryParameters: {
                if (driveType != null && driveType.isNotEmpty)
                  'driveType': driveType,
                if (coolingType != null && coolingType.isNotEmpty)
                  'coolingType': coolingType,
              },
            ),
          )
          .map((item) => DiagnosticCatalogComponent.fromJson(_object(item)))
          .where(
            (component) => component.id.isNotEmpty && component.code.isNotEmpty,
          )
          .toList();

  Future<DiagnosticSession> startDiagnostic(
    String motorcycleId,
    String componentId,
  ) async => DiagnosticSession.fromJson(
    _object(
      await _api.post(
        '/diagnostics/sessions',
        data: {'motorcycleId': motorcycleId, 'componentId': componentId},
      ),
    ),
  );

  Future<DiagnosticSession> diagnosticSession(String id) async =>
      DiagnosticSession.fromJson(
        _object(await _api.get('/diagnostics/sessions/${_segment(id)}')),
      );

  Future<DiagnosticSession> answerDiagnostic(
    String sessionId, {
    required String questionId,
    String? answerValue,
    String? answerText,
  }) async => DiagnosticSession.fromJson(
    _object(
      await _api.post(
        '/diagnostics/sessions/${_segment(sessionId)}/answers',
        data: {
          'questionId': questionId,
          if (answerValue != null && answerValue.isNotEmpty)
            'answerValue': answerValue,
          if (answerText != null && answerText.isNotEmpty)
            'answerText': answerText,
        },
      ),
    ),
  );

  Future<Map<String, dynamic>> diagnosticResult(String id) async =>
      _object(await _api.get('/diagnostics/sessions/${_segment(id)}/result'));

  /// "Simpan hasil": only saved results count for the component condition.
  Future<void> saveDiagnostic(String sessionId) async =>
      _api.post('/diagnostics/sessions/${_segment(sessionId)}/save');

  /// Deletes one inspection (saved or not) with its answers and result.
  Future<void> deleteDiagnostic(String sessionId) async =>
      _api.delete('/diagnostics/sessions/${_segment(sessionId)}');

  Future<List<Map<String, dynamic>>> diagnosticHistory() async =>
      _list(await _api.get('/diagnostics/history')).map(_object).toList();

  /// GPS trip summaries (the route itself never leaves the phone).
  Future<List<TripRecord>> trips({String? motorcycleId, String? status}) async =>
      _list(await _api.get('/trips', queryParameters: {
        'motorcycleId': ?motorcycleId,
        'status': ?status,
      })).map((item) => TripRecord.fromJson(_object(item))).toList();

  Future<TripRecord> createTrip(Map<String, dynamic> summary) async =>
      TripRecord.fromJson(_object(await _api.post('/trips', data: summary)));

  /// "Tadi pakai motor apa?": null means "Bukan motor saya".
  Future<TripRecord> assignTrip(String id, String? motorcycleId) async => TripRecord.fromJson(
    _object(await _api.post('/trips/${_segment(id)}/assign', data: {'motorcycleId': motorcycleId})),
  );

  /// Traffic and slopes of one motorcycle over the last 30 days.
  Future<RidingPattern> ridingPattern(String motorcycleId) async =>
      RidingPattern.fromJson(_object(await _api.get('/trips/pattern', queryParameters: {'motorcycleId': motorcycleId})));

  /// Returns whether the trip's km came back off the odometer.
  Future<({bool reverted, int kmRemoved})> deleteTrip(String id) async {
    final result = _object(await _api.delete('/trips/${_segment(id)}'));
    return (reverted: result['odometerReverted'] == true, kmRemoved: (result['kmRemoved'] as num?)?.toInt() ?? 0);
  }

  static String _segment(String value) => Uri.encodeComponent(value);

  static Map<String, dynamic> _object(dynamic value) {
    if (value is Map)
      return value.map((key, value) => MapEntry(key.toString(), value));
    return <String, dynamic>{};
  }

  static List<Map<String, dynamic>> _maps(dynamic value) =>
      value is List ? value.whereType<Map>().map(_object).toList() : const [];

  static List<dynamic> _list(dynamic value) {
    if (value is List) return value;
    if (value is Map) {
      for (final key in [
        'items',
        'results',
        'records',
        'notifications',
        'motorcycles',
        'sessions',
        'schedules',
        'components',
        'inspections',
        'history',
      ]) {
        if (value[key] is List) return value[key] as List;
      }
    }
    return const [];
  }
}
