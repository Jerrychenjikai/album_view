import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const int _maxSourceFileLines = 1000;

void main() {
  test('all source files under lib/ must have at most $_maxSourceFileLines lines', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue, reason: 'Expected lib/ directory at project root.');

    final dartFiles = libDir
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    expect(dartFiles, isNotEmpty, reason: 'Expected at least one .dart source file under lib/.');

    final oversized = <String>[];
    for (final file in dartFiles) {
      final lineCount = file.readAsLinesSync().length;
      if (lineCount > _maxSourceFileLines) {
        final normalizedPath = file.path.replaceAll('\\', '/');
        oversized.add('$normalizedPath ($lineCount lines)');
      }
    }

    expect(
      oversized,
      isEmpty,
      reason: 'Source files must not exceed $_maxSourceFileLines lines and must be split:\n'
          '${oversized.map((entry) => '  - $entry').join('\n')}',
    );
  });
}
