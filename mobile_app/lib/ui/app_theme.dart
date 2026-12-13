import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Colours of the app screens (navy/blue accent, green/orange/red status), in a light and a dark set.
/// Read them with `context.palette` so a screen repaints when the theme changes.
/// Login/Register keep their own light design (auth_theme.dart).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.primaryDark,
    required this.background,
    required this.surface,
    required this.good,
    required this.warning,
    required this.danger,
    required this.muted,
    required this.border,
    required this.heading,
  });

  /// Accent for buttons, links and hero cards (white text on it stays readable).
  final Color primary;
  final Color primaryDark;
  final Color background;
  /// Cards, sheets and bars.
  final Color surface;
  final Color good;
  final Color warning;
  final Color danger;
  /// Secondary text.
  final Color muted;
  final Color border;
  /// Titles and big numbers (navy on light, near-white on dark).
  final Color heading;

  static const light = AppColors(
    primary: Color(0xFF0B3FB8),
    primaryDark: Color(0xFF082F8C),
    background: Color(0xFFF4F6FB),
    surface: Color(0xFFFFFFFF),
    good: Color(0xFF16A34A),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFDC2626),
    muted: Color(0xFF6B7280),
    border: Color(0xFFE5E9F2),
    heading: Color(0xFF082F8C),
  );

  static const dark = AppColors(
    primary: Color(0xFF4F7FF0),
    primaryDark: Color(0xFF2B57C2),
    background: Color(0xFF0B1220),
    surface: Color(0xFF151E30),
    good: Color(0xFF22C55E),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    muted: Color(0xFF9AA4B5),
    border: Color(0xFF283449),
    heading: Color(0xFFE6ECFA),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      primary: mix(primary, other.primary),
      primaryDark: mix(primaryDark, other.primaryDark),
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      good: mix(good, other.good),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      muted: mix(muted, other.muted),
      border: mix(border, other.border),
      heading: mix(heading, other.heading),
    );
  }
}

extension AppColorsOf on BuildContext {
  AppColors get palette => Theme.of(this).extension<AppColors>() ?? AppColors.light;
}

ThemeData buildAppTheme(Brightness brightness) {
  final colors = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.light.primary, brightness: brightness).copyWith(
    primary: colors.primary,
    onPrimary: Colors.white,
    surface: colors.surface,
    error: colors.danger,
    outlineVariant: colors.border,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'PlusJakartaSans',
    colorScheme: scheme,
    scaffoldBackgroundColor: colors.background,
    extensions: [colors],
    appBarTheme: AppBarTheme(backgroundColor: colors.background, surfaceTintColor: Colors.transparent),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.border),
      ),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}

final lightAppTheme = buildAppTheme(Brightness.light);
final darkAppTheme = buildAppTheme(Brightness.dark);

const themeModeLabels = {
  ThemeMode.system: 'Ikuti sistem HP',
  ThemeMode.light: 'Terang',
  ThemeMode.dark: 'Gelap',
};

/// Where the chosen mode is kept: on this phone only, for every account.
abstract class ThemeModeStore {
  Future<ThemeMode?> load();
  Future<void> save(ThemeMode mode);
}

class FileThemeModeStore implements ThemeModeStore {
  Future<File> _file() async => File('${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}appearance.json');

  @override
  Future<ThemeMode?> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final name = (jsonDecode(await file.readAsString()) as Map)['themeMode'];
      return ThemeMode.values.where((mode) => mode.name == name).firstOrNull;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(ThemeMode mode) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode({'themeMode': mode.name}));
  }
}

final themeModeStoreProvider = Provider<ThemeModeStore>((ref) => FileThemeModeStore());

/// Follows the phone's setting until the user picks Terang or Gelap in Profil.
class ThemeModeController extends Notifier<ThemeMode> {
  bool _picked = false;

  @override
  ThemeMode build() {
    ref.read(themeModeStoreProvider).load().then((saved) {
      if (saved != null && !_picked && ref.mounted) state = saved;
    });
    return ThemeMode.system;
  }

  Future<void> set(ThemeMode mode) async {
    _picked = true;
    state = mode;
    await ref.read(themeModeStoreProvider).save(mode);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

/// Ikuti sistem HP / Terang / Gelap, shown in Profil.
class ThemeModePicker extends ConsumerWidget {
  const ThemeModePicker({super.key});

  static const _icons = {
    ThemeMode.system: Icons.brightness_auto_outlined,
    ThemeMode.light: Icons.light_mode_outlined,
    ThemeMode.dark: Icons.dark_mode_outlined,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<ThemeMode>(
      showSelectedIcon: false,
      segments: [
        for (final mode in ThemeMode.values)
          ButtonSegment(value: mode, icon: Icon(_icons[mode]), label: Text(mode == ThemeMode.system ? 'Sistem' : themeModeLabels[mode]!)),
      ],
      selected: {ref.watch(themeModeProvider)},
      onSelectionChanged: (picked) => ref.read(themeModeProvider.notifier).set(picked.first),
    ),
  );
}
