import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// APP-05: o app aparece uma vez só nos recentes do Android. É uma trava sobre os
/// arquivos do Android; a tela de recentes só dá para conferir num aparelho.
void main() {
  test('MainActivity é singleTask e usa a afinidade padrão', () {
    final manifesto = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final atividade = RegExp(r'<activity\b[^>]*>').firstMatch(manifesto)!.group(0)!;
    expect(atividade, contains('android:name=".MainActivity"'));
    expect(atividade, contains('android:launchMode="singleTask"'));
    expect(atividade, isNot(contains('taskAffinity')));
    expect(manifesto, isNot(contains('documentLaunchMode')));
  });

  test('a limpeza dos cartões antigos não roda na TV e poupa a tarefa atual', () {
    final kotlin = File('android/app/src/main/kotlin/br/com/vnexustv/vnexus_tv/MainActivity.kt').readAsStringSync();
    final tv = kotlin.indexOf('UI_MODE_TYPE_TELEVISION) return');
    final atual = kotlin.indexOf('idDaTarefa(tarefa) == taskId) continue');
    final remove = kotlin.indexOf('finishAndRemoveTask()');
    expect(tv, greaterThan(0));
    expect(atual, greaterThan(tv));
    expect(remove, greaterThan(atual));
  });
}
