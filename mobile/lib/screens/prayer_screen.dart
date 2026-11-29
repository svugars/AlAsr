import 'dart:async';

import 'package:country_flags/country_flags.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/api.dart';
import '../services/prayer.dart';
import '../services/settings.dart';
import '../theme.dart';
import 'location_screen.dart';

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key});

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _now = DateTime.now()));
    context.read<Api>().track('prayer_times_view');
    // Location is automatic: detect on first start, refresh when stale.
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<AppServices>().autoRefreshLocation());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _openLocation() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LocationScreen()));

  void _toggleReminder(String key) {
    final services = context.read<AppServices>();
    final s = services.settings;
    s.setReminderFor(key, !s.reminderFor(key));
    services.api.track('notification_toggle', value: '$key:${s.reminderFor(key)}');
    services.rescheduleReminders();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>();
    final api = context.watch<Api>();
    final services = context.read<AppServices>();
    final loc = s.location;
    final scheme = Theme.of(context).colorScheme;
    final locale = s.language;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AlAsr'),
        actions: [IconButton(onPressed: _openLocation, icon: const Icon(Icons.location_on_outlined))],
      ),
      body: loc == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(s.t('location_unknown'), style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<bool>(
                      valueListenable: services.locating,
                      builder: (context, locating, _) => locating
                          ? const CircularProgressIndicator()
                          : FilledButton.icon(
                              onPressed: () => refreshWithFeedback(context),
                              icon: const Icon(Icons.my_location),
                              label: Text(s.t('detect_location')),
                            ),
                    ),
                  ],
                ),
              ),
            )
          : Builder(
              builder: (context) {
                final calc = services.calculator;
                final today = calc.forDay(loc, _now);
                final next = calc.next(loc, _now);
                final left = next.value.difference(_now);
                String two(int n) => n.toString().padLeft(2, '0');
                final countdown = '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      color: brandGreen,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: _openLocation,
                                    child: Row(
                                      children: [
                                        if (loc.countryCode?.length == 2)
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(3),
                                            child: CountryFlag.fromCountryCode(
                                              loc.countryCode!,
                                              theme: const ImageTheme(width: 24, height: 16),
                                            ),
                                          )
                                        else
                                          const Icon(Icons.location_on, color: Colors.white70, size: 18),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            loc.name,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: Colors.white70),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Text(
                                  DateFormat.yMMMMd(locale).format(_now),
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(s.t('next_prayer'), style: const TextStyle(color: Colors.white70)),
                            Text(
                              '${s.t(next.key)}  ${DateFormat.Hm().format(next.value)}',
                              style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '$countdown ${s.t('in')}',
                              style: const TextStyle(
                                color: brandGold,
                                fontSize: 18,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final a in api.announcements)
                      Card(
                        child: ListTile(
                          leading: Icon(Icons.campaign_outlined, color: scheme.primary),
                          title: Text(a.title),
                          subtitle: a.body.isEmpty ? null : Text(a.body),
                        ),
                      ),
                    Card(
                      child: Column(
                        children: [
                          for (final k in prayerKeys)
                            _PrayerRow(
                              name: s.t(k),
                              time: today.times[k]!,
                              highlighted: k == next.key && next.value.day == _now.day,
                              passed: today.times[k]!.isBefore(_now),
                              reminder: k == 'sunrise' ? null : (s.remindersEnabled && s.reminderFor(k)),
                              onToggle: k == 'sunrise' || !s.remindersEnabled ? null : () => _toggleReminder(k),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${calcMethodNames[calc.method] ?? calc.method} · ${s.t(calc.madhab == 'shafi' ? 'shafi' : 'hanafi')}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  final String name;
  final DateTime time;
  final bool highlighted;
  final bool passed;
  final bool? reminder;
  final VoidCallback? onToggle;

  const _PrayerRow({
    required this.name,
    required this.time,
    required this.highlighted,
    required this.passed,
    required this.reminder,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: 18,
      fontWeight: highlighted ? FontWeight.bold : FontWeight.normal,
      color: highlighted ? scheme.primary : (passed ? scheme.onSurfaceVariant : scheme.onSurface),
    );
    return Container(
      decoration: highlighted
          ? BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            )
          : null,
      child: ListTile(
        title: Text(name, style: style),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(DateFormat.Hm().format(time), style: style),
            const SizedBox(width: 4),
            if (reminder == null)
              const SizedBox(width: 48)
            else
              IconButton(
                onPressed: onToggle,
                icon: Icon(
                  reminder! ? Icons.notifications_active : Icons.notifications_off_outlined,
                  color: reminder! ? scheme.primary : scheme.outline,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
