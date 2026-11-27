import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/utils/texto.dart';

void main() {
  test('nome de categoria sem símbolos decorativos', () {
    expect(limparNomeCategoria('♦ Netflix ♦'), 'Netflix');
    expect(limparNomeCategoria('Ação ✔✔'), 'Ação');
    expect(limparNomeCategoria('|| FILMES 4K ||'), 'FILMES 4K');
    expect(limparNomeCategoria('★★ Lançamentos 2025 ★★'), 'Lançamentos 2025');
    expect(limparNomeCategoria('🎬 Cinema'), 'Cinema');
    expect(limparNomeCategoria('- Esportes -'), 'Esportes');
    expect(limparNomeCategoria('Infantil'), 'Infantil');
    expect(limparNomeCategoria('♦♦♦'), '♦♦♦'); // não fica vazio
  });
}
