// Genera capturas PNG de las pantallas con datos de ejemplo.
// Uso:
//   flutter test tool/screenshots_test.dart --update-goldens --dart-define=FLUTTER_ROOT=<ruta de flutter>
// Las imágenes quedan en tool/capturas/.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sebasgova_edicion/main.dart';
import 'package:sebasgova_edicion/services/demo_data.dart';
import 'package:sebasgova_edicion/services/storage_service.dart';

const flutterRoot = String.fromEnvironment('FLUTTER_ROOT');

Future<void> loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File('$flutterRoot/bin/cache/artifacts/material_fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

final rootKey = GlobalKey();

Future<void> boot(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  SharedPreferences.setMockInitialValues({
    StorageService.key: jsonEncode(buildDemoData().toJson()),
  });
  await tester.pumpWidget(RepaintBoundary(key: rootKey, child: const SebasgovaApp()));
  await tester.pumpAndSettle();
}

Future<void> shot(String name) =>
    expectLater(find.byKey(rootKey), matchesGoldenFile('capturas/$name.png'));

Future<void> go(WidgetTester tester, String section) async {
  await tester.tap(find.byIcon(Icons.menu));
  await tester.pumpAndSettle();
  await tester.tap(find.text(section).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await loadFont('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
    await loadFont('MaterialIcons', ['MaterialIcons-Regular.otf']);
  });

  const phone = Size(390, 844);

  testWidgets('capturas móviles', (tester) async {
    await boot(tester, phone);
    await shot('01_resumen');

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await shot('02_menu');
    await tester.tap(find.text('Pipeline').last);
    await tester.pumpAndSettle();
    await shot('03_pipeline');

    await go(tester, 'Proyectos');
    await shot('04_proyectos_tablero');

    // Arrastrar y soltar: se mantiene presionada la tarjeta y se mueve.
    final gesture = await tester.startGesture(tester.getCenter(find.text('VSL lanzamiento café')));
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(40, 30));
    await tester.pump();
    await shot('05_arrastrar_tarjeta');
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'noviembre');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reels noviembre (x8)'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -520));
    await tester.pumpAndSettle();
    await shot('06_ficha_videos_tandas');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    await shot('07_formulario_validacion');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await go(tester, 'Clientes');
    await shot('08_clientes');

    await go(tester, 'Pendientes');
    await shot('09_pendientes');

    await go(tester, 'Finanzas');
    await shot('10_finanzas_resumen');
    await tester.drag(find.byType(ListView).last, const Offset(0, -1600));
    await tester.pumpAndSettle();
    await shot('11_finanzas_dona');
    await tester.tap(find.text('Transf.'));
    await tester.pumpAndSettle();
    await shot('12_transferencias');
    await tester.tap(find.text('Transferencia'));
    await tester.pumpAndSettle();
    await shot('13_form_transferencia');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await go(tester, 'Entregas');
    await shot('14_entregas_lista');
    await tester.tap(find.text('Calendario'));
    await tester.pumpAndSettle();
    await shot('15_entregas_calendario');

    await go(tester, 'Ajustes');
    await tester.drag(find.byType(ListView).last, const Offset(0, -560));
    await tester.pumpAndSettle();
    await shot('16_ajustes_etapas_cuentas');
    await tester.drag(find.byType(ListView).last, const Offset(0, -1400));
    await tester.pumpAndSettle();
    await shot('17_ajustes_estado');
  });

  testWidgets('captura escritorio', (tester) async {
    await boot(tester, const Size(1280, 800));
    await tester.tap(find.text('Proyectos'));
    await tester.pumpAndSettle();
    await shot('18_escritorio_proyectos');
  });
}
