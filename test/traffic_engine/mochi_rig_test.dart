import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/traffic_engine/presentation/mochi/mochi_director.dart';
import 'package:green_pocket/features/traffic_engine/presentation/widgets/mochi_peek.dart';

/// ADR-004: los nombres del archivo Lottie y los del código deben coincidir.
/// Si alguien renombra una capa o un marcador en Creator, este test falla.
void main() {
  final json = jsonDecode(File(MochiPeek.asset).readAsStringSync()) as Map<String, dynamic>;
  final layers = (json['layers'] as List).cast<Map<String, dynamic>>();

  /// Rutas "capa/grupo/grupo" de todos los grupos con nombre.
  Set<String> namedPaths() {
    final paths = <String>{};
    void walk(List items, String prefix) {
      for (final item in items.cast<Map<String, dynamic>>()) {
        if (item['ty'] != 'gr') continue;
        final name = item['nm'] as String?;
        final path = name == null ? prefix : '$prefix/$name';
        if (name != null) paths.add(path);
        walk(item['it'] as List, path);
      }
    }

    for (final layer in layers) {
      final name = layer['nm'] as String;
      paths.add(name);
      walk((layer['shapes'] as List?) ?? const [], name);
    }
    return paths;
  }

  test('tiene los marcadores que reproduce MochiPeek', () {
    final markers = (json['markers'] as List).map((m) => m['cm'] as String).toSet();
    expect(markers, containsAll(MochiRig.markers));
  });

  test('tiene todas las capas y caras que controla MochiPeek', () {
    final paths = namedPaths();
    final used = [
      ...MochiRig.paws,
      ...MochiRig.arms,
      ...MochiRig.stars,
      ...MochiRig.props,
      ...MochiRig.happyFace,
      ...MochiRig.worriedFace,
      ...MochiRig.alarmedFace,
    ].map((p) => p.join('/'));
    for (final path in used) {
      expect(paths, contains(path), reason: 'Falta "$path" en ${MochiPeek.asset}');
    }
  });

  test('por defecto se ve solo la cara feliz', () {
    double opacityOf(String path) {
      final parts = path.split('/');
      var items = (layers.firstWhere((l) => l['nm'] == parts.first)['shapes'] as List)
          .cast<Map<String, dynamic>>();
      Map<String, dynamic>? group;
      for (final name in parts.skip(1)) {
        group = items.firstWhere((i) => i['ty'] == 'gr' && i['nm'] == name);
        items = (group['it'] as List).cast<Map<String, dynamic>>();
      }
      final transform = items.firstWhere((i) => i['ty'] == 'tr');
      return (transform['o']['k'] as num).toDouble();
    }

    expect(opacityOf('cabeza/ojos'), 100);
    expect(opacityOf('cabeza/cara_preocupada'), 0);
    expect(opacityOf('cabeza/cara_alarmada'), 0);
  });

  test('cada reacción tiene su marcador', () {
    for (final reaction in MochiReaction.values) {
      for (final greeting in MochiGreeting.values) {
        expect(
          MochiRig.markers,
          containsAll(MochiRig.markersFor(reaction, greeting).toSet()),
          reason: '${reaction.name} / ${greeting.name}',
        );
      }
    }
  });

  test('los accesorios (moneda, "!", confeti, suspiro) solo se ven en su reacción', () {
    final markers = {
      for (final m in (json['markers'] as List).cast<Map<String, dynamic>>())
        m['cm'] as String: (m['tm'] as num).toDouble(),
    };
    for (final (layer, marker) in [
      ('moneda', 'catch_coin'),
      ('sorpresa', 'startle'),
      ('confeti', 'celebrate'),
      ('suspiro', 'sigh'),
    ]) {
      final keys = (layers.firstWhere((l) => l['nm'] == layer)['ks']['o']['k'] as List)
          .cast<Map<String, dynamic>>();
      // Invisible al inicio y al final, visible solo desde su marcador.
      expect((keys.first['s'] as List).first, 0, reason: layer);
      expect((keys.last['s'] as List).first, 0, reason: layer);
      final firstVisible = keys.firstWhere((k) => (k['s'] as List).first > 0);
      expect((firstVisible['t'] as num).toDouble(), greaterThanOrEqualTo(markers[marker]!),
          reason: layer);
    }
  });
}
