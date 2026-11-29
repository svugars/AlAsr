import 'package:country_flags/country_flags.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../services/location.dart';
import '../services/settings.dart';

/// Page 002 — Location: automatic, refreshable, last known location kept,
/// coordinates copied by tap, country flag. No manual city selection.
class LocationScreen extends StatelessWidget {
  const LocationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>();
    final services = context.read<AppServices>();
    final loc = s.location;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(s.t('location'))),
      body: ValueListenableBuilder<bool>(
        valueListenable: services.locating,
        builder: (context, locating, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: loc == null
                    ? Text(s.t('location_unknown'), textAlign: TextAlign.center)
                    : Column(
                        children: [
                          if (loc.countryCode != null && loc.countryCode!.length == 2)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: CountryFlag.fromCountryCode(
                                loc.countryCode!,
                                theme: const ImageTheme(width: 72, height: 48),
                              ),
                            )
                          else
                            Icon(Icons.location_on, size: 48, color: scheme.primary),
                          const SizedBox(height: 12),
                          Text(loc.name, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
                          if (loc.country != null) Text(loc.country!, style: TextStyle(color: scheme.onSurfaceVariant)),
                        ],
                      ),
              ),
            ),
            if (loc != null)
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.my_location),
                      title: Text(loc.coordinates),
                      subtitle: Text(s.t('tap_to_copy')),
                      trailing: const Icon(Icons.copy, size: 20),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: loc.coordinates));
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('coordinates_copied'))));
                      },
                    ),
                    if (loc.updatedAt != null)
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(s.t('last_updated')),
                        subtitle: Text(DateFormat.yMMMd(s.language).add_Hm().format(loc.updatedAt!)),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: locating ? null : () => refreshWithFeedback(context),
              icon: locating
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh),
              label: Text(locating ? s.t('updating') : s.t('refresh_location')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Runs a location refresh and explains what to do when it fails.
Future<void> refreshWithFeedback(BuildContext context) async {
  final services = context.read<AppServices>();
  final s = services.settings;
  final messenger = ScaffoldMessenger.of(context);
  final error = await services.refreshLocation();
  if (error == null) return;
  final text = switch (error) {
    LocateError.serviceDisabled => s.t('location_service_off'),
    LocateError.failed => s.t('location_failed'),
    _ => s.t('location_denied'),
  };
  messenger.showSnackBar(
    SnackBar(
      content: Text(text),
      action: error == LocateError.failed
          ? null
          : SnackBarAction(label: s.t('open_settings'), onPressed: () => LocationService.openSettings(error)),
    ),
  );
}
