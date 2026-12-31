#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Gera o icone do TechInfoCare (assets/TechInfoCare.ico e .svg).

Desenho: simbolo oficial 17B "Varredura Vital" (radar com pulso na cunha de
varredura), aprovado por Paulo em 30/12/2026, na versao para fundo escuro
(aneis #EAF2F8, destaque #2EC4B6) sobre o quadrado marinho #0B1F33 de cantos
arredondados. O quadrado e o que faz o icone ler tanto na barra de tarefas
clara quanto na escura; as versoes transparentes do simbolo ficam em
brand/logo/simbolo-*.svg.

Dependencias: nenhuma alem da biblioteca padrao do Python 3 (sem Pillow).
A rasterizacao e analitica (distancia as formas do SVG, com superamostragem),
o PNG e o ICO sao escritos pelo proprio script. Rodar de novo com o mesmo
Python reproduz o mesmo desenho; os bytes do PNG podem variar entre versoes
do zlib, o desenho nao.

Tamanhos do .ico: 16, 32, 48, 64, 128 e 256 px, todos em PNG dentro do ICO
(suportado desde o Windows Vista). O quadro de 16 px e simplificado para o
radar continuar legivel: sem o pulso fino e sem o anel interno, cunha mais
forte, anel externo e pontos mais grossos e simbolo um pouco maior.
Os demais quadros sao fieis ao simbolo.

Uso:
    python3 tools/New-TechInfoCareIcon.py
    python3 tools/New-TechInfoCareIcon.py --prova brand/prova-icone.png
"""

import argparse
import hashlib
import struct
import sys
import zlib
from math import sqrt
from pathlib import Path

# --- Geometria do simbolo 17B, no espaco de 64x64 do SVG aprovado -----------
CENTRO = (32.0, 32.0)
ANEL_EXTERNO_R = 25.0
ANEL_EXTERNO_LARGURA = 5.0
ANEL_INTERNO_R = 16.0
ANEL_INTERNO_LARGURA = 3.4
ANEL_INTERNO_ALFA = 0.55
CUNHA_R = 24.0            # setor de -45 graus (nordeste) ate 0 grau (leste)
CUNHA_ALFA = 0.30
PULSO = [(35.0, 25.0), (39.0, 25.0), (42.0, 18.0),
         (46.0, 30.0), (49.0, 25.0), (53.0, 25.0)]
PULSO_LARGURA = 4.0
PONTO_CENTRO_R = 4.6
PONTO_DETECTADO = (22.0, 42.0)
PONTO_DETECTADO_R = 3.6

# --- Cores (brand/cores.json) -------------------------------------------------
FUNDO = (0x0B, 0x1F, 0x33)        # marinho do quadrado do icone
ANEL = (0xEA, 0xF2, 0xF8)         # gelo, aneis sobre escuro
DESTAQUE = (0x2E, 0xC4, 0xB6)     # teal claro, cunha/pulso/pontos sobre escuro

QUADRADO_RAIO = 14.0              # canto arredondado, no espaco de 64
ESCALA = 0.86                     # simbolo dentro do quadrado (respiro)
ESCALA_16 = 0.92                  # no 16 px o simbolo cresce um pouco
TAMANHOS = (16, 32, 48, 64, 128, 256)


def _dist_segmento(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)
    t = 0.0 if t < 0.0 else (1.0 if t > 1.0 else t)
    ex, ey = px - (ax + t * dx), py - (ay + t * dy)
    return sqrt(ex * ex + ey * ey)


def _amostra(x, y, simplificado):
    """Cor RGBA (0..1) de um ponto no espaco de 64x64 do icone."""
    # Quadrado de cantos arredondados: fora dele, transparente.
    r = QUADRADO_RAIO
    qx = min(max(x, r), 64.0 - r)
    qy = min(max(y, r), 64.0 - r)
    if (x - qx) ** 2 + (y - qy) ** 2 > r * r:
        return (0.0, 0.0, 0.0, 0.0)

    escala = ESCALA_16 if simplificado else ESCALA
    desloc = 32.0 - 32.0 * escala
    sx = (x - desloc) / escala
    sy = (y - desloc) / escala
    dx, dy = sx - CENTRO[0], sy - CENTRO[1]
    d = sqrt(dx * dx + dy * dy)

    cr, cg, cb = (c / 255.0 for c in FUNDO)

    def mistura(cor, alfa):
        nonlocal cr, cg, cb
        cr += (cor[0] / 255.0 - cr) * alfa
        cg += (cor[1] / 255.0 - cg) * alfa
        cb += (cor[2] / 255.0 - cb) * alfa

    # Mesma ordem de pintura do SVG: anel externo, anel interno, cunha,
    # pulso, ponto central, ponto detectado.
    meia = (6.0 if simplificado else ANEL_EXTERNO_LARGURA) / 2.0
    if abs(d - ANEL_EXTERNO_R) <= meia:
        mistura(ANEL, 1.0)
    if not simplificado and abs(d - ANEL_INTERNO_R) <= ANEL_INTERNO_LARGURA / 2.0:
        mistura(ANEL, ANEL_INTERNO_ALFA)
    if d <= CUNHA_R and dx >= 0.0 and -dx <= dy <= 0.0:
        mistura(DESTAQUE, 0.55 if simplificado else CUNHA_ALFA)
    if not simplificado and 33.0 <= sx <= 55.0 and 16.0 <= sy <= 32.0:
        for (ax, ay), (bx, by) in zip(PULSO, PULSO[1:]):
            if _dist_segmento(sx, sy, ax, ay, bx, by) <= PULSO_LARGURA / 2.0:
                mistura(DESTAQUE, 1.0)
                break
    if d <= (5.2 if simplificado else PONTO_CENTRO_R):
        mistura(DESTAQUE, 1.0)
    px, py = PONTO_DETECTADO
    if (sx - px) ** 2 + (sy - py) ** 2 <= (4.0 if simplificado
                                           else PONTO_DETECTADO_R) ** 2:
        mistura(DESTAQUE, 1.0)
    return (cr, cg, cb, 1.0)


def renderizar(tamanho):
    """RGBA (bytes, linha a linha) do icone no tamanho pedido."""
    simplificado = tamanho <= 16
    ss = 8 if tamanho <= 64 else 4     # superamostragem por eixo
    passo = 64.0 / (tamanho * ss)
    saida = bytearray(tamanho * tamanho * 4)
    for py in range(tamanho):
        for px in range(tamanho):
            ar = ag = ab = aa = 0.0    # acumulado pre-multiplicado
            for sy in range(ss):
                y = (py * ss + sy + 0.5) * passo
                for sx in range(ss):
                    x = (px * ss + sx + 0.5) * passo
                    r, g, b, a = _amostra(x, y, simplificado)
                    ar += r * a
                    ag += g * a
                    ab += b * a
                    aa += a
            n = ss * ss
            i = (py * tamanho + px) * 4
            if aa > 0.0:
                saida[i] = round(255.0 * ar / aa)
                saida[i + 1] = round(255.0 * ag / aa)
                saida[i + 2] = round(255.0 * ab / aa)
            saida[i + 3] = round(255.0 * aa / n)
    return bytes(saida)


def png(largura, altura, rgba):
    """PNG RGBA de 8 bits, filtro 0, so com zlib/struct da biblioteca padrao."""
    def bloco(tipo, dados):
        return (struct.pack(">I", len(dados)) + tipo + dados
                + struct.pack(">I", zlib.crc32(tipo + dados) & 0xFFFFFFFF))

    bruto = bytearray()
    linha = largura * 4
    for y in range(altura):
        bruto.append(0)
        bruto += rgba[y * linha:(y + 1) * linha]
    return (b"\x89PNG\r\n\x1a\n"
            + bloco(b"IHDR", struct.pack(">IIBBBBB", largura, altura,
                                         8, 6, 0, 0, 0))
            + bloco(b"IDAT", zlib.compress(bytes(bruto), 9))
            + bloco(b"IEND", b""))


def ico(quadros):
    """ICO com um PNG por tamanho. quadros: lista de (tamanho, png_bytes)."""
    cabecalho = struct.pack("<HHH", 0, 1, len(quadros))
    desloc = 6 + 16 * len(quadros)
    entradas = bytearray()
    corpo = bytearray()
    for tamanho, dados in quadros:
        lado = 0 if tamanho >= 256 else tamanho   # 0 significa 256 no ICO
        entradas += struct.pack("<BBBBHHII", lado, lado, 0, 0, 1, 32,
                                len(dados), desloc)
        corpo += dados
        desloc += len(dados)
    return cabecalho + bytes(entradas) + bytes(corpo)


def svg_icone():
    """assets/TechInfoCare.svg: o mesmo desenho do .ico, em vetor."""
    desloc = 32.0 - 32.0 * ESCALA
    pulso = " ".join(f"{x:g},{y:g}" for x, y in PULSO)
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 64 64" role="img" aria-labelledby="titulo desc">
  <title id="titulo">TechInfoCare</title>
  <desc id="desc">Icone do TechInfoCare: radar de diagnostico com o pulso na cunha de varredura, em gelo e teal sobre o quadrado marinho de cantos arredondados.</desc>
  <rect width="64" height="64" rx="{QUADRADO_RAIO:g}" fill="#0B1F33"/>
  <g transform="translate({desloc:.2f} {desloc:.2f}) scale({ESCALA:g})">
    <circle cx="32" cy="32" r="25" fill="none" stroke="#EAF2F8" stroke-width="5"/>
    <circle cx="32" cy="32" r="16" fill="none" stroke="#EAF2F8" stroke-width="3.4" opacity=".55"/>
    <path d="M32 32 L49 15 A24 24 0 0 1 56 32 Z" fill="#2EC4B6" opacity=".30"/>
    <polyline points="{pulso}" fill="none" stroke="#2EC4B6" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
    <circle cx="32" cy="32" r="4.6" fill="#2EC4B6"/>
    <circle cx="22" cy="42" r="3.6" fill="#2EC4B6"/>
  </g>
</svg>
'''


# --- Prova visual (opcional): tamanhos reais sobre claro e escuro, com zoom --
_FONTE = {
    "0": ("111", "101", "101", "101", "111"),
    "1": ("010", "110", "010", "010", "111"),
    "2": ("111", "001", "111", "100", "111"),
    "3": ("111", "001", "111", "001", "111"),
    "4": ("101", "101", "111", "001", "001"),
    "5": ("111", "100", "111", "001", "111"),
    "6": ("111", "100", "111", "101", "111"),
    "7": ("111", "001", "010", "010", "010"),
    "8": ("111", "101", "111", "101", "111"),
    "9": ("111", "101", "111", "001", "111"),
    "A": ("010", "101", "111", "101", "101"),
    "C": ("011", "100", "100", "100", "011"),
    "E": ("111", "100", "110", "100", "111"),
    "L": ("100", "100", "100", "100", "111"),
    "M": ("101", "111", "111", "101", "101"),
    "O": ("010", "101", "101", "101", "010"),
    "P": ("110", "101", "110", "100", "100"),
    "R": ("110", "101", "110", "101", "101"),
    "S": ("011", "100", "010", "001", "110"),
    "U": ("101", "101", "101", "101", "111"),
    "X": ("101", "101", "010", "101", "101"),
    "Z": ("111", "001", "010", "100", "111"),
    " ": ("000", "000", "000", "000", "000"),
}


def _texto(tela, largura, x, y, texto, cor, escala=2):
    for ch in texto.upper():
        glifo = _FONTE.get(ch, _FONTE[" "])
        for gy, linha in enumerate(glifo):
            for gx, bit in enumerate(linha):
                if bit == "1":
                    for dy in range(escala):
                        for dx in range(escala):
                            i = ((y + gy * escala + dy) * largura
                                 + x + gx * escala + dx) * 4
                            tela[i:i + 4] = bytes((*cor, 255))
        x += 4 * escala
    return x


def _colar(tela, largura, rgba, tamanho, x, y, zoom=1):
    for py in range(tamanho * zoom):
        origem_y = py // zoom
        for px in range(tamanho * zoom):
            origem_x = px // zoom
            i = (origem_y * tamanho + origem_x) * 4
            r, g, b, a = rgba[i:i + 4]
            if a == 0:
                continue
            j = ((y + py) * largura + x + px) * 4
            tela[j] = (r * a + tela[j] * (255 - a)) // 255
            tela[j + 1] = (g * a + tela[j + 1] * (255 - a)) // 255
            tela[j + 2] = (b * a + tela[j + 2] * (255 - a)) // 255
            tela[j + 3] = 255


def prova(quadros_rgba):
    """Folha de prova: 16..256 em tamanho real sobre claro/escuro + zoom."""
    margem, vao, calha = 24, 24, 104   # calha: coluna dos rotulos das faixas
    largura = calha + sum(TAMANHOS) + vao * (len(TAMANHOS) - 1) + margem
    banda = 256
    rotulo = 22
    zoom_lado = 128
    altura = (margem + rotulo + banda + vao + banda + vao
              + rotulo + zoom_lado + margem)
    tela = bytearray(largura * altura * 4)
    claro, escuro = (255, 255, 255), (16, 20, 24)

    def preencher(y0, y1, cor):
        for y in range(y0, y1):
            for x in range(largura):
                i = (y * largura + x) * 4
                tela[i:i + 4] = bytes((*cor, 255))

    preencher(0, altura, claro)
    colunas = []
    x = calha
    for tamanho in TAMANHOS:
        colunas.append((tamanho, x))
        x += tamanho + vao

    y = margem
    for tamanho, cx in colunas:
        texto = str(tamanho)
        _texto(tela, largura, cx + tamanho // 2 - 4 * len(texto), y, texto,
               (11, 43, 75))
    y += rotulo
    _texto(tela, largura, margem, y + banda // 2 - 5, "CLARO", (11, 43, 75))
    for tamanho, cx in colunas:
        _colar(tela, largura, quadros_rgba[tamanho], tamanho,
               cx, y + (banda - tamanho) // 2)
    y += banda + vao
    preencher(y, y + banda, escuro)
    _texto(tela, largura, margem, y + banda // 2 - 5, "ESCURO",
           (234, 242, 248))
    for tamanho, cx in colunas:
        _colar(tela, largura, quadros_rgba[tamanho], tamanho,
               cx, y + (banda - tamanho) // 2)
    y += banda + vao
    _texto(tela, largura, margem, y, "ZOOM 16X8 E 32X4", (11, 43, 75))
    y += rotulo
    caixas = [(16, 8, claro), (32, 4, claro), (16, 8, escuro), (32, 4, escuro)]
    x = calha
    for tamanho, zoom, fundo in caixas:
        for yy in range(y - 8, y + zoom_lado + 8):
            for xx in range(x - 8, x + zoom_lado + 8):
                i = (yy * largura + xx) * 4
                tela[i:i + 4] = bytes((*fundo, 255))
        _colar(tela, largura, quadros_rgba[tamanho], tamanho, x, y, zoom=zoom)
        x += zoom_lado + vao + 16
    return largura, altura, bytes(tela)


def main(argv=None):
    raiz = Path(__file__).resolve().parent.parent
    ap = argparse.ArgumentParser(
        description="Gera assets/TechInfoCare.ico e assets/TechInfoCare.svg "
                    "a partir do simbolo 17B (so biblioteca padrao).")
    ap.add_argument("--ico", type=Path,
                    default=raiz / "assets" / "TechInfoCare.ico")
    ap.add_argument("--svg", type=Path,
                    default=raiz / "assets" / "TechInfoCare.svg")
    ap.add_argument("--prova", type=Path, default=None,
                    help="tambem grava a folha de prova visual neste PNG")
    args = ap.parse_args(argv)

    quadros_rgba = {}
    quadros_png = []
    for tamanho in TAMANHOS:
        rgba = renderizar(tamanho)
        quadros_rgba[tamanho] = rgba
        quadros_png.append((tamanho, png(tamanho, tamanho, rgba)))

    dados_ico = ico(quadros_png)
    args.ico.parent.mkdir(parents=True, exist_ok=True)
    args.ico.write_bytes(dados_ico)
    args.svg.write_text(svg_icone(), encoding="utf-8", newline="\n")
    print(f"{args.ico}  {len(dados_ico)} bytes  "
          f"sha256 {hashlib.sha256(dados_ico).hexdigest()[:16]}")
    for tamanho, dados in quadros_png:
        print(f"  {tamanho:3d}x{tamanho:<3d} PNG {len(dados)} bytes"
              + ("  (simplificado)" if tamanho <= 16 else ""))
    print(f"{args.svg}  {args.svg.stat().st_size} bytes")
    if args.prova:
        largura, altura, rgba = prova(quadros_rgba)
        args.prova.parent.mkdir(parents=True, exist_ok=True)
        args.prova.write_bytes(png(largura, altura, rgba))
        print(f"{args.prova}  {largura}x{altura}  "
              f"{args.prova.stat().st_size} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
