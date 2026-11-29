import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/azan_sounds.dart';
import '../services/prayer.dart';
import '../services/settings.dart';

/// Page 001 — Azan: single / individual mode, sound selection in a bottom
/// sheet, advanced settings (reminder, azan offset) hidden by default.
/// Every change is saved immediately.
class AzanScreen extends StatelessWidget {
  const AzanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>();
    final services = context.read<AppServices>();
    void changed() => services.rescheduleReminders();
    final individual = s.azanMode == 'individual';

    return Scaffold(
      appBar: AppBar(title: Text(s.t('azan'))),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: Text(s.t('azan')),
            subtitle: Text(s.t('azan_hint')),
            value: s.remindersEnabled,
            onChanged: (v) async {
              if (v && !await services.notifications.requestPermission() && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('notifications_denied'))));
              }
              s.remindersEnabled = v;
              services.api.track('notification_toggle', value: 'all:$v');
              changed();
            },
          ),
          if (s.remindersEnabled) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'single', label: Text(s.t('mode_single'))),
                  ButtonSegment(value: 'individual', label: Text(s.t('mode_individual'))),
                ],
                selected: {s.azanMode},
                onSelectionChanged: (v) {
                  s.azanMode = v.first;
                  changed();
                },
              ),
            ),
            if (!individual)
              ListTile(
                leading: const Icon(Icons.volume_up_outlined),
                title: Text(s.t('sound')),
                subtitle: Text(azanSoundById(s.azanSound).label(s.t)),
                trailing: const Icon(Icons.expand_more),
                onTap: () async {
                  final v = await pickAzanSound(context, s.azanSound);
                  if (v == null) return;
                  s.azanSound = v;
                  changed();
                },
              ),
            const Divider(),
            for (final p in reminderPrayers)
              ListTile(
                leading: Checkbox(
                  value: s.reminderFor(p),
                  onChanged: (v) {
                    s.setReminderFor(p, v ?? true);
                    changed();
                  },
                ),
                title: Text(s.t(p)),
                subtitle: individual ? Text(azanSoundById(s.azanSoundFor(p)).label(s.t)) : null,
                trailing: individual ? const Icon(Icons.expand_more) : null,
                onTap: individual
                    ? () async {
                        final v = await pickAzanSound(context, s.azanSoundFor(p));
                        if (v == null) return;
                        s.setAzanSoundFor(p, v);
                        changed();
                      }
                    : () {
                        s.setReminderFor(p, !s.reminderFor(p));
                        changed();
                      },
              ),
            const Divider(),
            ExpansionTile(
              leading: const Icon(Icons.settings_suggest_outlined),
              title: Text(s.t('advanced')),
              children: [
                ListTile(
                  leading: const Icon(Icons.alarm),
                  title: Text(s.t('pre_reminder')),
                  subtitle: Text(s.preReminder == 0 ? s.t('off') : '${s.preReminder} ${s.t('min_before')}'),
                  trailing: const Icon(Icons.expand_more),
                  onTap: () async {
                    final v = await showOptionsSheet<int>(context, s.t('pre_reminder'), {
                      0: s.t('off'),
                      for (final m in [5, 10, 15, 20, 30, 45, 60]) m: '$m ${s.t('min_before')}',
                    }, s.preReminder);
                    if (v == null) return;
                    s.preReminder = v;
                    changed();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.more_time),
                  title: Text(s.t('azan_offset')),
                  subtitle: Text(s.t('azan_offset_hint')),
                ),
                for (final p in reminderPrayers)
                  _OffsetRow(
                    label: s.t(p),
                    minutes: s.azanOffset(p),
                    unit: s.t('minutes_short'),
                    onChanged: (v) {
                      s.setAzanOffset(p, v);
                      changed();
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OffsetRow extends StatelessWidget {
  final String label;
  final int minutes;
  final String unit;
  final ValueChanged<int> onChanged;
  const _OffsetRow({required this.label, required this.minutes, required this.unit, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 72, right: 8),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          IconButton(onPressed: minutes > -30 ? () => onChanged(minutes - 1) : null, icon: const Icon(Icons.remove)),
          SizedBox(
            width: 64,
            child: Text(
              '${minutes > 0 ? '+' : ''}$minutes $unit',
              textAlign: TextAlign.center,
              style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ),
          IconButton(onPressed: minutes < 30 ? () => onChanged(minutes + 1) : null, icon: const Icon(Icons.add)),
        ],
      ),
    );
  }
}

/// Bottom sheet with the available azan sounds.
Future<String?> pickAzanSound(BuildContext context, String current) {
  final s = context.read<Settings>();
  return showOptionsSheet<String>(context, s.t('sound'), {for (final a in allAzanSounds) a.id: a.label(s.t)}, current);
}

/// Generic single-choice bottom sheet used across settings pages.
Future<T?> showOptionsSheet<T>(BuildContext context, String title, Map<T, String> options, T? current) {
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
