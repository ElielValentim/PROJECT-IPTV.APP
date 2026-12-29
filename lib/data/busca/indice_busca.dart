import 'dart:typed_data';

/// Busca por nome tolerante a escrita e a erros de digitação (APP-18).
/// Dart puro, sem Flutter: roda dentro do isolate do `MotorBusca`.

/// Separadores do texto que vem do banco (nunca aparecem em nomes).
const separadorCampo = '\u001f';
const separadorItem = '\u001e';

const _troca = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a', 'æ': 'ae',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ę': 'e', 'ě': 'e', 'ė': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'ı': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'ő': 'o', 'œ': 'oe',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u',
  'ç': 'c', 'ć': 'c', 'č': 'c', 'ñ': 'n', 'ń': 'n', 'ň': 'n', 'ý': 'y', 'ÿ': 'y',
  'š': 's', 'ś': 's', 'ş': 's', 'ș': 's', 'ß': 'ss', 'ž': 'z', 'ź': 'z', 'ż': 'z',
  'ł': 'l', 'ř': 'r', 'ğ': 'g', 'ť': 't', 'ț': 't', 'ď': 'd', 'đ': 'd',
};
final _trocaCodigo = {for (final e in _troca.entries) e.key.codeUnitAt(0): e.value};
final _letra = RegExp(r'[\p{L}\p{M}\p{N}]', unicode: true);
final _outras = <int, bool>{};

bool _digito(int c) => c >= 48 && c <= 57;

/// Acento solto (texto "decomposto") ou caractere invisível: some sem separar a palavra.
bool _invisivel(int c) => (c >= 0x300 && c <= 0x36f) || c == 0xad || (c >= 0x200b && c <= 0x200f) || (c >= 0xfe00 && c <= 0xfe0f);

/// Palavras de comparação: minúsculas, sem acento, cedilha, hífen nem pontuação.
/// Letras e números se separam ("ESPN2" = "ESPN 2").
List<String> palavrasBusca(String s) {
  final r = <String>[];
  final b = StringBuffer();
  var numero = false;
  void fechar() {
    if (b.isEmpty) return;
    r.add(b.toString());
    b.clear();
  }

  for (final c in s.toLowerCase().runes) {
    if (_digito(c)) {
      if (!numero) fechar();
      numero = true;
      b.writeCharCode(c);
      continue;
    }
    if (_invisivel(c)) continue;
    final ascii = c >= 97 && c <= 122;
    final troca = ascii || c < 128 ? null : _trocaCodigo[c];
    if (ascii || troca != null || (c > 127 && (_outras[c] ??= _letra.hasMatch(String.fromCharCode(c))))) {
      if (numero) fechar();
      numero = false;
      troca == null ? b.writeCharCode(c) : b.write(troca);
    } else {
      fechar();
    }
  }
  fechar();
  return r;
}

/// Erros aceitos por palavra: até 4 letras, nenhum; de 5 a 8, um; 9 ou mais, dois.
int errosAceitos(int letras) => letras < 5 ? 0 : (letras < 9 ? 1 : 2);

/// Letras a–z presentes, para descartar palavras muito diferentes sem comparar.
int _mascara(String s) {
  var m = 0;
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i) - 97;
    if (c >= 0 && c < 26) m |= 1 << c;
  }
  return m;
}

int _bits(int m) {
  var n = 0;
  while (m != 0) {
    m &= m - 1;
    n++;
  }
  return n;
}

