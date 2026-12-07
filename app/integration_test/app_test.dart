import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mapa_camaras_ar/main.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  throw TestFailure('Timeout esperando a que aparezca: $finder');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Carga 44 cámaras offline, filtra por tipo/texto y abre Sugerir',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MapaCamarasApp(),
      ),
    );

    // 1. Esperar a que SQLite cargue el seed inicial de 44 cámaras
    await _pumpUntilFound(tester, find.text('44 ubicaciones activas'));
    expect(find.text('Todos (44)'), findsOneWidget);

    // 2. Filtrar por Radar de velocidad (15)
    final radarChip = find.text('Radar de velocidad (15)');
    await tester.ensureVisible(radarChip);
    await tester.tap(radarChip);
    await _pumpUntilFound(tester, find.text('15 ubicaciones activas'));

    // 3. Volver a Todos (44)
    final allChip = find.text('Todos (44)');
    await tester.ensureVisible(allChip);
    await tester.tap(allChip);
    await _pumpUntilFound(tester, find.text('44 ubicaciones activas'));

    // 4. Buscar por texto "Belgrano" (debe filtrar a las cámaras de Belgrano)
    final searchField = find.byType(TextField).first;
    await tester.enterText(searchField, 'Belgrano');
    await _pumpUntilFound(tester, find.text('2 ubicaciones activas'));

    // Limpiar búsqueda
    await tester.enterText(searchField, '');
    await _pumpUntilFound(tester, find.text('44 ubicaciones activas'));

    // 5. Expandir hoja, abrir ficha de cámara, tocar Confirmar y ver aviso inline offline
    await tester.tap(find.byKey(const ValueKey('sheet_drag_handle')));
    await _pumpUntilFound(tester, find.byType(ListTile));
    final firstCameraTile = find.byType(ListTile).first;
    await tester.ensureVisible(firstCameraTile);
    await tester.tap(firstCameraTile);
    await _pumpUntilFound(tester, find.text('Confirmar'));
    await tester.tap(find.text('Confirmar'));
    await _pumpUntilFound(
      tester,
      find.text(
        'Modo offline local: conectate con Supabase para enviar confirmaciones.',
      ),
    );
    await tester.tapAt(const Offset(20, 80));
    await _pumpUntilFound(tester, find.text('Sugerir'));
    expect(find.text('Confirmar'), findsNothing);

    // 6. Abrir pantalla de Sugerir cámara y volver
    await tester.tap(find.text('Sugerir'));
    await _pumpUntilFound(tester, find.text('Sugerir cámara'));
    expect(find.text('Localidad *'), findsOneWidget);

    await tester.pageBack();
    await _pumpUntilFound(tester, find.text('44 ubicaciones activas'));
  });
}
