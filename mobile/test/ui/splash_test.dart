import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_peserta/core/widgets/splash_screen.dart';

void main() {
  testWidgets('splash tampil saat dibuka lalu memudar dan aplikasi bisa dipakai',
      (tester) async {
    SplashGate.aktif = true;
    addTearDown(() => SplashGate.aktif = false);
    var diketuk = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => SplashGate(child: child!),
      home: Scaffold(
          body: Center(
              child: ElevatedButton(
                  onPressed: () => diketuk++, child: const Text('Isi aplikasi')))),
    ));
    expect(find.byKey(const Key('splash-logo')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('Sistem E-Registrasi & Tanda tangan Andalas'), findsOneWidget);
    // Selama splash, sentuhan tidak tembus ke aplikasi di bawahnya
    await tester.tap(find.text('Isi aplikasi'), warnIfMissed: false);
    expect(diketuk, 0);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('splash-logo')), findsNothing);
    await tester.tap(find.text('Isi aplikasi'));
    expect(diketuk, 1);
    expect(tester.takeException(), isNull);
  });
}