/// Letra trocada, faltando, sobrando ou invertida com a vizinha (cada uma = 1 erro).
/// Passou de [max]: devolve `max + 1`. Com [prefixo], [b] pode continuar depois de [a].
int distanciaDigitacao(String a, String b, int max, {bool prefixo = false}) {
  final m = a.length, n = prefixo && b.length > a.length + max ? a.length + max : b.length;
  if ((m - n) > max || (!prefixo && (n - m) > max)) return max + 1;
  var antes2 = List<int>.filled(n + 1, 0);
  var antes = List<int>.generate(n + 1, (j) => j);
  var atual = List<int>.filled(n + 1, 0);
  for (var i = 1; i <= m; i++) {
    atual[0] = i;
    var menor = i;
    final ca = a.codeUnitAt(i - 1);
    for (var j = 1; j <= n; j++) {
      final cb = b.codeUnitAt(j - 1);
      var v = antes[j - 1] + (ca == cb ? 0 : 1);
      if (antes[j] + 1 < v) v = antes[j] + 1;
      if (atual[j - 1] + 1 < v) v = atual[j - 1] + 1;
      if (i > 1 && j > 1 && ca == b.codeUnitAt(j - 2) && a.codeUnitAt(i - 2) == cb && antes2[j - 2] + 1 < v) v = antes2[j - 2] + 1;
      atual[j] = v;
      if (v < menor) menor = v;
    }
    if (menor > max) return max + 1;
    final t = antes2;
    antes2 = antes;
    antes = atual;
    atual = t;
  }
  var r = antes[n];
  if (prefixo) {
    for (final v in antes) {
      if (v < r) r = v;
    }
  }
  return r > max ? max + 1 : r;
}

class ConsultaBusca {
  const ConsultaBusca(this.texto, {required this.tipos, this.ocultas = const {}, this.categorias, this.limite = 40, this.sugestoes = 6});

  final String texto;

  /// Tipos procurados (0 canal, 1 filme, 2 série), conforme a aba.
  final Set<int> tipos;

  /// Categorias bloqueadas por tipo: nada delas aparece, nem nas sugestões.
  final Map<int, Set<String>> ocultas;

  /// Filtro ativo: só estas categorias, por tipo. Com o texto vazio, devolve tudo
  /// o que há nelas, sem [limite].
  final Map<int, Set<String>>? categorias;
  final int limite;
  final int sugestoes;
}

class RespostaBusca {
  const RespostaBusca({this.ids = const {}, this.exatos = const {}, this.sugestoes = const [], this.quisDizer});

  /// Tipo → ids, do melhor para o pior.
  final Map<int, List<String>> ids;

  /// Tipos com pelo menos um resultado sem erro de digitação.
  final Set<int> exatos;
  final List<String> sugestoes;

  /// Nome mais parecido, quando nada bate sem erro.
  final String? quisDizer;
}

// Classes, da melhor para a pior.
const _igual = 0, _comeca = 1, _contem = 2, _dentro = 3, _parecido = 4;
const _nada = 255;

class IndiceBusca {
  final _numeroDaPalavra = <String, int>{};
  final _palavras = <String>[];
  final _mascaras = <int>[];
  final _numeroDaCategoria = <String, int>{};
  final _categorias = <String>[];

  final _brutos = <({int tipo, int ordem, String id, int cat, String nome, int ano, String junto, List<int> palavras})>[];

  // Prontos para a consulta, na ordem tipo + ordem da lista.
  late Uint8List _tipo;
  late Int32List _cat;
  late Int32List _ano;
  late Int32List _inicio;
  late Int32List _flat;
  late List<String> _id;
  late List<String> _nome;
  late List<String> _junto;

  int get total => _id.length;

  /// Parte da lista no formato `ordem␟id␟categoria␟nome␟ano` (ano opcional), itens separados por ␞.
  void acrescentar(int tipo, String texto) {
    for (final linha in texto.split(separadorItem)) {
      final c = linha.split(separadorCampo);
      if (c.length < 4) continue;
      final ps = palavrasBusca(c[3]);
      if (ps.isEmpty) continue;
      _brutos.add((
        tipo: tipo,
        ordem: int.tryParse(c[0]) ?? 0,
        id: c[1],
        cat: _numeroDaCategoria.putIfAbsent(c[2], () {
          _categorias.add(c[2]);
          return _categorias.length - 1;
        }),
        nome: c[3],
        ano: c.length > 4 ? int.tryParse(c[4]) ?? 0 : 0,
        junto: ps.join(),
        palavras: [
          for (final p in ps)
            _numeroDaPalavra.putIfAbsent(p, () {
              _palavras.add(p);
              _mascaras.add(_mascara(p));
              return _palavras.length - 1;
            }),
        ],
      ));
    }
  }

