import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/settings_service.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _currencies = [
    ('USD', 'US Dollar'),
    ('EUR', 'Euro'),
    ('GBP', 'British Pound'),
    ('AED', 'UAE Dirham'),
    ('SAR', 'Saudi Riyal'),
    ('EGP', 'Egyptian Pound'),
    ('JOD', 'Jordanian Dinar'),
    ('KWD', 'Kuwaiti Dinar'),
    ('BHD', 'Bahraini Dinar'),
    ('JPY', 'Japanese Yen'),
    ('CNY', 'Chinese Yuan'),
    ('TRY', 'Turkish Lira'),
    ('INR', 'Indian Rupee'),
    ('CAD', 'Canadian Dollar'),
    ('AUD', 'Australian Dollar'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settingsAsync.when(
        data: (settings) => ListView(
          children: [
            const _SectionLabel('Display'),
            ListTile(
              leading: const Icon(Icons.brightness_6_outlined),
              title: const Text('Theme'),
              subtitle: Text(_themeModeLabel(settings.themeMode)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showThemePicker(context, ref, settings.themeMode),
            ),
            const Divider(height: 0, indent: 16, endIndent: 16),
            const _SectionLabel('Transactions'),
            ListTile(
              leading: const Icon(Icons.currency_exchange),
              title: const Text('Default Currency'),
              subtitle: Text(_currencyLabel(settings.defaultCurrency)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showCurrencyPicker(context, ref, settings.defaultCurrency),
            ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load settings: $e')),
      ),
    );
  }

  void _showThemePicker(BuildContext context, WidgetRef ref, ThemeMode current) {
    const options = [
      (ThemeMode.system, Icons.brightness_auto_outlined, 'System default'),
      (ThemeMode.light, Icons.light_mode_outlined, 'Light'),
      (ThemeMode.dark, Icons.dark_mode_outlined, 'Dark'),
    ];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Theme',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              ...options.map((o) => ListTile(
                    leading: Icon(o.$2),
                    title: Text(o.$3),
                    trailing: o.$1 == current
                        ? Icon(Icons.check, color: colorScheme.primary)
                        : null,
                    onTap: () {
                      ref.read(settingsProvider.notifier).setThemeMode(o.$1);
                      Navigator.pop(ctx);
                    },
                  )),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showCurrencyPicker(BuildContext context, WidgetRef ref, String current) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Default Currency',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              SizedBox(
                height: 340,
                child: ListView(
                  children: _currencies
                      .map((c) => ListTile(
                            title: Text(c.$1,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text(c.$2),
                            trailing: c.$1 == current
                                ? Icon(Icons.check, color: colorScheme.primary)
                                : null,
                            onTap: () {
                              ref
                                  .read(settingsProvider.notifier)
                                  .setDefaultCurrency(c.$1);
                              Navigator.pop(ctx);
                            },
                          ))
                      .toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        _ => 'System default',
      };

  String _currencyLabel(String code) {
    final match = _currencies.where((c) => c.$1 == code).firstOrNull;
    return match != null ? '${match.$1} — ${match.$2}' : code;
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
