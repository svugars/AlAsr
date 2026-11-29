import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/prayer.dart';
import '../services/qibla_info.dart';
import '../services/settings.dart';
import '../theme.dart';

/// Qibla compass. The sensor stream is only listened to while the tab is visible.
/// The info button shows magnetic declination and the distance to the Kaaba.
class QiblaScreen extends StatelessWidget {
  final bool active;
  const QiblaScreen({super.key, required this.active});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Settings>();
    final loc = s.location;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('qibla_direction')),
        actions: [
          if (loc != null)
            IconButton(
              tooltip: s.t('qibla_info'),
              isSelected: s.qiblaInfo,
              icon: const Icon(Icons.info_outline),
              selectedIcon: const Icon(Icons.info),
              onPressed: () => s.qiblaInfo = !s.qiblaInfo,
            ),
        ],
      ),
      body: loc == null
          ? Center(
              child: Padding(padding: const EdgeInsets.all(24), child: Text(s.t('location_unknown'))),
            )
          : !active
          ? const SizedBox.shrink()
          : _Compass(loc: loc, s: s),
    );
  }
}

class _Compass extends StatelessWidget {
  final SavedLocation loc;
  final Settings s;
  const _Compass({required this.loc, required this.s});

  @override
  Widget build(BuildContext context) {
    final qibla = PrayerCalculator.qiblaDirection(loc);
    final declination = magneticDeclination(loc.lat, loc.lng);
    final stream = FlutterCompass.events;
    final scheme = Theme.of(context).colorScheme;
    final info = Column(
      children: [
        Text(
          '${qibla.toStringAsFixed(1)}° ${s.t('degrees_from_north')}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (s.qiblaInfo) ...[
          const SizedBox(height: 12),
          _InfoPanel(
            rows: [
              (Icons.explore_outlined, s.t('declination'), _formatDeclination(declination)),
              (
                Icons.social_distance,
                s.t('distance_to_kaaba'),
                '${NumberFormat.decimalPattern(s.language).format(distanceToKaabaKm(loc.lat, loc.lng).round())} km',
              ),
              (Icons.navigation_outlined, s.t('qibla_bearing'), '${qibla.toStringAsFixed(1)}°'),
            ],
          ),
        ],
      ],
    );
    if (stream == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Text(s.t('compass_unavailable')), const SizedBox(height: 8), info],
        ),
      );
    }
    return StreamBuilder<CompassEvent>(
      stream: stream,
      builder: (context, snap) {
        // Android reports magnetic north, iOS true north: correct Android by the declination.
        final raw = snap.data?.heading;
        final heading = raw == null
            ? null
            : (defaultTargetPlatform == TargetPlatform.android ? raw + declination : raw);
        // Without sensor data the dial is shown static with North up.
        final noSensor = heading == null;
        final h = heading ?? 0;
        // Angle of the Qibla relative to where the top of the phone points.
        final rel = ((qibla - h) % 360 + 360) % 360;
        final aligned = !noSensor && (rel < 5 || rel > 355);
        final color = aligned ? brandGreen : brandGold;
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                noSensor ? s.t('compass_unavailable') : (aligned ? s.t('qibla_aligned') : s.t('qibla_hint')),
                textAlign: TextAlign.center,
                style: TextStyle(color: aligned ? scheme.primary : null, fontWeight: aligned ? FontWeight.bold : null),
              ),
              const SizedBox(height: 24),
              Flexible(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Dial rotates so that "N" points to real north.
                      Transform.rotate(
                        angle: -h * math.pi / 180,
                        child: CustomPaint(size: Size.infinite, painter: _DialPainter(scheme)),
                      ),
                      // Needle towards the Kaaba.
                      Transform.rotate(
                        angle: rel * math.pi / 180,
                        child: Column(
                          children: [
                            Icon(Icons.mosque, size: 40, color: color),
                            Expanded(
                              child: FractionallySizedBox(
                                heightFactor: 0.85,
                                child: Container(
                                  width: 6,
                                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                                ),
                              ),
                            ),
                            const Expanded(child: SizedBox()),
                          ],
                        ),
                      ),
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              info,
            ],
          ),
        );
      },
    );
  }
}

class _DialPainter extends CustomPainter {
  final ColorScheme scheme;
  _DialPainter(this.scheme);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 4;
    canvas.drawCircle(c, r, Paint()..color = scheme.surfaceContainerHigh);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = scheme.outlineVariant
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final tick = Paint()..color = scheme.outline;
    for (var d = 0; d < 360; d += 10) {
      final a = d * math.pi / 180;
      final len = d % 90 == 0 ? 18.0 : 8.0;
      tick.strokeWidth = d % 90 == 0 ? 3 : 1;
      canvas.drawLine(
        c + Offset(math.sin(a) * (r - len), -math.cos(a) * (r - len)),
        c + Offset(math.sin(a) * r, -math.cos(a) * r),
        tick,
      );
    }
    const labels = {'N': 0, 'E': 90, 'S': 180, 'W': 270};
    labels.forEach((l, d) {
      final a = d * math.pi / 180;
      final tp = TextPainter(
        text: TextSpan(
          text: l,
          style: TextStyle(color: l == 'N' ? Colors.red : scheme.onSurface, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = c + Offset(math.sin(a) * (r - 36), -math.cos(a) * (r - 36));
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    });
  }

  @override
  bool shouldRepaint(covariant _DialPainter old) => old.scheme != scheme;
}

String _formatDeclination(double d) => '${d.abs().toStringAsFixed(1)}° ${d >= 0 ? 'E' : 'W'}';

class _InfoPanel extends StatelessWidget {
  final List<(IconData, String, String)> rows;
  const _InfoPanel({required this.rows});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final (icon, label, value) in rows)
              ListTile(
                dense: true,
                leading: Icon(icon, color: scheme.primary),
                title: Text(label),
                trailing: Text(value, style: Theme.of(context).textTheme.titleSmall),
              ),
          ],
        ),
      ),
    );
  }
}
