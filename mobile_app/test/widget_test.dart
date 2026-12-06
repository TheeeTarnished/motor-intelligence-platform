import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:motor_intelligence_mobile/data/api_client.dart';
import 'package:motor_intelligence_mobile/data/auth_repository.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/data/token_store.dart';
import 'package:motor_intelligence_mobile/main.dart';
import 'package:motor_intelligence_mobile/providers/app_providers.dart';
import 'package:motor_intelligence_mobile/ui/auth/widgets/motorcycle_image_carousel.dart';

/// In-memory store: tests must never touch the real platform channel, which
/// has no handler in the test environment and never completes.
class _FakeTokenStore implements TokenStore {
  String? _access;
  String? _refresh;

  @override
  Future<String?> readAccessToken() async => _access;

  @override
  Future<String?> readRefreshToken() async => _refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}

/// Auth API stand-in: records calls; a code is always rejected so tests
/// never need the signed-in home screen.
class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository()
    : super(ApiClient(tokenStore: _FakeTokenStore()), _FakeTokenStore());

  final calls = <String>[];

  @override
  Future<UserProfile?> restoreSession() async => null;

  @override
  Future<CodeChallenge> login(String email, String password) async {
    calls.add('login $email');
    return CodeChallenge(
      challengeId: 'challenge-1',
      email: email,
      expiresInSeconds: 600,
    );
  }

  @override
  Future<UserProfile> verifyCode(String challengeId, String code) async {
    calls.add('verify $challengeId $code');
    throw const ApiException(
      'Kode salah atau sudah kedaluwarsa',
      statusCode: 401,
    );
  }

  @override
  Future<String> forgotPassword(String email) async {
    calls.add('forgot $email');
    return 'Jika email terdaftar, kode sudah dikirim.';
  }

  @override
  Future<String> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    calls.add('reset $email $code $password');
    return 'Kata sandi sudah diganti.';
  }
}

