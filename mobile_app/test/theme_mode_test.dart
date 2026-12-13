import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor_intelligence_mobile/ui/app_theme.dart';

class _MemoryStore implements ThemeModeStore {
  _MemoryStore([this.saved]);
  ThemeMode? saved;
  @override
  Future<ThemeMode?> load() async => saved;
  @override
  Future<void> save(ThemeMode mode) async => saved = mode;
}

void main() {
  test('follows the phone until a mode is saved, then keeps the saved one', () async {
    final fresh = ProviderContainer(overrides: [themeModeStoreProvider.overrideWithValue(_MemoryStore())]);
    addTearDown(fresh.dispose);
    expect(fresh.read(themeModeProvider), ThemeMode.system);

    final store = _MemoryStore(ThemeMode.dark);
    final container = ProviderContainer(overrides: [themeModeStoreProvider.overrideWithValue(store)]);
    addTearDown(container.dispose);
    container.read(themeModeProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(themeModeProvider), ThemeMode.dark);

    await container.read(themeModeProvider.notifier).set(ThemeMode.light);
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(store.saved, ThemeMode.light);
  });

  test('dark colours keep text readable', () {
    double contrast(Color a, Color b) {
      final l1 = a.computeLuminance(), l2 = b.computeLuminance();
      return (l1 > l2 ? l1 + 0.05 : l2 + 0.05) / (l1 > l2 ? l2 + 0.05 : l1 + 0.05);
    }
    const d = AppColors.dark;
    expect(contrast(d.heading, d.surface), greaterThan(7));
    expect(contrast(d.muted, d.surface), greaterThan(4.5));
    expect(contrast(d.primary, d.background), greaterThan(4.5));
    expect(contrast(Colors.white, d.primary), greaterThan(3));
    expect(darkAppTheme.brightness, Brightness.dark);
    expect(darkAppTheme.extension<AppColors>(), d);
  });

  testWidgets('Profil picker switches the app between light and dark', (tester) async {
    final store = _MemoryStore();
    await tester.pumpWidget(ProviderScope(
      overrides: [themeModeStoreProvider.overrideWithValue(store)],
      child: Consumer(builder: (context, ref, _) => MaterialApp(
        theme: lightAppTheme,
        darkTheme: darkAppTheme,
        themeMode: ref.watch(themeModeProvider),
        home: Builder(builder: (context) => Scaffold(
          body: Column(children: [const ThemeModePicker(), Text('bg', style: TextStyle(color: context.palette.background))]),
        )),
      )),
    ));
    await tester.pumpAndSettle();
    Color shown() => tester.widget<Text>(find.text('bg')).style!.color!;
    expect(shown(), AppColors.light.background);

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    expect(shown(), AppColors.dark.background);
    expect(store.saved, ThemeMode.dark);

    await tester.tap(find.text('Terang'));
    await tester.pumpAndSettle();
    expect(shown(), AppColors.light.background);
  });
}
