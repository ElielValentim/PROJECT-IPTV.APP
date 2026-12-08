# Monta os GIFs lado a lado (esquerda = protótipo, meio = app, direita =
# diferença) com o instante (ms e %) e os valores medidos escritos em cada quadro.
# A diferença (|protótipo − app| na mesma região, ampliada 3×) também sai em
# quadros/diff/<item>/NN.png, com a nota de cada quadro em diff.json: os quadros
# com nota alta devem ser OLHADOS (regra da conferência visual, prompt C).
# Uso: python montar_gifs.py [item ...]
# Entrada: docs/comparacao/animacoes/quadros/{prototipo,app}/<item>/NN.png + valores.json
# Saída:   docs/comparacao/animacoes/<item>.gif e resumo.json
import json
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
BASE = os.path.join(RAIZ, 'docs', 'comparacao', 'animacoes')
Q = os.path.join(BASE, 'quadros')
ALT_MAX = 420
LARG_MAX = 620
FAIXA = 46


def fonte(tam):
    for nome in ('consola.ttf', 'arial.ttf', 'DejaVuSans.ttf'):
        try:
            return ImageFont.truetype(nome, tam)
        except OSError:
            pass
    return ImageFont.load_default()


F = fonte(13)
FT = fonte(15)


def valores(lado, item):
    p = os.path.join(Q, lado, item, 'valores.json')
    if not os.path.exists(p):
        return None
    return json.load(open(p, encoding='utf-8'))


def resumo_valor(v):
    if not v:
        return ''
    partes = []
    for k, x in v.items():
        if k in ('k', 'ms', 'n', 'regiao'):
            continue
        s = str(x)
        if len(s) > 46:
            s = s[:43] + '…'
        partes.append(f'{k}: {s}')
    return '  '.join(partes)


def sobre_fundo(img):
    # Os quadros do app saem com fundo transparente: compõe sobre o `.app` (#08070f).
    if img.mode in ('RGBA', 'LA', 'P'):
        img = img.convert('RGBA')
        fundo = Image.new('RGBA', img.size, (8, 7, 15, 255))
        return Image.alpha_composite(fundo, img).convert('RGB')
    return img.convert('RGB')


def ajustar(img, alt):
    w, h = img.size
    esc = min(alt / h, LARG_MAX / w)
    return img.resize((max(1, round(w * esc)), max(1, round(h * esc))), Image.LANCZOS)


def diferenca(ia, ib):
    # Mesma região: o app é levado ao tamanho do quadro do protótipo.
    ib2 = ib.resize(ia.size, Image.LANCZOS)
    d = ImageChops.difference(ia, ib2)
    nota = sum(ImageStat.Stat(d).mean) / 3  # 0–255, média por pixel
    return d.point(lambda v: min(255, v * 3)), round(nota, 2)


def montar(item):
    dp = os.path.join(Q, 'prototipo', item)
    da = os.path.join(Q, 'app', item)
    if not (os.path.isdir(dp) and os.path.isdir(da)):
        print(item, 'sem quadros dos dois lados')
        return None
    vp, va = valores('prototipo', item), valores('app', item)
    dur = (vp or va or {}).get('dur', 0)
    quadros = []
    notas = {}
    pasta_diff = os.path.join(Q, 'diff', item)
    os.makedirs(pasta_diff, exist_ok=True)
    for k in range(11):
        nome = f'{k:02d}.png'
        a = os.path.join(dp, nome)
        b = os.path.join(da, nome)
        if not (os.path.exists(a) and os.path.exists(b)):
            continue
        ia = sobre_fundo(Image.open(a))
        ib = sobre_fundo(Image.open(b))
        # Mesma região do protótipo (o teste do app grava o retângulo do alvo + pad).
        if va and k < len(va['valores']) and va['valores'][k].get('regiao'):
            x, y, w, h = va['valores'][k]['regiao']
            ib = ib.crop((round(x), round(y), round(x + w), round(y + h)))
        idf, nota = diferenca(ia, ib)
        idf.save(os.path.join(pasta_diff, nome))
        notas[nome] = nota
        alt = min(ALT_MAX, max(ia.height, ib.height))
        ia, ib, idf = ajustar(ia, alt), ajustar(ib, alt), ajustar(idf, alt)
        alt = max(ia.height, ib.height, idf.height)
        larg = ia.width + ib.width + idf.width + 24
        tela = Image.new('RGB', (max(larg, 520), alt + FAIXA * 2), (12, 11, 20))
        d = ImageDraw.Draw(tela)
        ms = round(dur * k / 10)
        d.text((8, 6), f'{item}  ·  {ms} ms  ({k * 10}%)', font=FT, fill=(255, 255, 255))
        d.text((8, 26), 'protótipo', font=F, fill=(255, 120, 220))
        d.text((ia.width + 20, 26), 'app', font=F, fill=(120, 220, 255))
        xd = ia.width + ib.width + 24
        d.text((xd + 8, 26), f'diferença ({nota})', font=F, fill=(255, 230, 120))
        tela.paste(ia, (0, FAIXA))
        tela.paste(ib, (ia.width + 12, FAIXA))
        tela.paste(idf, (xd, FAIXA))
        y = FAIXA + alt + 4
        if vp and k < len(vp['valores']):
            d.text((8, y), 'P ' + resumo_valor(vp['valores'][k]), font=F, fill=(255, 170, 230))
        if va and k < len(va['valores']):
            d.text((8, y + 20), 'A ' + resumo_valor(va['valores'][k]), font=F, fill=(170, 230, 255))
        quadros.append(tela)
    json.dump(notas, open(os.path.join(pasta_diff, 'diff.json'), 'w', encoding='utf-8'), indent=1)
    if not quadros:
        return None
    larg = max(q.width for q in quadros)
    alt = max(q.height for q in quadros)
    norm = []
    for q in quadros:
        c = Image.new('RGB', (larg, alt), (12, 11, 20))
        c.paste(q, (0, 0))
        norm.append(c.convert('P', palette=Image.ADAPTIVE, colors=255))
    # Cada quadro 400 ms; o último fica 1,2 s.
    tempos = [400] * (len(norm) - 1) + [1200]
    saida = os.path.join(BASE, item + '.gif')
    norm[0].save(saida, save_all=True, append_images=norm[1:], duration=tempos, loop=0, optimize=True)
    return saida


def main():
    itens = sys.argv[1:] or sorted(os.listdir(os.path.join(Q, 'prototipo')))
    itens = [i for i in itens if i != 'diff']
    feitos = []
    for it in itens:
        s = montar(it)
        if s:
            feitos.append(it)
            n = json.load(open(os.path.join(Q, 'diff', it, 'diff.json'), encoding='utf-8'))
            pior = max(n, key=n.get) if n else '-'
            print('ok', it, 'maior diferença:', pior, n.get(pior))
    json.dump({'gifs': feitos}, open(os.path.join(BASE, 'resumo.json'), 'w', encoding='utf-8'), indent=1)


if __name__ == '__main__':
    main()
