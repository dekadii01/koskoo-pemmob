import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temu_kos/app/app_state.dart';
import 'package:temu_kos/widgets/data_loader.dart';

void main() {
  testWidgets('perubahan periode tidak menampilkan hasil lama ketika memuat data baru', (tester) async {
    final state = AppState();
    Future<void> show(String period, Future<String> value) => tester.pumpWidget(AppScope(state: state,
      child: MaterialApp(home: DataLoader<String>(deps: [period], load: () => value,
        loading: const Text('memuat'), builder: (_, data) => Text(data)))));
    await show('Desember', Future.value('kamar Desember'));
    await tester.pump();
    expect(find.text('kamar Desember'), findsOneWidget);
    final pending = Completer<String>();
    await show('Januari', pending.future);
    await tester.pump();
    expect(find.text('kamar Desember'), findsNothing);
    expect(find.text('memuat'), findsOneWidget);
    pending.complete('kamar Januari');
    await tester.pumpAndSettle();
    expect(find.text('kamar Januari'), findsOneWidget);
  });
}