  void fechar() {
    final n = _brutos.length;
    final ordem = List<int>.generate(n, (i) => i)
      ..sort((a, b) {
        final x = _brutos[a], y = _brutos[b];
        if (x.tipo != y.tipo) return x.tipo - y.tipo;
        return x.ordem != y.ordem ? x.ordem - y.ordem : a - b;
      });
    _tipo = Uint8List(n);
    _cat = Int32List(n);
    _ano = Int32List(n);
    _inicio = Int32List(n + 1);
    _flat = Int32List(_brutos.fold(0, (s, x) => s + x.palavras.length));
    _id = List.filled(n, '');
    _nome = List.filled(n, '');
    _junto = List.filled(n, '');
    var k = 0;
    for (var i = 0; i < n; i++) {
      final x = _brutos[ordem[i]];
      _tipo[i] = x.tipo;
      _cat[i] = x.cat;
      _ano[i] = x.ano;
      _id[i] = x.id;
      _nome[i] = x.nome;
      _junto[i] = x.junto;
      _inicio[i] = k;
      for (final p in x.palavras) {
        _flat[k++] = p;
      }
    }
    _inicio[n] = k;
    _brutos.clear();
    _numeroDaPalavra.clear();
    _numeroDaCategoria.clear();
  }

  /// Executa a consulta. [ceder] é chamado de tempos em tempos e devolve `false`
  /// quando chegou uma busca mais nova: aí esta para e devolve `null`.
  Future<RespostaBusca?> consultar(ConsultaBusca c, {Future<bool> Function()? ceder}) async {
    final q = palavrasBusca(c.texto).take(12).toList();
    if (q.isEmpty && (c.categorias == null || c.texto.trim().isNotEmpty)) return const RespostaBusca();

    List<Set<int>> numeradas(Map<int, Set<String>> m) => [
      for (var t = 0; t < 3; t++) {for (var k = 0; k < _categorias.length; k++) if (m[t]?.contains(_categorias[k]) ?? false) k},
    ];
    final ocultas = numeradas(c.ocultas);
    final doFiltro = c.categorias == null ? null : numeradas(c.categorias!);
    bool vale(int i) =>
        c.tipos.contains(_tipo[i]) && !ocultas[_tipo[i]].contains(_cat[i]) && (doFiltro == null || doFiltro[_tipo[i]].contains(_cat[i]));

    if (q.isEmpty) {
      final tudo = <int, List<int>>{};
      for (var i = 0; i < total; i++) {
        if (i & 4095 == 4095 && ceder != null && !await ceder()) return null;
        if (vale(i)) (tudo[_tipo[i]] ??= []).add(i);
      }
      return RespostaBusca(
        ids: {for (final e in tudo.entries) e.key: [for (final i in _semRepetir(e.value)) _id[i]]},
        exatos: tudo.keys.toSet(),
      );
    }
    final junto = q.join();
    final numeros = [for (final p in q) _digito(p.codeUnitAt(0))];

    // 1) Cada palavra digitada contra cada palavra distinta da lista.
    final niveis = <Uint8List>[];
    for (var i = 0; i < q.length; i++) {
      niveis.add(await _nivelar(q[i], numeros[i], i == q.length - 1, ceder) ?? Uint8List(0));
      if (niveis.last.isEmpty && _palavras.isNotEmpty) return null;
    }

    // 2) Itens. A nota junta classe, erros e desempate num número só, que ordena rápido.
    final porTipo = <int, List<int>>{for (final t in c.tipos) t: []};
    final gerais = <int>[];
    final exatos = <int>{};
    void achou(int i, int classe, int erros) {
      if (classe < _parecido) exatos.add(_tipo[i]);
      final base = classe * 16 + erros;
      final tam = _inicio[i + 1] - _inicio[i];
      porTipo[_tipo[i]]!.add(base * 0x1000000 + i);
      gerais.add((base * 64 + (tam > 63 ? 63 : tam)) * 0x1000000 + i);
    }

    for (var i = 0; i < total; i++) {
      if (i & 4095 == 4095 && ceder != null && !await ceder()) return null;
      if (!vale(i)) continue;
      final (classe, erros) = _avaliar(i, q, junto, numeros, niveis);
      if (classe >= 0) achou(i, classe, erros);
    }

    // 3) Nada sem erro: tenta também palavra junta/separada com erro ("homemaranpa").
    if (exatos.isEmpty && junto.length >= 8 && q.length <= 3) {
      final jaTem = {for (final g in gerais) g & 0xffffff};
      final max = junto.length < 11 ? 1 : 2;
      final m = _mascara(junto);
      for (var i = 0; i < total; i++) {
        if (i & 4095 == 4095 && ceder != null && !await ceder()) return null;
        if (jaTem.contains(i) || !vale(i)) continue;
        final e = _juntoParecido(i, q, junto, numeros, niveis, max, m);
        if (e != null) achou(i, _parecido, e);
      }
    }

    Iterable<int> ordenados(List<int> notas) {
      final l = (notas..sort()).map((n) => n & 0xffffff);
      return doFiltro == null ? l : _semRepetir(l);
    }

    gerais.sort();
    final vistos = <String>{junto};
    final sugestoes = <String>[];
    for (final g in gerais) {
      if (sugestoes.length >= c.sugestoes) break;
      final i = g & 0xffffff;
      if (vistos.add(_chaveSugestao(i))) sugestoes.add(_nome[i]);
    }
    return RespostaBusca(
      ids: {
        for (final e in porTipo.entries)
          if (e.value.isNotEmpty) e.key: [for (final i in ordenados(e.value).take(c.limite)) _id[i]],
      },
      exatos: exatos,
      sugestoes: sugestoes,
      quisDizer: exatos.isEmpty && gerais.isNotEmpty ? _nome[gerais.first & 0xffffff] : null,
    );
  }

