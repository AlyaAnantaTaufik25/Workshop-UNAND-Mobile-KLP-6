import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_peserta/core/config/app_info.dart';

void main() {
  test('versi di Tentang Aplikasi sama dengan pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final versi = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec)!.group(1);
    expect(versi, '${AppInfo.versi}+${AppInfo.build}');
  });
}
