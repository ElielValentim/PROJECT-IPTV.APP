import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/data/supabase/regra_aparelho.dart';

/// PROMPT K2: registro do aparelho pelo contrato do painel.
void main() {
  late List<String> chamadas;
  late RegistroAparelho registro;

  setUp(() {
    chamadas = [];
    registro = RegistroAparelho();
  });

  Future<String?> direto({required bool inserir}) async {
    chamadas.add(inserir ? 'direto+insert' : 'direto');
    return 'id-direto';
  }

  Future<Object?> Function() rpc(Object? resposta) => () async {
        chamadas.add('rpc');
        return resposta;
      };

  Future<Object?> rpcInexistente() async {
    chamadas.add('rpc');
    throw const PostgrestException(message: 'Could not find the function public.registrar_aparelho', code: 'PGRST202');
  }

  test('RPC existe e devolve ok: guarda o aparelho_id, sem insert direto', () async {
    final r = await registro.registrar(
      podeInserir: true,
      rpc: rpc({'ok': true, 'aparelho_id': 'ap-1', 'permitido': true, 'telas_permitidas': 2, 'aparelhos_ativos': 1}),
      direto: direto,
    );
    expect(r.aparelhoId, 'ap-1');
    expect(r.limite, isFalse);
    expect(r.viaRpc, isTrue);
    expect(chamadas, ['rpc']);
    expect(registro.rpcExiste, isTrue);
  });

  test('limite_aparelhos: sem id, vai para o limite de telas', () async {
    final r = await registro.registrar(
      podeInserir: true,
      rpc: rpc({'ok': false, 'motivo': 'limite_aparelhos'}),
      direto: direto,
    );
    expect(r.aparelhoId, isNull);
    expect(r.limite, isTrue);
    expect(r.motivo, 'limite_aparelhos');
    expect(chamadas, ['rpc']);
  });

  test('ok com permitido: false também é limite (mas guarda o id)', () {
    final r = RegistroAparelho.interpretar({'ok': true, 'aparelho_id': 'ap-2', 'permitido': false});
    expect(r.aparelhoId, 'ap-2');
    expect(r.limite, isTrue);
  });

  test('device_id_invalido: recusado, sem limite e sem insert direto', () async {
    final r = await registro.registrar(podeInserir: true, rpc: rpc({'ok': false, 'motivo': 'device_id_invalido'}), direto: direto);
    expect(r.motivo, 'device_id_invalido');
    expect(r.limite, isFalse);
    expect(chamadas, ['rpc']);
  });

  test('RPC inexistente: cai no update + insert direto e não tenta de novo', () async {
    final r = await registro.registrar(podeInserir: true, rpc: rpcInexistente, direto: direto);
    expect(r.aparelhoId, 'id-direto');
    expect(r.viaRpc, isFalse);
    expect(registro.rpcExiste, isFalse);
    await registro.registrar(podeInserir: true, rpc: rpcInexistente, direto: direto);
    expect(chamadas, ['rpc', 'direto+insert', 'direto+insert']);
  });

  test('outro erro da RPC não vira insert direto', () async {
    Future<Object?> falha() async => throw const PostgrestException(message: 'permission denied', code: '42501');
    await expectLater(registro.registrar(podeInserir: true, rpc: falha, direto: direto), throwsA(isA<PostgrestException>()));
    expect(chamadas, isEmpty);
    expect(registro.rpcExiste, isNull);
  });

  test('verificação comum (não pode inserir): só atualiza, nada de RPC nem insert', () async {
    final r = await registro.registrar(podeInserir: false, rpc: rpc({'ok': true, 'aparelho_id': 'x'}), direto: direto);
    expect(r.aparelhoId, 'id-direto');
    expect(chamadas, ['direto']);
  });

  group('verificar_acesso', () {
    test('aparelho_id deste aparelho vem do verificar_acesso', () {
      final info = InfoAcesso.fromMap({'autenticado': true, 'perfil_encontrado': true, 'aparelho_registrado': true, 'aparelho_id': 'ap-9'});
      expect(info.aparelhoId, 'ap-9');
      expect(InfoAcesso.fromMap(info.toMap()).aparelhoId, 'ap-9');
      expect(InfoAcesso.fromMap({'autenticado': true, 'aparelho_id': null}).aparelhoId, isNull);
    });

    test('"Desconectar" só aparece quando cada aparelho traz o id', () {
      InfoAcesso com(List<Map<String, dynamic>> l) => InfoAcesso.fromMap({'autenticado': true, 'aparelhos': l});
      expect(RegraAparelho.remocaoDisponivel(com([{'id': 'a', 'nome': 'X'}, {'id': 'b', 'nome': 'Y'}])), isTrue);
      expect(RegraAparelho.remocaoDisponivel(com([{'id': 'a', 'nome': 'X'}, {'nome': 'Y'}])), isFalse);
      expect(RegraAparelho.remocaoDisponivel(com([])), isFalse);
      expect(RegraAparelho.remocaoDisponivel(null), isFalse);
    });
  });
}
