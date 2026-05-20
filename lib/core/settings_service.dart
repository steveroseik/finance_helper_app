import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppSettings {
  final String defaultCurrency;
  final ThemeMode themeMode;

  const AppSettings({
    this.defaultCurrency = 'USD',
    this.themeMode = ThemeMode.system,
  });

  AppSettings copyWith({String? defaultCurrency, ThemeMode? themeMode}) {
    return AppSettings(
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

class SettingsService {
  static const _storage = FlutterSecureStorage();
  static const _currencyKey = 'settings.currency';
  static const _themeModeKey = 'settings.theme_mode';

  Future<AppSettings> load() async {
    final currency = await _storage.read(key: _currencyKey) ?? 'USD';
    final themeModeStr = await _storage.read(key: _themeModeKey) ?? 'system';
    return AppSettings(
      defaultCurrency: currency,
      themeMode: _parseThemeMode(themeModeStr),
    );
  }

  Future<void> setDefaultCurrency(String currency) {
    return _storage.write(key: _currencyKey, value: currency);
  }

  Future<void> setThemeMode(ThemeMode mode) {
    return _storage.write(key: _themeModeKey, value: _themeModeToString(mode));
  }

  static ThemeMode _parseThemeMode(String s) => switch (s) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  static String _themeModeToString(ThemeMode m) => switch (m) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
}

final settingsServiceProvider = Provider<SettingsService>((ref) => SettingsService());

class SettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    return ref.read(settingsServiceProvider).load();
  }

  Future<void> setDefaultCurrency(String currency) async {
    await ref.read(settingsServiceProvider).setDefaultCurrency(currency);
    state = AsyncData(state.requireValue.copyWith(defaultCurrency: currency));
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await ref.read(settingsServiceProvider).setThemeMode(mode);
    state = AsyncData(state.requireValue.copyWith(themeMode: mode));
  }
}

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

/// Synchronous convenience provider — returns fallback until settings load.
final defaultCurrencyProvider = Provider<String>((ref) {
  return ref.watch(settingsProvider).value?.defaultCurrency ?? 'USD';
});
