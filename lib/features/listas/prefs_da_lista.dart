import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/texto.dart';
import '../../data/iptv/modelos.dart';
import '../../data/local/catalogo_repository.dart';

/// Preferências que dependem da lista (APP-10): as categorias bloqueadas e as
/// escolhas de filmes e séries acompanham a troca de lista.
class PrefsDaLista {
  PrefsDaLista(this._p, this._repo);
  final SharedPreferences _p;
  final CatalogoRepository _repo;

  static String _bloqueadas(String id) => 'parental.bloqueadas.$id';
  static String _nomesBloqueados(String id) => 'parental.nomes.$id';
  static String _fonte(String id) => 'lista.fonte_mudou.$id';
  static String _vod(String id) => 'vod.$id.';

  /// Marca que a lista passou a ter outro conteúdo no mesmo id. A marca só sai
  /// quando o catálogo novo é gravado, mesmo que o app feche no meio.
  Future<void> marcarFonteMudou(String id) => _p.setString(_fonte(id), '${DateTime.now().microsecondsSinceEpoch}');
  String? fonteMudou(String id) => _p.getString(_fonte(id));
  Future<void> limparFonteMudou(String id, String? marca) async {
    if (marca != null && _p.getString(_fonte(id)) == marca) await _p.remove(_fonte(id));
  }

  /// Antes de o catálogo antigo sair: guarda o nome das categorias bloqueadas e
  /// tira o que estava preso ao id das séries antigas. Com [saiu], a lista não
  /// está mais no aparelho e os ids bloqueados também saem.
  Future<void> guardarAntesDaTroca(String id, {bool saiu = false}) async {
    final marcadas = _p.getStringList(_bloqueadas(id)) ?? const [];
    if (marcadas.isNotEmpty) {
      final nomes = {...?_p.getStringList(_nomesBloqueados(id))};
      for (final tipo in TipoConteudo.values) {
        for (final c in await _repo.categorias(id, tipo)) {
          if (marcadas.contains('${tipo.codigo}:${c.extId}')) nomes.add('${tipo.codigo}:${normalizar(c.nome)}');
        }
      }
      if (nomes.isNotEmpty) await _p.setStringList(_nomesBloqueados(id), nomes.toList());
    }
    if (saiu) await _p.remove(_bloqueadas(id));
    for (final k in _p.getKeys().toList()) {
      if (k.startsWith('${_vod(id)}faixas.') || k == '${_vod(id)}seriesSemPuloAuto') await _p.remove(k);
    }
  }

  /// Depois do catálogo novo: bloqueia de novo as categorias de mesmo nome. As
  /// que não existem na lista nova ficam guardadas. Com [trocou], os ids antigos
  /// não valem mais. `true` se algo mudou.
  Future<bool> religarBloqueadas(String id, {required bool trocou}) async {
    final nomes = _p.getStringList(_nomesBloqueados(id));
    if (nomes == null || nomes.isEmpty) return false;
    final marcadas = <String>{if (!trocou) ...?_p.getStringList(_bloqueadas(id))};
    final faltam = {...nomes};
    for (final tipo in TipoConteudo.values) {
      for (final c in await _repo.categorias(id, tipo)) {
        final nome = '${tipo.codigo}:${normalizar(c.nome)}';
        if (!nomes.contains(nome)) continue;
        marcadas.add('${tipo.codigo}:${c.extId}');
        faltam.remove(nome);
      }
    }
    await _p.setStringList(_bloqueadas(id), marcadas.toList());
    faltam.isEmpty ? await _p.remove(_nomesBloqueados(id)) : await _p.setStringList(_nomesBloqueados(id), faltam.toList());
    return true;
  }

  /// A lista ganhou outro id com o mesmo conteúdo.
  Future<void> mover(String de, String para) async {
    for (final k in _p.getKeys().toList()) {
      final String novo;
      if (k.startsWith(_vod(de))) {
        novo = '${_vod(para)}${k.substring(_vod(de).length)}';
      } else if (k == _bloqueadas(de)) {
        novo = _bloqueadas(para);
      } else if (k == _nomesBloqueados(de)) {
        novo = _nomesBloqueados(para);
      } else if (k == _fonte(de)) {
        novo = _fonte(para);
      } else {
        continue;
      }
      switch (_p.get(k)) {
        case final bool v:
          await _p.setBool(novo, v);
        case final int v:
          await _p.setInt(novo, v);
        case final String v:
          await _p.setString(novo, v);
        case final List<Object?> v:
          await _p.setStringList(novo, v.cast<String>());
      }
      await _p.remove(k);
    }
  }
}
