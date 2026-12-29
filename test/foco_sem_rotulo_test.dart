import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No app instalado o `debugLabel` é sempre nulo: decidir o foco por ele funciona
/// nos testes e falha em release (defeito da 1.0.13).
void main() {
  test('nenhum código decide pelo debugLabel', () {
    final uso = RegExp(r'debugLabel\s*(==|!=|\?*\.)|(==|!=)\s*[\w.?!]*debugLabel');
    final achados = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart'))
          for (final (i, l) in f.readAsLinesSync().indexed)
            if (uso.hasMatch(l)) '${f.path}:${i + 1}',
    ];
    expect(achados, isEmpty);
  });
}
