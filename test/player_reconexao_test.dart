import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/features/player/diagnostico_player.dart';
import 'package:vnexus_tv/features/player/regra_reconexao.dart';

void main() {
  group('Log do player sem credenciais', () {
    test('URL de filme Xtream fica só com tipo e ID', () {
      expect(mascararUrl('http://srv.exemplo:8080/movie/joao/s3nh4/12345.mkv'), 'http://***/movie/***/***/12345.mkv');
      expect(mascararUrl('https://srv.exemplo/series/a/b/987.mp4'), 'https://***/series/***/***/987.mp4');
    });

    test('destino de redirecionamento com token não vaza', () {
      final m = mascararUrl('http://cdn.exemplo:2095/abc/def/token-secreto-xyz?expira=99&sig=zz');
      expect(m, 'http://***/***');
      expect(m, isNot(contains('token')));
      expect(m, isNot(contains('sig')));
    });

    test('mensagens do mpv têm as URLs mascaradas', () {
      final t = mascararTexto('Failed to open http://srv.exemplo/movie/joao/s3nh4/12345.mp4. HTTP error 404');
      expect(t, 'Failed to open http://***/movie/***/***/12345.mp4. HTTP error 404');
      expect(t, isNot(contains('joao')));
      expect(t, isNot(contains('s3nh4')));
      expect(t, isNot(contains('srv.exemplo')));
    });
  });

  group('Reconexão', () {
    test('filme tenta no máximo 2 vezes; ao vivo, 5', () {
      expect(RegraReconexao.maxTentativas(aoVivo: false), 2);
      expect(RegraReconexao.maxTentativas(aoVivo: true), 5);
    });

    test('a posição emitida na reabertura não conta como recuperado (antes: reconexão sem fim)', () {
      const reaberto = Duration(minutes: 42, seconds: 10);
      // O player emite a posição de início antes de tocar qualquer quadro.
      expect(RegraReconexao.recuperou(posicao: reaberto, reabertoEm: reaberto), isFalse);
      expect(RegraReconexao.recuperou(posicao: reaberto + const Duration(seconds: 1), reabertoEm: reaberto), isFalse);
      expect(RegraReconexao.recuperou(posicao: reaberto + const Duration(seconds: 3), reabertoEm: reaberto), isTrue);
    });
  });
}
