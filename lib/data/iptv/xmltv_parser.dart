import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:xml/xml_events.dart';

import '../../core/utils/texto.dart';
import 'modelos.dart';

class ResultadoXmltv {
  const ResultadoXmltv({required this.programas, required this.canaisPorNome});

  final List<ProgramaEpg> programas;

  /// Nome normalizado (display-name) → id do canal no guia.
  /// Usado para ligar canais que não têm tvg-id.
  final Map<String, String> canaisPorNome;
}

/// Leitor XMLTV em streaming. Guarda só a janela de tempo pedida.
class XmltvParser {
  XmltvParser({
    required this.inicioJanela,
    required this.fimJanela,
    this.ajusteHoras = 0,
  });

  final DateTime inicioJanela;
  final DateTime fimJanela;

  /// Ajuste de fuso configurado pelo usuário (−12 a +12).
  final int ajusteHoras;

  final _programas = <ProgramaEpg>[];
  final _canaisPorNome = <String, String>{};

  // Estado do elemento atual
  String? _elemento; // channel | programme
  String? _subElemento; // display-name | title | desc
  String? _canalAtual;
  DateTime? _ini;
  DateTime? _fim;
  final _titulo = StringBuffer();
  final _desc = StringBuffer();
  final _nomeCanal = StringBuffer();

  /// Converte "20240115183000 -0300" para UTC (+ ajuste do usuário).
  DateTime? lerData(String? s) {
    if (s == null) return null;
    final t = s.trim();
    if (t.length < 12) return null;
    final ano = int.tryParse(t.substring(0, 4));
    final mes = int.tryParse(t.substring(4, 6));
    final dia = int.tryParse(t.substring(6, 8));
    final hora = int.tryParse(t.substring(8, 10));
    final min = int.tryParse(t.substring(10, 12));
    final seg = t.length >= 14 ? int.tryParse(t.substring(12, 14)) ?? 0 : 0;
    if (ano == null || mes == null || dia == null || hora == null || min == null) {
      return null;
    }
    var d = DateTime.utc(ano, mes, dia, hora, min, seg);
    final m = RegExp(r'([+-])(\d{2}):?(\d{2})\s*$').firstMatch(t.substring(12));
    if (m != null) {
      final sinal = m.group(1) == '-' ? -1 : 1;
      final off = Duration(hours: int.parse(m.group(2)!), minutes: int.parse(m.group(3)!));
      d = sinal > 0 ? d.subtract(off) : d.add(off);
    }
    return d.add(Duration(hours: ajusteHoras));
  }

  void evento(XmlEvent e) {
    if (e is XmlStartElementEvent) {
      switch (e.name) {
        case 'channel':
          _elemento = 'channel';
          _canalAtual = _attr(e, 'id');
          _nomeCanal.clear();
        case 'programme':
          _elemento = 'programme';
          _canalAtual = _attr(e, 'channel');
          _ini = lerData(_attr(e, 'start'));
          _fim = lerData(_attr(e, 'stop'));
          _titulo.clear();
          _desc.clear();
        case 'display-name':
          if (_elemento == 'channel' && _nomeCanal.isEmpty) _subElemento = 'display-name';
        case 'title':
          if (_elemento == 'programme' && _titulo.isEmpty) _subElemento = 'title';
        case 'desc':
          if (_elemento == 'programme' && _desc.isEmpty) _subElemento = 'desc';
      }
      if (e.isSelfClosing) _fechar(e.name);
    } else if (e is XmlTextEvent || e is XmlCDATAEvent) {
      final texto = e is XmlTextEvent ? e.value : (e as XmlCDATAEvent).value;
      switch (_subElemento) {
        case 'display-name':
          _nomeCanal.write(texto);
        case 'title':
          _titulo.write(texto);
        case 'desc':
          _desc.write(texto);
      }
    } else if (e is XmlEndElementEvent) {
      _fechar(e.name);
    }
  }

  void _fechar(String nome) {
    switch (nome) {
      case 'display-name':
      case 'title':
      case 'desc':
        _subElemento = null;
      case 'channel':
        final id = _canalAtual;
        final n = normalizar(_nomeCanal.toString());
        if (id != null && n.isNotEmpty) _canaisPorNome.putIfAbsent(n, () => id.toLowerCase());
        _elemento = null;
      case 'programme':
        final id = _canalAtual;
        final ini = _ini;
        final fim = _fim;
        if (id != null &&
            ini != null &&
            fim != null &&
            fim.isAfter(inicioJanela) &&
            ini.isBefore(fimJanela)) {
          final titulo = _titulo.toString().trim();
          final desc = _desc.toString().trim();
          _programas.add(
            ProgramaEpg(
              canalId: id.toLowerCase(),
              inicio: ini,
              fim: fim,
              titulo: titulo.isEmpty ? 'Sem título' : titulo,
              descricao: desc.isEmpty ? null : desc,
            ),
          );
        }
        _elemento = null;
    }
  }

  static String? _attr(XmlStartElementEvent e, String nome) {
    for (final a in e.attributes) {
      if (a.name == nome) return a.value;
    }
    return null;
  }

  ResultadoXmltv resultado() =>
      ResultadoXmltv(programas: _programas, canaisPorNome: _canaisPorNome);

  // ---------------------------------------------------------------------
  // Entradas
  // ---------------------------------------------------------------------

  Future<ResultadoXmltv> lerFluxo(Stream<List<int>> bytes) async {
    final eventos = bytes
        .transform(const Utf8Decoder(allowMalformed: true))
        .toXmlEvents()
        .flatten();
    await for (final e in eventos) {
      evento(e);
    }
    return resultado();
  }

  /// Lê do arquivo, descompactando `.gz` em fluxo quando necessário.
  static Future<ResultadoXmltv> lerArquivo(
    String caminho, {
    required DateTime inicioJanela,
    required DateTime fimJanela,
    int ajusteHoras = 0,
  }) async {
    final f = File(caminho);
    final cabecalho = await f.openRead(0, 2).fold<List<int>>([], (a, b) => a..addAll(b));
    final gz = cabecalho.length == 2 && cabecalho[0] == 0x1f && cabecalho[1] == 0x8b;
    Stream<List<int>> fluxo = f.openRead();
    if (gz) fluxo = fluxo.transform(gzip.decoder);
    return XmltvParser(
      inicioJanela: inicioJanela,
      fimJanela: fimJanela,
      ajusteHoras: ajusteHoras,
    ).lerFluxo(fluxo);
  }

  /// Lê bytes em memória (com ou sem gzip). Usado nos testes.
  static Future<ResultadoXmltv> lerBytes(
    List<int> bytes, {
    required DateTime inicioJanela,
    required DateTime fimJanela,
    int ajusteHoras = 0,
  }) {
    var dados = bytes;
    if (dados.length > 2 && dados[0] == 0x1f && dados[1] == 0x8b) {
      dados = const GZipDecoder().decodeBytes(dados);
    }
    return XmltvParser(
      inicioJanela: inicioJanela,
      fimJanela: fimJanela,
      ajusteHoras: ajusteHoras,
    ).lerFluxo(Stream.value(dados));
  }
}