  /// O mesmo título em outra categoria do filtro aparece uma vez só. Anos
  /// diferentes são obras diferentes.
  Iterable<int> _semRepetir(Iterable<int> itens) sync* {
    final vistos = <String, int>{};
    for (final i in itens) {
      final j = vistos.putIfAbsent(_junto[i], () => i);
      if (j != i && _cat[j] != _cat[i] && (_ano[j] == 0 || _ano[i] == 0 || _ano[j] == _ano[i])) continue;
      yield i;
    }
  }

  Future<Uint8List?> _nivelar(String p, bool numero, bool ultima, Future<bool> Function()? ceder) async {
    final r = Uint8List(_palavras.length)..fillRange(0, _palavras.length, _nada);
    final max = numero ? 0 : errosAceitos(p.length);
    final m = _mascara(p);
    for (var i = 0; i < _palavras.length; i++) {
      if (i & 8191 == 8191 && ceder != null && !await ceder()) return null;
      final w = _palavras[i];
      if (w == p) {
        r[i] = 0;
        continue;
      }
      if (numero || _digito(w.codeUnitAt(0))) continue; // número só vale igual
      if (w.length > p.length) {
        if (ultima && w.startsWith(p)) {
          r[i] = 1;
          continue;
        }
        if (p.length >= 4 && w.contains(p)) {
          r[i] = 2;
          continue;
        }
      }
      if (max == 0) continue;
      final mw = _mascaras[i];
      if (_bits(m & ~mw) > max) continue;
      if ((w.length - p.length).abs() <= max && _bits(mw & ~m) <= max) {
        final d = distanciaDigitacao(p, w, max);
        if (d <= max) {
          r[i] = 10 + d;
          continue;
        }
      }
      // Palavra ainda incompleta e já com erro ("aranpa" até "aranhas").
      if (ultima && p.length >= 6 && w.length > p.length) {
        final d = distanciaDigitacao(p, w, max, prefixo: true);
        if (d <= max) r[i] = 10 + d;
      }
    }
    return r;
  }

