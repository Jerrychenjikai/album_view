import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const int _warnSourceFileLines = 700;
const int _maxSourceFileLines = 1000;
const List<String> _exemptPrefixes = ['lib/l10n/'];

void main() {
  test(
    'all source files under lib/ (excluding l10n) warn over $_warnSourceFileLines lines and must have at most $_maxSourceFileLines lines',
    () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue, reason: 'Expected lib/ directory at project root.');

      final dartFiles = libDir
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((file) {
            final normalizedPath = file.path.replaceAll('\\', '/');
            return normalizedPath.endsWith('.dart') &&
                !_exemptPrefixes.any(normalizedPath.startsWith);
          })
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

      expect(dartFiles, isNotEmpty, reason: 'Expected at least one .dart source file under lib/.');

      final warnings = <String>[];
      final oversized = <String>[];
      for (final file in dartFiles) {
        final lineCount = file.readAsLinesSync().length;
        final normalizedPath = file.path.replaceAll('\\', '/');
        if (lineCount > _maxSourceFileLines) {
          oversized.add('$normalizedPath ($lineCount lines)');
        } else if (lineCount > _warnSourceFileLines) {
          warnings.add('$normalizedPath ($lineCount lines)');
        }
      }

      if (warnings.isNotEmpty) {
        // ignore: avoid_print
        print(
          'WARNING: Source files exceeding $_warnSourceFileLines lines (consider splitting soon):\n'
          '${warnings.map((entry) => '  - $entry').join('\n')}',
        );
      }

      expect(
        oversized,
        isEmpty,
        reason: 'Source files must not exceed $_maxSourceFileLines lines and must be split:\n'
            '${oversized.map((entry) => '  - $entry').join('\n')}',
      );
    },
  );
}
