import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sebasgova_edicion/main.dart';
import 'package:sebasgova_edicion/services/demo_data.dart';
import 'package:sebasgova_edicion/services/storage_service.dart';

/// Arranca la app en tamaño de celular, opcionalmente con los datos de ejemplo.
Future<void> boot(WidgetTester tester, {bool demo = false}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(
      demo ? {StorageService.key: jsonEncode(buildDemoData().toJson())} : {});
  await tester.pumpWidget(const SebasgovaApp());
  await tester.pumpAndSettle();
}

Future<void> go(WidgetTester tester, String section) async {
  await tester.tap(find.byIcon(Icons.menu));
  await tester.pumpAndSettle();
  await tester.tap(find.text(section).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la app inicia y muestra el resumen', (tester) async {
    await boot(tester);
    expect(find.text('Resumen'), findsWidgets);
    expect(find.byType(Scaffold), findsWidgets);
  });

  testWidgets('se puede navegar a Clientes desde el menú', (tester) async {
    await boot(tester);
    await go(tester, 'Clientes');
    expect(find.text('Aún no tienes clientes'), findsOneWidget);
  });

  testWidgets('formulario de proyecto valida el título obligatorio', (tester) async {
    await boot(tester);
    await go(tester, 'Proyectos');
    await tester.tap(find.widgetWithText(FilledButton, 'Proyecto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Ponle un título al proyecto'), findsOneWidget);
  });

  testWidgets('arrastrar una tarjeta la mueve de etapa', (tester) async {
    await boot(tester, demo: true);
    await go(tester, 'Proyectos');
    final start = tester.getCenter(find.text('VSL lanzamiento café'));
    // La segunda columna (Edición) empieza en x≈301 en un celular de 390 px.
    final end = Offset(340, start.dy);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 1; i <= 5; i++) {
      await gesture.moveTo(Offset.lerp(start, end, i / 5)!);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Movido a Edición'), findsOneWidget);
  });

  testWidgets('entregas muestra el calendario mensual', (tester) async {
    await boot(tester, demo: true);
    await go(tester, 'Entregas');
    await tester.tap(find.text('Calendario'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Hoy'), findsOneWidget);
    expect(find.text('L'), findsOneWidget);
  });

  testWidgets('finanzas lista las transferencias', (tester) async {
    await boot(tester, demo: true);
    await go(tester, 'Finanzas');
    await tester.tap(find.text('Transf.'));
    await tester.pumpAndSettle();
    expect(find.text('PayPal → Bancolombia'), findsOneWidget);
  });

  testWidgets('la ficha de un plan mensual muestra videos y tandas', (tester) async {
    await boot(tester, demo: true);
    await go(tester, 'Proyectos');
    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'noviembre');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reels noviembre (x8)'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
        find.text('Videos del plan'), find.byType(ListView).last, const Offset(0, -300));
    expect(find.text('3 de 8 videos entregados'), findsOneWidget);
  });
}
