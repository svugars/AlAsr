/// Build-time configuration.
///
/// Pass the backend address when building:
///   flutter build apk --dart-define=API_BASE_URL=https://api.example.com
/// If it is empty the app works fully offline-capable without statistics,
/// announcements and remote config.
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const quranApi = 'https://api.alquran.cloud/v1';
  static const audioBase = 'https://everyayah.com/data';

  static const appName = 'AlAsr';
}

/// Remote configuration delivered by the backend (`GET /api/v1/config`).
class RemoteConfig {
  final String arabicEdition;
  final String azEdition;
  final String ruEdition;
  final List<Reciter> reciters;
  final String defaultReciter;
  final String defaultCalculationMethod;
  final String defaultMadhab;

  const RemoteConfig({
    required this.arabicEdition,
    required this.azEdition,
    required this.ruEdition,
    required this.reciters,
    required this.defaultReciter,
    required this.defaultCalculationMethod,
    required this.defaultMadhab,
  });

  static const fallback = RemoteConfig(
    arabicEdition: 'quran-uthmani',
    azEdition: 'az.mammadaliyev',
    ruEdition: 'ru.kuliev',
    reciters: [
      Reciter('Alafasy_128kbps', 'Mishary Rashid Alafasy'),
      Reciter('Abdul_Basit_Murattal_192kbps', 'Abdul Basit (Murattal)'),
      Reciter('Husary_128kbps', 'Mahmoud Khalil Al-Husary'),
      Reciter('Minshawy_Murattal_128kbps', 'Mohamed Siddiq Al-Minshawi'),
      Reciter('Abdurrahmaan_As-Sudais_192kbps', 'Abdurrahman As-Sudais'),
    ],
    defaultReciter: 'Alafasy_128kbps',
    defaultCalculationMethod: 'turkey',
    defaultMadhab: 'hanafi',
  );

  factory RemoteConfig.fromJson(Map<String, dynamic> j) {
    final eds = (j['quranEditions'] as Map?)?.cast<String, dynamic>() ?? {};
    final rec =
        (j['reciters'] as List?)?.whereType<Map>().map((r) => Reciter('${r['id']}', '${r['name']}')).toList() ??
        fallback.reciters;
    return RemoteConfig(
      arabicEdition: eds['arabic'] as String? ?? fallback.arabicEdition,
      azEdition: eds['az'] as String? ?? fallback.azEdition,
      ruEdition: eds['ru'] as String? ?? fallback.ruEdition,
      reciters: rec.isEmpty ? fallback.reciters : rec,
      defaultReciter: j['defaultReciter'] as String? ?? fallback.defaultReciter,
      defaultCalculationMethod: j['defaultCalculationMethod'] as String? ?? fallback.defaultCalculationMethod,
      defaultMadhab: j['defaultMadhab'] as String? ?? fallback.defaultMadhab,
    );
  }

  Map<String, dynamic> toJson() => {
    'quranEditions': {'arabic': arabicEdition, 'az': azEdition, 'ru': ruEdition},
    'reciters': [
      for (final r in reciters) {'id': r.id, 'name': r.name},
    ],
    'defaultReciter': defaultReciter,
    'defaultCalculationMethod': defaultCalculationMethod,
    'defaultMadhab': defaultMadhab,
  };
}

class Reciter {
  final String id;
  final String name;
  const Reciter(this.id, this.name);
}
