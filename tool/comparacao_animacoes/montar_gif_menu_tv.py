"""Monta o GIF do PROMPT L (menu lateral da TV com o controle) a partir dos
quadros de `test/comparacao/menu_lateral_tv_test.dart`.

Uso: python tool/comparacao_animacoes/montar_gif_menu_tv.py
"""
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
PASTA = RAIZ / 'docs' / 'comparacao' / 'menu_lateral_tv'
quadros = sorted((PASTA / 'quadros').glob('*.png'))
if not quadros:
    raise SystemExit('Sem quadros: rode antes o teste com --run-skipped --tags comparacao --update-goldens.')
imgs = [Image.open(q).convert('RGB').resize((960, 540), Image.LANCZOS) for q in quadros]
saida = PASTA / 'inicio-menu-filmes-volta.gif'
imgs[0].save(saida, save_all=True, append_images=imgs[1:], duration=900, loop=0, optimize=True)
print(f'{saida} ({len(imgs)} quadros)')
