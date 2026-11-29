import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/quran.dart';
import '../services/settings.dart';
import 'surah_screen.dart';

class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>();
    final repo = context.watch<QuranRepository>();
    final list = s.bookmarks;

    return Scaffold(
      appBar: AppBar(title: Text(s.t('bookmarks'))),
      body: list.isEmpty
          ? Center(child: Text(s.t('no_bookmarks')))
          : ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final b = list[i];
                final ayahs = repo.ayahsOf(b.surah);
                if (b.ayah > ayahs.length) return const SizedBox.shrink();
                final a = ayahs[b.ayah - 1];
                final tr = s.language == 'ru' ? a.ru : a.az;
                return ListTile(
                  title: Text('${b.surah}. ${repo.surahs[b.surah - 1].name} : ${b.ayah}'),
                  subtitle: Text(tr ?? a.arabic, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => s.toggleBookmark(b.surah, b.ayah),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SurahScreen(surah: b.surah, initialAyah: b.ayah),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