void main() {
  test('API base URL defaults match the selected Flutter platform', () {
    expect(
      defaultApiBaseUrl(isWindows: true),
      'http://localhost:3001/api/v1',
    );
    expect(
      defaultApiBaseUrl(isWeb: true),
      'http://localhost:3001/api/v1',
    );
    expect(
      defaultApiBaseUrl(),
      'http://10.0.2.2:3001/api/v1',
    );
  });

  test(
    'diagnostic catalog maps canonical backend codes and excludes custom codes',
    () {
      const cases = <String, String>{
        'brakes': 'brakes',
        'engine-oil': 'engine-oil',
        'battery': 'battery',
        'tires': 'tires',
        'chain-gears': 'chain-gears',
        'spark-plug': 'spark-plug',
        'air-filter': 'air-filter',
        'cooling-system': 'cooling-system',
      };

      for (final entry in cases.entries) {
        final component = DiagnosticComponent.forCatalog(
          DiagnosticCatalogComponent(
            id: 'id-${entry.key}',
            code: entry.key,
            name: 'Nama dari katalog',
            category: 'kategori',
          ),
        );
        expect(component, isNotNull, reason: entry.key);
        expect(component!.code, entry.key);
        expect(component.catalogId, 'id-${entry.key}');
        expect(component.questions, hasLength(5));
      }

      expect(
        DiagnosticComponent.forCatalog(
          const DiagnosticCatalogComponent(
            id: 'custom-id',
            code: 'custom-oil-service',
            name: 'Oli mesin khusus',
            category: 'engine',
          ),
        ),
        isNull,
      );
    },
  );

  test('diagnostic session reads API next question and answer status', () {
    final session = DiagnosticSession.fromJson({
      'sessionId': 'session-1',
      'status': 'in_progress',
      'questions': [
        {
          'id': 'question-1',
          'sequence': 1,
          'questionType': 'single_choice',
          'questionText': 'Apakah normal?',
          'optionsJson': ['Ya', 'Tidak'],
          'generatedBy': 'system',
          'answers': [],
        },
        {
          'id': 'question-2',
          'sequence': 2,
          'questionType': 'free_text',
          'questionText': 'Ceritakan gejalanya.',
          'optionsJson': null,
          'generatedBy': 'llm',
          'answers': [],
        },
      ],
      'nextQuestion': {
        'id': 'question-1',
        'sequence': 1,
        'questionType': 'single_choice',
        'questionText': 'Apakah normal?',
        'optionsJson': ['Ya', 'Tidak'],
        'generatedBy': 'system',
        'answers': [],
      },
    });

    expect(session.id, 'session-1');
    expect(session.currentQuestion?.id, 'question-1');
    expect(session.currentQuestion?.options, ['Ya', 'Tidak']);
    expect(session.questions, hasLength(2));
    expect(session.questions.last.isFollowUp, isTrue);
  });

  test(
    'maintenance record and schedule parse actual API response fields',
    () {
      final record = MaintenanceRecord.fromJson({
        'id': 'rec-1',
        'type': 'maintenance',
        'performedAt': '2026-11-20T10:00:00.000Z',
        'odometerValue': 12500,
        'notes': 'Ganti rutin',
        'cost': 85000,
        'items': [
          {'itemName': 'Oli mesin', 'action': 'maintenance'},
        ],
      });
      expect(record.componentName, 'Oli mesin');
      expect(record.odometerKm, 12500);
      expect(record.description, 'Ganti rutin');
      expect(record.date, DateTime.parse('2026-11-20T10:00:00.000Z'));

      final schedule = MaintenanceSchedule.fromJson({
        'id': 'sch-1',
        'dueStatus': 'due',
        'nextDueDate': '2026-12-01T00:00:00.000Z',
        'dueMileage': 15000,
        'source': {'reference': 'Manual Resmi', 'version': 'v1'},
        'rule': {
          'component': {'name': 'Oli mesin'},
        },
      });
      expect(schedule.title, 'Oli mesin');
      expect(schedule.status, 'due');
      expect(schedule.dueOdometer, 15000);
      expect(schedule.sourceReference, 'Manual Resmi');
      expect(schedule.isReliable, isTrue);
    },
  );

  test('Indonesian date and currency formats work after locale init', () async {
    await initializeDateFormatting('id_ID');
    final date = DateFormat('d MMM yyyy', 'id_ID').format(DateTime(2026, 11, 25));
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(85000);
    expect(date, contains('2026'));
    expect(currency, contains('85.000'));
  });

  /// Boots the app with no stored session so it lands on the login screen.
  /// Uses bounded pumps instead of pumpAndSettle: the login carousel runs a
  /// periodic timer that would keep pumpAndSettle busy forever.
  Future<void> pumpSignedOutApp(
    WidgetTester tester, {
    AuthRepository? auth,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(_FakeTokenStore()),
          if (auth != null) authRepositoryProvider.overrideWithValue(auth),
        ],
        child: const MotorIntelligenceApp(),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
  }

  /// Phone-sized surface so the login screen uses its single-column layout.
  void usePhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.25;
    addTearDown(tester.view.reset);
  }

  /// Disposes the widget tree so the carousel timer is cancelled before the
  /// test framework checks for pending timers.
  Future<void> unmountApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  testWidgets('login screen renders the redesigned sign-in UI', (tester) async {
    usePhoneSize(tester);
    await pumpSignedOutApp(tester);

    expect(find.text('Jaga Motor Anda'), findsOneWidget);
    expect(find.text('Tetap Sehat & Aman'), findsOneWidget);
    expect(find.byType(MotorcycleImageCarousel), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.widgetWithText(FilledButton, 'Masuk'), findsOneWidget);
    expect(
      find.widgetWithText(OutlinedButton, 'Daftar Akun Baru'),
      findsOneWidget,
    );
    // Demo sign-in stays available as a small secondary link.
    expect(find.text('Masuk Cepat (Akun Demo)'), findsOneWidget);

    // Layout order: hero carousel above the form on phones.
    final carouselTop =
        tester.getTopLeft(find.byType(MotorcycleImageCarousel)).dy;
    final buttonTop =
        tester.getTopLeft(find.widgetWithText(FilledButton, 'Masuk')).dy;
    expect(buttonTop, greaterThan(carouselTop));

    // The arrow medallion hugs the right edge of the primary button instead
    // of floating next to the label.
    final buttonRect =
        tester.getRect(find.widgetWithText(FilledButton, 'Masuk'));
    final arrowRect = tester.getRect(find.byIcon(Icons.arrow_forward));
    expect(buttonRect.right - arrowRect.right, lessThan(40));
    expect(arrowRect.center.dy, closeTo(buttonRect.center.dy, 1));

    await unmountApp(tester);
  });

  testWidgets('login validates email and password before submitting',
      (tester) async {
    usePhoneSize(tester);
    await pumpSignedOutApp(tester);

    await tester.enterText(find.byType(TextFormField).first, 'bukan-email');
    await tester.enterText(find.byType(TextFormField).last, 'rahasia123');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Masukkan email yang valid'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'budi@mail.com');
    await tester.enterText(find.byType(TextFormField).last, 'pendek');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Kata sandi minimal 8 karakter'), findsOneWidget);

    await unmountApp(tester);
  });

  testWidgets('navigation moves between login and register', (tester) async {
    usePhoneSize(tester);
    await pumpSignedOutApp(tester);

    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'Daftar Akun Baru'),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Daftar Akun Baru'));
    await tester.pumpAndSettle();

    expect(find.text('Daftar Akun Baru'), findsOneWidget);
    expect(
      find.textContaining('Buat akun untuk mulai menjaga kesehatan motor Anda.'),
      findsOneWidget,
    );
    expect(find.byType(TextFormField), findsNWidgets(4));

    await tester.tap(find.byTooltip('Kembali ke halaman masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Jaga Motor Anda'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));

    await unmountApp(tester);
  });

  testWidgets('register validates confirmation password and requires agreement',
      (tester) async {
    usePhoneSize(tester);
    await pumpSignedOutApp(tester);

    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'Daftar Akun Baru'),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Daftar Akun Baru'));
    await tester.pumpAndSettle();

    // Agreement checkbox gates the submit button.
    final submit = find.widgetWithText(FilledButton, 'Buat Akun');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tester.enterText(find.byType(TextFormField).at(0), 'Budi Santoso');
    await tester.enterText(find.byType(TextFormField).at(1), 'budi@mail.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'SandiKuat123');
    await tester.enterText(find.byType(TextFormField).at(3), 'SandiBerbeda');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);

    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Konfirmasi kata sandi tidak sama'), findsOneWidget);

    await unmountApp(tester);
  });

  testWidgets('register asks for an active email and has no code field yet',
      (tester) async {
    usePhoneSize(tester);
    await pumpSignedOutApp(tester);

    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'Daftar Akun Baru'),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Daftar Akun Baru'));
    await tester.pumpAndSettle();

    expect(find.textContaining('email aktif'), findsOneWidget);
    expect(find.text('Kode 6 angka'), findsNothing);
    expect(find.textContaining('OTP'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Buat Akun'), findsOneWidget);
    expect(
      find.textContaining('Sudah punya akun?', findRichText: true),
      findsOneWidget,
    );

    await unmountApp(tester);
  });

  testWidgets('login sends the user to the code screen and submits the code',
      (tester) async {
    usePhoneSize(tester);
    final auth = _FakeAuthRepository();
    await pumpSignedOutApp(tester, auth: auth);

    await tester.enterText(find.byType(TextFormField).first, 'budi@mail.com');
    await tester.enterText(find.byType(TextFormField).last, 'rahasia123');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(auth.calls, ['login budi@mail.com']);
    expect(find.text('Cek Email Anda'), findsOneWidget);
    expect(find.textContaining('budi@mail.com', findRichText: true), findsOneWidget);
    expect(find.text('Kirim ulang kode dalam 60 detik'), findsOneWidget);

    // Typing the sixth digit submits; a wrong code keeps the user here.
    await tester.enterText(find.byType(TextFormField), '12345a6');
    await tester.pumpAndSettle();
    expect(auth.calls.last, 'verify challenge-1 123456');
    expect(find.text('Kode salah atau sudah kedaluwarsa'), findsOneWidget);
    expect(find.text('Cek Email Anda'), findsOneWidget);

    await unmountApp(tester);
  });

  testWidgets('forgot password sends a code, then saves the new password',
      (tester) async {
    usePhoneSize(tester);
    final auth = _FakeAuthRepository();
    await pumpSignedOutApp(tester, auth: auth);

    await tester.enterText(find.byType(TextFormField).first, 'budi@mail.com');
    await tester.ensureVisible(find.text('Lupa kata sandi?'));
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();

    expect(find.text('Lupa Kata Sandi'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'budi@mail.com'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Kirim Kode'));
    await tester.pumpAndSettle();
    expect(auth.calls, ['forgot budi@mail.com']);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '654321');
    await tester.enterText(fields.at(1), 'sandiBaru456');
    await tester.enterText(fields.at(2), 'beda12345');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Simpan Kata Sandi Baru'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Kata Sandi Baru'));
    await tester.pump();
    expect(find.text('Konfirmasi kata sandi tidak sama'), findsOneWidget);

    await tester.enterText(fields.at(2), 'sandiBaru456');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Kata Sandi Baru'));
    await tester.pumpAndSettle();
    expect(auth.calls.last, 'reset budi@mail.com 654321 sandiBaru456');
    expect(find.text('Jaga Motor Anda'), findsOneWidget);

    await unmountApp(tester);
  });

  testWidgets(
      'carousel advances automatically, handles manual swipe, and stops after dispose',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MotorcycleImageCarousel()),
      ),
    );
    await tester.pump();

    PageController pageController() =>
        tester.widget<PageView>(find.byType(PageView)).controller!;
    expect(pageController().page, 0);

    // Auto-advance after the configured interval.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(pageController().page, 1);

    // Manual swipe moves to the next page and restarts the auto-play timer.
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(pageController().page, closeTo(2, 0.001));

    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(pageController().page, closeTo(3, 0.001));

    // Dispose cancels the periodic timer; a surviving timer would make the
    // test framework fail this test with "A Timer is still pending".
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizedBox())),
    );
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('carousel shows a fallback when an image fails to load',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MotorcycleImageCarousel(
            images: ['assets/images/motorcycles/does_not_exist.png'],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Gambar motor tidak tersedia'), findsOneWidget);
    // A single image means no auto-play timer and no dot indicators.
    expect(find.byType(PageView), findsOneWidget);

    await unmountApp(tester);
  });

  testWidgets('wide layout keeps hero and form side by side', (tester) async {
    tester.view.physicalSize = const Size(2880, 1800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpSignedOutApp(tester);

    final carousel = tester.getRect(find.byType(MotorcycleImageCarousel));
    final button = tester.getRect(
      find.widgetWithText(FilledButton, 'Masuk'),
    );
    // Two columns: the form card sits entirely to the right of the hero.
    expect(button.left, greaterThan(carousel.right));
    expect(find.text('Jaga Motor Anda'), findsOneWidget);

    await unmountApp(tester);
  });
}
