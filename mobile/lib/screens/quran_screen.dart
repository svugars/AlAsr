import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/api.dart';
import '../services/quran.dart';
import '../services/settings.dart';
import '../theme.dart';
import 'bookmarks_screen.dart';
import 'surah_screen.dart';

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final repo = context.read<QuranRepository>();
      if (repo.state == QuranState.idle) repo.load(context.read<Api>().config);
    });
  }

  void _open(BuildContext context, int surah, {int? ayah}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SurahScreen(surah: surah, initialAyah: ayah),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>();
    final repo = context.watch<QuranRepository>();
    final scheme = Theme.of(context).colorScheme;

    Widget body;
    switch (repo.state) {
      case QuranState.idle:
      case QuranState.loading:
        body = Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.t('downloading_quran')),
                const SizedBox(height: 16),
                LinearProgressIndicator(value: repo.progress == 0 ? null : repo.progress),
              ],
            ),
          ),
        );
      case QuranState.error:
        body = Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.t('download_failed')),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => repo.load(context.read<Api>().config), child: Text(s.t('retry'))),
            ],
          ),
        );
      case QuranState.ready:
        final q = _query.toLowerCase();
        final list = repo.surahs
            .where(
              (x) =>
                  q.isEmpty || '${x.number}' == q || x.name.toLowerCase().contains(q) || x.arabicName.contains(_query),
            )
            .toList();
        final last = s.lastRead;
        body = ListView.builder(
          itemCount: list.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SearchBar(
                  hintText: s.t('search_surah'),
                  leading: const Icon(Icons.search),
                  onChanged: (v) => setState(() => _query = v.trim()),
                  elevation: const WidgetStatePropertyAll(0),
                ),
              );
            }
            if (i == 1) {
              if (last == null || q.isNotEmpty) return const SizedBox.shrink();
              final ls = repo.surahs[last.surah - 1];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  leading: Icon(Icons.history, color: scheme.primary),
                  title: Text(s.t('continue_reading')),
                  subtitle: Text('${ls.number}. ${ls.name} · ${last.ayah}'),
                  onTap: () => _open(context, last.surah, ayah: last.ayah),
                ),
              );
            }
            final x = list[i - 2];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Text('${x.number}', style: TextStyle(color: scheme.onPrimaryContainer, fontSize: 13)),
              ),
              title: Text(x.name),
              subtitle: Text('${s.t(x.meccan ? 'meccan' : 'medinan')} · ${x.ayahCount} ${s.t('ayahs')}'),
              trailing: Text(x.arabicName, style: const TextStyle(fontFamily: quranFont, fontSize: 20)),
              onTap: () => _open(context, x.number),
            );
          },
        );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('tab_quran')),
        actions: [
          IconButton(
            tooltip: s.t('bookmarks'),
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: repo.state == QuranState.ready
                ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BookmarksScreen()))
                : null,
          ),
        ],
      ),
      body: body,
    );
  }
}
