import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // A missing icon only shows as an empty space at run time.
  test('every icon named in the code is bundled', () {
    final names = {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart'))
          for (final m in RegExp(r"'([a-z0-9-]+-(?:linear|bold))'").allMatches(f.readAsStringSync()))
            m[1]!,
      for (final tab in ['home-2', 'leaf', 'chart-square', 'settings']) ...[
        '$tab-linear',
        '$tab-bold',
      ],
    };
    expect(names.length, greaterThan(20));
    for (final name in names) {
      expect(File('assets/solar/$name.png').existsSync(), isTrue, reason: name);
    }
  });
}
