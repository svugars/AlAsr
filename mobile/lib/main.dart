import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'screens/home_shell.dart';
import 'services/api.dart';
import 'services/audio.dart';
import 'services/quran.dart';
import 'services/settings.dart';
import 'services/sound_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final services = await AppServices.create();
  runApp(AlAsrApp(services: services));
  // iOS: bundled azan sounds must be in Library/Sounds before scheduling.
  await SoundService.installIosSounds();
  // Keep reminders for the coming days scheduled.
  services.rescheduleReminders();
}

class AlAsrApp extends StatelessWidget {
  final AppServices services;
  const AlAsrApp({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppServices>.value(value: services),
        ChangeNotifierProvider<Settings>.value(value: services.settings),
        ChangeNotifierProvider<Api>.value(value: services.api),
        ChangeNotifierProvider<QuranRepository>.value(value: services.quran),
        ChangeNotifierProvider<AyahPlayer>.value(value: services.player),
      ],
      child: Consumer<Settings>(
        builder: (context, s, _) => MaterialApp(
          title: 'AlAsr',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: s.themeMode,
          home: const HomeShell(),
        ),
      ),
    );
  }
}
