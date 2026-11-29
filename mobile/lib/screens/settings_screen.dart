import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/api.dart';
import '../services/prayer.dart';
import '../services/settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<T?> _pick<T>(BuildContext context, String title, Map<T, String> options, T? current) {
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text(title, style: Theme.of(ctx).textTheme.titleMedium)),
              for (final e in options.entries)
                ListTile(
                  title: Text(e.value),
                  trailing: e.key == current ? Icon(Icons.check, color: Theme.of(ctx).colorScheme.primary) : null,
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = context.read<AppServices>();
    final s = context.watch<Settings>();
    final api = context.watch<Api>();
    final calc = services.calculator;
    final reciters = {for (final r in api.config.reciters) r.id: r.name};

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title,
        style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
      ),
    );

    void changed() => services.rescheduleReminders();

    return Scaffold(
      appBar: AppBar(title: Text(s.t('tab_settings'))),
      body: ListView(
        children: [
          section(s.t('language')),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(s.t('language')),
            subtitle: Text(s.language == 'ru' ? 'Русский' : 'Azərbaycan dili'),
            onTap: () async {
              final v = await _pick(context, s.t('language'), const {
                'az': 'Azərbaycan dili',
                'ru': 'Русский',
              }, s.language);
              if (v == null || v == s.language) return;
              s.language = v;
              api.track('language_change', value: v);
              api.fetchAnnouncements();
              changed(); // reminder texts are localized
            },
          ),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text(s.t('theme')),
            subtitle: Text(s.t('theme_${s.themeMode.name}')),
            onTap: () async {
              final v = await _pick(context, s.t('theme'), {
                ThemeMode.system: s.t('theme_system'),
                ThemeMode.light: s.t('theme_light'),
                ThemeMode.dark: s.t('theme_dark'),
              }, s.themeMode);
              if (v != null) s.themeMode = v;
            },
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
            onTap: () async {
              final v = await _pick(context, s.t('reciter'), reciters, services.reciter);
              if (v == null) return;
              s.reciter = v;
              api.track('reciter_change', value: v);
            },
          ),

          section(s.t('prayer_settings')),
          ListTile(
            leading: const Icon(Icons.calculate_outlined),
            title: Text(s.t('calc_method')),
            subtitle: Text(calcMethodNames[calc.method] ?? calc.method),
            onTap: () async {
              final v = await _pick(context, s.t('calc_method'), calcMethodNames, calc.method);
              if (v == null) return;
              s.calcMethod = v;
              changed();
            },
          ),
          ListTile(
            leading: const Icon(Icons.wb_twilight),
            title: Text(s.t('madhab')),
            subtitle: Text(s.t(calc.madhab == 'shafi' ? 'shafi' : 'hanafi')),
            onTap: () async {
              final v = await _pick(context, s.t('madhab'), {
                'hanafi': s.t('hanafi'),
                'shafi': s.t('shafi'),
              }, calc.madhab);
              if (v == null) return;
              s.madhab = v;
              changed();
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: Text(s.t('reminders')),
            value: s.remindersEnabled,
            onChanged: (v) async {
              if (v && !await services.notifications.requestPermission()) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('notifications_denied'))));
                }
              }
              s.remindersEnabled = v;
              api.track('notification_toggle', value: 'all:$v');
              changed();
            },
          ),
          if (s.remindersEnabled) ...[
            for (final p in reminderPrayers)
              CheckboxListTile(
                contentPadding: const EdgeInsets.only(left: 72, right: 16),
                title: Text(s.t(p)),
                value: s.reminderFor(p),
                onChanged: (v) {
                  s.setReminderFor(p, v ?? true);
                  changed();
                },
              ),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(s.t('reminder_offset')),
              subtitle: Text(s.reminderOffset == 0 ? s.t('at_time') : '${s.reminderOffset} ${s.t('min_before')}'),
              onTap: () async {
                final v = await _pick(context, s.t('reminder_offset'), {
                  0: s.t('at_time'),
                  for (final m in [5, 10, 15, 20, 30]) m: '$m ${s.t('min_before')}',
                }, s.reminderOffset);
                if (v == null) return;
                s.reminderOffset = v;
                changed();
              },
            ),
          ],

          if (api.enabled) ...[
            section(s.t('about')),
            SwitchListTile(
              secondary: const Icon(Icons.insights_outlined),
              title: Text(s.t('analytics')),
              subtitle: Text(s.t('analytics_hint')),
              value: s.analyticsEnabled,
              onChanged: (v) => s.analyticsEnabled = v,
            ),
          ],
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snap) => ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('AlAsr'),
              subtitle: Text(
                [
                  if (snap.hasData) 'v${snap.data!.version}',
                  'Quran: api.alquran.cloud · Audio: everyayah.com',
                ].join('\n'),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
