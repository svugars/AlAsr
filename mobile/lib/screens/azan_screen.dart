import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/azan_sounds.dart';
import '../services/prayer.dart';
import '../services/settings.dart';
import '../services/sound_service.dart';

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
            const _ExactAlarmTile(),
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
                subtitle: Text(soundLabel(s, s.azanSound)),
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
                subtitle: individual ? Text(soundLabel(s, s.azanSoundFor(p))) : null,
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

/// Label for a sound id; the custom sound shows the chosen file name.
String soundLabel(Settings s, String id) =>
    id == 'custom' ? (s.customSoundName ?? s.t('sound_custom')) : azanSoundById(id).label(s.t);

/// Bottom sheet with the available azan sounds, preview buttons and the
/// option to use an own MP3 / WAV file.
Future<String?> pickAzanSound(BuildContext context, String current) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _SoundSheet(current: current),
  );
}

class _SoundSheet extends StatefulWidget {
  final String current;
  const _SoundSheet({required this.current});

  @override
  State<_SoundSheet> createState() => _SoundSheetState();
}

class _SoundSheetState extends State<_SoundSheet> {
  final _player = AudioPlayer();
  String? _playing;
  bool _busy = false;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _preview(AzanSound sound, Settings s) async {
    if (_playing == sound.id) {
      await _player.stop();
      setState(() => _playing = null);
      return;
    }
    final src = SoundService.previewSource(sound, s);
    if (src == null) return;
    setState(() => _playing = sound.id);
    try {
      await _player.setUrl(src);
      await _player.play();
    } catch (_) {}
    if (mounted && _playing == sound.id) setState(() => _playing = null);
  }

  Future<void> _pickFile(Settings s) async {
    await _player.stop();
    setState(() {
      _busy = true;
      _playing = null;
    });
    final err = await SoundService.pickCustom(s);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err == null) {
      Navigator.pop(context, 'custom');
    } else if (err != CustomSoundError.cancelled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t(err == CustomSoundError.unsupported ? 'custom_unsupported' : 'custom_failed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>();
    final scheme = Theme.of(context).colorScheme;
    final hasCustom = s.customSoundPath != null;

    Widget tile(AzanSound sound) {
      final canPreview = SoundService.previewSource(sound, s) != null;
      return ListTile(
        leading: Icon(
          sound.id == widget.current ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: sound.id == widget.current ? scheme.primary : scheme.outline,
        ),
        title: Text(soundLabel(s, sound.id)),
        trailing: canPreview
            ? IconButton(
                icon: Icon(_playing == sound.id ? Icons.stop_circle_outlined : Icons.play_circle_outline),
                color: scheme.primary,
                onPressed: () => _preview(sound, s),
              )
            : null,
        onTap: () => Navigator.pop(context, sound.id),
      );
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(s.t('sound'), style: Theme.of(context).textTheme.titleMedium)),
            for (final a in allAzanSounds)
              if (a != AzanSound.custom) tile(a),
            const Divider(),
            if (hasCustom) tile(AzanSound.custom),
            ListTile(
              leading: _busy
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.upload_file, color: scheme.primary),
              title: Text(s.t(hasCustom ? 'custom_replace' : 'custom_choose')),
              subtitle: Text(s.t('custom_hint')),
              onTap: _busy ? null : () => _pickFile(s),
            ),
          ],
        ),
      ),
    );
  }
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

/// Shown on Android when exact alarms are not allowed, so azans could be late.
class _ExactAlarmTile extends StatefulWidget {
  const _ExactAlarmTile();

  @override
  State<_ExactAlarmTile> createState() => _ExactAlarmTileState();
}

class _ExactAlarmTileState extends State<_ExactAlarmTile> with WidgetsBindingObserver {
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final services = context.read<AppServices>();
    final ok = await services.notifications.canScheduleExact();
    if (!mounted) return;
    if (ok && !_allowed) services.rescheduleReminders(); // now with exact timing
    setState(() => _allowed = ok);
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed) return const SizedBox.shrink();
    final s = context.watch<Settings>();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      color: scheme.errorContainer,
      child: ListTile(
        leading: Icon(Icons.alarm_off, color: scheme.onErrorContainer),
        title: Text(s.t('exact_alarm_title'), style: TextStyle(color: scheme.onErrorContainer)),
        subtitle: Text(s.t('exact_alarm_hint'), style: TextStyle(color: scheme.onErrorContainer)),
        onTap: () => context.read<AppServices>().notifications.requestExact(),
      ),
    );
  }
}
