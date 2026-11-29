import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/api.dart';
import '../services/azan_sounds.dart';
import '../services/prayer.dart';
import '../services/settings.dart';
import 'azan_screen.dart';
import 'location_screen.dart';

/// All settings save immediately; rarely used options sit under "Advanced".
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = context.read<AppServices>();
    final s = context.watch<Settings>();
    final api = context.watch<Api>();
    final calc = services.calculator;
    final reciters = {for (final r in api.config.reciters) r.id: r.name};
    void changed() => services.rescheduleReminders();
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title,
        style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(s.t('tab_settings'))),
      body: ListView(
        children: [
          section(s.t('tab_prayer')),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: Text(s.t('azan')),
            subtitle: Text(
              !s.remindersEnabled
                  ? s.t('off')
                  : s.azanMode == 'individual'
                  ? s.t('mode_individual')
                  : azanSoundById(s.azanSound).label(s.t),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(const AzanScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: Text(s.t('location')),
            subtitle: Text(s.location?.name ?? s.t('location_unknown')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(const LocationScreen()),
          ),

          section(s.t('tab_quran')),
          SwitchListTile(title: Text(s.t('show_az')), value: s.showAz, onChanged: (v) => s.showAz = v),
          SwitchListTile(title: Text(s.t('show_ru')), value: s.showRu, onChanged: (v) => s.showRu = v),
          ListTile(
            title: Text(s.t('arabic_font_size')),
            subtitle: Slider(
              value: s.arabicFontSize,
              min: 18,
              max: 44,
              divisions: 13,
              label: s.arabicFontSize.round().toString(),
              onChanged: (v) => s.arabicFontSize = v,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.record_voice_over_outlined),
            title: Text(s.t('reciter')),
            subtitle: Text(reciters[services.reciter] ?? services.reciter),
            trailing: const Icon(Icons.expand_more),
            onTap: () async {
              final v = await showOptionsSheet(context, s.t('reciter'), reciters, services.reciter);
              if (v == null) return;
              s.reciter = v;
              api.track('reciter_change', value: v);
            },
          ),

          section(s.t('app')),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(s.t('language')),
            subtitle: Text(s.language == 'ru' ? 'Русский' : 'Azərbaycan dili'),
            trailing: const Icon(Icons.expand_more),
            onTap: () async {
              final v = await showOptionsSheet(context, s.t('language'), const {
                'az': 'Azərbaycan dili',
                'ru': 'Русский',
              }, s.language);
              if (v == null || v == s.language) return;
              s.language = v;
              api.track('language_change', value: v);
              api.fetchAnnouncements();
              changed(); // notification texts are localized
            },
          ),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text(s.t('theme')),
            subtitle: Text(s.t('theme_${s.themeMode.name}')),
            trailing: const Icon(Icons.expand_more),
            onTap: () async {
              final v = await showOptionsSheet(context, s.t('theme'), {
                ThemeMode.system: s.t('theme_system'),
                ThemeMode.light: s.t('theme_light'),
                ThemeMode.dark: s.t('theme_dark'),
              }, s.themeMode);
              if (v != null) s.themeMode = v;
            },
          ),

          ExpansionTile(
            leading: const Icon(Icons.settings_suggest_outlined),
            title: Text(s.t('advanced')),
            children: [
              ListTile(
                leading: const Icon(Icons.calculate_outlined),
                title: Text(s.t('calc_method')),
                subtitle: Text(calcMethodNames[calc.method] ?? calc.method),
                trailing: const Icon(Icons.expand_more),
                onTap: () async {
                  final v = await showOptionsSheet(context, s.t('calc_method'), calcMethodNames, calc.method);
                  if (v == null) return;
                  s.calcMethod = v;
                  changed();
                },
              ),
              ListTile(
                leading: const Icon(Icons.wb_twilight),
                title: Text(s.t('madhab')),
                subtitle: Text(s.t(calc.madhab == 'shafi' ? 'shafi' : 'hanafi')),
                trailing: const Icon(Icons.expand_more),
                onTap: () async {
                  final v = await showOptionsSheet(context, s.t('madhab'), {
                    'hanafi': s.t('hanafi'),
                    'shafi': s.t('shafi'),
                  }, calc.madhab);
                  if (v == null) return;
                  s.madhab = v;
                  changed();
                },
              ),
              if (api.enabled)
                SwitchListTile(
                  secondary: const Icon(Icons.insights_outlined),
                  title: Text(s.t('analytics')),
                  subtitle: Text(s.t('analytics_hint')),
                  value: s.analyticsEnabled,
                  onChanged: (v) => s.analyticsEnabled = v,
                ),
            ],
          ),

          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snap) => ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text('AlAsr${snap.hasData ? ' ${snap.data!.version}' : ''}'),
              subtitle: const Text('Quran: api.alquran.cloud · Audio: everyayah.com'),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
