import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../app_state.dart';
import '../services/audio.dart';
import '../services/quran.dart';
import '../services/settings.dart';
import '../theme.dart';

class SurahScreen extends StatefulWidget {
  final int surah;
  final int? initialAyah;
  const SurahScreen({super.key, required this.surah, this.initialAyah});

  @override
  State<SurahScreen> createState() => _SurahScreenState();
}

class _SurahScreenState extends State<SurahScreen> {
  final _scroll = ItemScrollController();
  final _positions = ItemPositionsListener.create();
  late final AyahPlayer _player;

  @override
  void initState() {
    super.initState();
    final services = context.read<AppServices>();
    _player = services.player;
    services.api.track('surah_open', surah: widget.surah);
    _positions.itemPositions.addListener(_rememberPosition);
    _player.addListener(_followPlayback);
  }

  @override
  void dispose() {
    _positions.itemPositions.removeListener(_rememberPosition);
    _player.removeListener(_followPlayback);
    super.dispose();
  }

  void _rememberPosition() {
    final visible = _positions.itemPositions.value.where((p) => p.itemTrailingEdge > 0);
    if (visible.isEmpty) return;
    final first = visible.reduce((a, b) => a.index < b.index ? a : b).index;
    // index 0 is the header, so ayah number == index (min. 1)
    context.read<Settings>().lastRead = Bookmark(widget.surah, first < 1 ? 1 : first);
  }

  int? _lastFollowed;
  void _followPlayback() {
    final c = _player.current;
    if (c == null || c.surah != widget.surah || c.number == _lastFollowed || !_scroll.isAttached) return;
    _lastFollowed = c.number;
    _scroll.scrollTo(index: c.number, duration: const Duration(milliseconds: 400), alignment: 0.1);
  }

  @override
  Widget build(BuildContext context) {
    final services = context.read<AppServices>();
    final s = context.watch<Settings>();
    final repo = context.watch<QuranRepository>();
    final player = context.watch<AyahPlayer>();
    final surah = repo.surahs[widget.surah - 1];
    final ayahs = repo.ayahsOf(widget.surah);
    final playingHere = player.current?.surah == widget.surah;

    if (player.error != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || player.error == null) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('audio_error'))));
        player.error = null;
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text('${surah.number}. ${surah.name}'),
            Text(surah.arabicName, style: const TextStyle(fontFamily: quranFont, fontSize: 14)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: playingHere ? s.t('stop') : s.t('play_all'),
            icon: Icon(playingHere ? Icons.stop_circle_outlined : Icons.play_circle_outline),
            onPressed: () =>
                playingHere ? player.stop() : player.playFrom(ayahs, 0, services.reciter, continuous: true),
          ),
        ],
      ),
      body: ScrollablePositionedList.builder(
        itemScrollController: _scroll,
        itemPositionsListener: _positions,
        initialScrollIndex: (widget.initialAyah ?? 0).clamp(0, ayahs.length),
        itemCount: ayahs.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) return _Header(surah: surah);
          final a = ayahs[i - 1];
          return _AyahTile(
            ayah: a,
            fontSize: s.arabicFontSize,
            showAz: s.showAz,
            showRu: s.showRu,
            playing: player.isCurrent(a),
            loading: player.isCurrent(a) && player.loading,
            bookmarked: s.isBookmarked(a.surah, a.number),
            onPlay: () => player.toggle(ayahs, i - 1, services.reciter),
            onPlayFromHere: () => player.playFrom(ayahs, i - 1, services.reciter, continuous: true),
            onBookmark: () {
              final added = s.toggleBookmark(a.surah, a.number);
              if (added) services.api.track('ayah_bookmark', surah: a.surah, ayah: a.number);
            },
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Surah surah;
  const _Header({required this.surah});

  @override
  Widget build(BuildContext context) {
    final s = context.read<Settings>();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: brandGreen, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Text(
            surah.arabicName,
            style: const TextStyle(fontFamily: quranFont, color: Colors.white, fontSize: 30),
          ),
          const SizedBox(height: 4),
          Text('${surah.name} · ${surah.meaning}', style: const TextStyle(color: Colors.white70)),
          Text(
            '${s.t(surah.meccan ? 'meccan' : 'medinan')} · ${surah.ayahCount} ${s.t('ayahs')}',
            style: const TextStyle(color: Colors.white70),
          ),
          if (surah.number != 1 && surah.number != 9) ...[
            Divider(color: scheme.onPrimary.withValues(alpha: 0.3), height: 24),
            const Text(
              QuranRepository.bismillah,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: quranFont, color: brandGold, fontSize: 24, height: 2),
            ),
          ],
        ],
      ),
    );
  }
}

class _AyahTile extends StatelessWidget {
  final Ayah ayah;
  final double fontSize;
  final bool showAz, showRu, playing, loading, bookmarked;
  final VoidCallback onPlay, onPlayFromHere, onBookmark;

  const _AyahTile({
    required this.ayah,
    required this.fontSize,
    required this.showAz,
    required this.showRu,
    required this.playing,
    required this.loading,
    required this.bookmarked,
    required this.onPlay,
    required this.onPlayFromHere,
    required this.onBookmark,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      color: playing ? scheme.primaryContainer.withValues(alpha: 0.35) : null,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(20)),
                child: Text('${ayah.surah}:${ayah.number}', style: TextStyle(color: scheme.onSecondaryContainer)),
              ),
              const Spacer(),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else
                IconButton(
                  onPressed: onPlay,
                  icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_outline, color: scheme.primary),
                ),
              IconButton(
                onPressed: onBookmark,
                icon: Icon(bookmarked ? Icons.bookmark : Icons.bookmark_border, color: scheme.primary),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'from') onPlayFromHere();
                  if (v == 'copy') {
                    Clipboard.setData(
                      ClipboardData(
                        text: [
                          ayah.arabic,
                          if (showAz && ayah.az != null) ayah.az,
                          if (showRu && ayah.ru != null) ayah.ru,
                          '(${ayah.surah}:${ayah.number})',
                        ].join('\n\n'),
                      ),
                    );
                  }
                },
                itemBuilder: (_) {
                  final s = context.read<Settings>();
                  return [
                    PopupMenuItem(
                      value: 'from',
                      child: ListTile(leading: const Icon(Icons.playlist_play), title: Text(s.t('play_from_here'))),
                    ),
                    PopupMenuItem(
                      value: 'copy',
                      child: ListTile(leading: const Icon(Icons.copy), title: Text(s.t('copy'))),
                    ),
                  ];
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ayah.arabic,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: arabicStyle(context, fontSize),
          ),
          if (showAz && ayah.az != null) ...[
            const SizedBox(height: 10),
            _Translation(label: 'AZ', text: ayah.az!, style: text.bodyLarge),
          ],
          if (showRu && ayah.ru != null) ...[
            const SizedBox(height: 10),
            _Translation(label: 'RU', text: ayah.ru!, style: text.bodyLarge),
          ],
          const SizedBox(height: 8),
          Divider(color: scheme.outlineVariant, height: 1),
        ],
      ),
    );
  }
}

class _Translation extends StatelessWidget {
  final String label;
  final String text;
  final TextStyle? style;
  const _Translation({required this.label, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3, right: 8),
          child: Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: scheme.primary),
          ),
        ),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}
