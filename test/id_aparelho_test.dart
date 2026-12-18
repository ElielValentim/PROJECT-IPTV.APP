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

  group('Windows', () {
    const guid = '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0';
    const machineId = '{ABCDEF01-2345-6789-ABCD-EF0123456789}';

    test('hash com prefixo vnexustv:win:, 32 hex, sem o valor cru', () {
      final id = IdAparelho.deWindows(guid);
      expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(id, isNot(contains(guid.replaceAll('-', '').substring(0, 8))));
      expect(id, IdAparelho.deWindows(' ${guid.toUpperCase()} '));
      // Mesmo valor no Android daria outro id (prefixo diferente).
      expect(id, isNot(IdAparelho.deAndroidId(guid)));
    });

    test('MachineGuid primeiro; sem ele, MachineId; sem nenhum, nulo', () {
      expect(IdAparelho.idWindows(machineGuid: guid, machineId: machineId), IdAparelho.deWindows(guid));
      expect(IdAparelho.idWindows(machineGuid: '', machineId: machineId), IdAparelho.deWindows(machineId));
      expect(IdAparelho.idWindows(machineGuid: '00000000-0000-0000-0000-000000000000', machineId: machineId),
          IdAparelho.deWindows(machineId));
      expect(IdAparelho.idWindows(machineGuid: null, machineId: '{00000000-0000-0000-0000-000000000000}'), isNull);
      expect(IdAparelho.idWindows(), isNull);
    });

    test('resolver: usa o id do Windows; sem ele, o UUID guardado', () {
      final novo = IdAparelho.deWindows(guid);
      final r = IdAparelho.resolver(idWindowsHash: novo, antigo: null, migrado: false, gerarUuid: uuid);
      expect(r.id, novo);
      expect(r.guardar, isTrue);
      final semId = IdAparelho.resolver(idWindowsHash: null, antigo: 'uuid-antigo', migrado: false, gerarUuid: uuid);
      expect(semId.id, 'uuid-antigo');
      expect(semId.migracaoPendente, isFalse);
      // UUID de uma abertura anterior: mesma migração do Android.
      final antigo = IdAparelho.resolver(idWindowsHash: novo, antigo: 'uuid-antigo', migrado: false, gerarUuid: uuid);
      expect(antigo.id, 'uuid-antigo');
      expect(antigo.migrarPara, novo);
    });
  });
}
