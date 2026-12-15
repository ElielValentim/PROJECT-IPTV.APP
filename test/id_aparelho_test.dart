import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/local/id_aparelho.dart';

void main() {
  String uuid() => '11111111-2222-3333-4444-555555555555';
  const android = 'a1b2c3d4e5f60718';

  test('hash estável, 32 caracteres hex, sem o ANDROID_ID puro', () {
    final id = IdAparelho.deAndroidId(android);
    expect(id, IdAparelho.deAndroidId(android));
    expect(id, IdAparelho.deAndroidId(' A1B2C3D4E5F60718 '));
    expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(id, isNot(contains(android)));
    expect(IdAparelho.deAndroidId('b1b2c3d4e5f60718'), isNot(id));
  });

  test('ANDROID_ID inválido: vazio, nulo, emulador antigo ou só zeros', () {
    for (final v in [null, '', '   ', '9774d56d682e549c', '9774D56D682E549C', '0000000000000000', 'xyz']) {
      expect(IdAparelho.androidIdValido(v), isFalse, reason: '$v');
    }
    expect(IdAparelho.androidIdValido(android), isTrue);
  });

  test('reserva: ANDROID_ID inválido usa o UUID guardado, ou cria um', () {
    final r = IdAparelho.resolver(androidId: '9774d56d682e549c', antigo: 'uuid-antigo', migrado: false, gerarUuid: uuid);
    expect(r.id, 'uuid-antigo');
    expect(r.migracaoPendente, isFalse);
    expect(r.guardar, isFalse);
    final n = IdAparelho.resolver(androidId: null, antigo: null, migrado: false, gerarUuid: uuid);
    expect(n.id, uuid());
    expect(n.guardar, isTrue);
  });

  test('instalação nova: usa o id do ANDROID_ID e guarda', () {
    final r = IdAparelho.resolver(androidId: android, antigo: null, migrado: false, gerarUuid: uuid);
    expect(r.id, IdAparelho.deAndroidId(android));
    expect(r.migracaoPendente, isFalse);
    expect(r.guardar, isTrue);
  });

  test('migração pendente: continua o UUID antigo e pede a migração', () {
    final r = IdAparelho.resolver(androidId: android, antigo: 'uuid-antigo', migrado: false, gerarUuid: uuid);
    expect(r.id, 'uuid-antigo');
    expect(r.migrarPara, IdAparelho.deAndroidId(android));
  });

  test('migração feita: usa só o id novo', () {
    final r = IdAparelho.resolver(androidId: android, antigo: 'uuid-antigo', migrado: true, gerarUuid: uuid);
    expect(r.id, IdAparelho.deAndroidId(android));
    expect(r.migracaoPendente, isFalse);
    final depois = IdAparelho.resolver(androidId: android, antigo: IdAparelho.deAndroidId(android), migrado: false, gerarUuid: uuid);
    expect(depois.id, IdAparelho.deAndroidId(android));
    expect(depois.migracaoPendente, isFalse);
    expect(depois.guardar, isFalse);
  });
}