  (int, int) _avaliar(int i, List<String> q, String junto, List<bool> numeros, List<Uint8List> niveis) {
    var pior = 0, erros = 0;
    for (var k = 0; k < q.length; k++) {
      final nv = niveis[k];
      var melhor = _nada;
      for (var j = _inicio[i]; j < _inicio[i + 1]; j++) {
        final v = nv[_flat[j]];
        if (v < melhor) melhor = v;
      }
      if (melhor == _nada) {
        if (numeros[k]) return (-1, 0); // "Rocky 2" nunca vira "Rocky 3"
        pior = _nada;
      } else if (pior != _nada) {
        if (melhor > 10) erros += melhor - 10;
        if (melhor > pior) pior = melhor;
      }
    }
    // Um nome inteiro sem separar ("homemaranha" = "Homem-Aranha").
    if (pior != 0 || _junto[i].startsWith(junto)) {
      final pos = _posicaoJunto(i, junto);
      if (pos == 0) return (_junto[i].length == junto.length ? _igual : _comeca, 0);
      if (pos > 0) return (_contem, 0);
    }
    if (pior == _nada) return (-1, 0);
    return pior <= 1 ? (_contem, 0) : (pior == 2 ? (_dentro, 0) : (_parecido, erros));
  }

  /// Onde o texto junto aparece no nome, sempre no começo de uma palavra, ou -1.
  int _posicaoJunto(int i, String junto) {
    final nome = _junto[i];
    if (!nome.contains(junto)) return -1;
    var de = 0;
    for (var j = _inicio[i]; j < _inicio[i + 1]; j++) {
      if (nome.startsWith(junto, de)) {
        final fim = de + junto.length;
        var borda = de, palavras = 0;
        for (var k = j; borda < fim; k++) {
          borda += _palavras[_flat[k]].length;
          palavras++;
        }
        // Termina no meio de uma palavra: não corta número ("Rocky 2" ≠ "Rocky 20")
        // nem forma sigla com pedaços de palavras diferentes ("SBT" ≠ "S Bteam").
        if (borda == fim || (!_digito(nome.codeUnitAt(fim)) && (palavras == 1 || junto.length >= 5))) return de;
      }
      de += _palavras[_flat[j]].length;
    }
    return -1;
  }

  /// Erro de digitação somado a palavra junta ou separada de outro jeito.
  int? _juntoParecido(int i, List<String> q, String junto, List<bool> numeros, List<Uint8List> niveis, int max, int mascara) {
    final a = _inicio[i], b = _inicio[i + 1];
    for (var k = 0; k < q.length; k++) {
      if (!numeros[k]) continue;
      var tem = false;
      for (var j = a; j < b && !tem; j++) {
        tem = niveis[k][_flat[j]] == 0;
      }
      if (!tem) return null;
    }
    int? melhor;
    for (var j = a; j < b; j++) {
      var tam = 0, m = 0;
      for (var k = j; k < b && k < j + 4; k++) {
        tam += _palavras[_flat[k]].length;
        m |= _mascaras[_flat[k]];
        if (tam > junto.length + max) break;
        // Várias palavras contra várias palavras já foi visto palavra por palavra.
        if ((k == j) == (q.length == 1)) continue;
        if (tam < junto.length - max || _bits(mascara & ~m) > max || _bits(m & ~mascara) > max) continue;
        final d = distanciaDigitacao(junto, [for (var x = j; x <= k; x++) _palavras[_flat[x]]].join(), max);
        if (d <= max && (melhor == null || d < melhor)) melhor = d;
      }
    }
    return melhor;
  }

  static const _qualidade = {'fhd', 'uhd', 'hd', 'sd', 'hevc', 'dublado', 'legendado', 'dual'};

  /// Mesmo título em outra qualidade conta como repetido nas sugestões.
  String _chaveSugestao(int i) {
    final ps = [for (var j = _inicio[i]; j < _inicio[i + 1]; j++) _palavras[_flat[j]]];
    final r = <String>[];
    for (var k = 0; k < ps.length; k++) {
      final seguinte = k + 1 < ps.length ? ps[k + 1] : '';
      if (ps[k] == '4' && seguinte == 'k' || ps[k] == 'h' && (seguinte == '264' || seguinte == '265')) {
        k++;
      } else if (!_qualidade.contains(ps[k])) {
        r.add(ps[k]);
      }
    }
    return r.isEmpty ? ps.join() : r.join();
  }
}
