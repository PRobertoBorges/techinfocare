# A marca do TechInfoCare

O logo, as cores e as regras de uso, num lugar só. Produto **TechInfoCare**,
marca **2HBorges**. O símbolo é o conceito **17B — Varredura Vital**, aprovado
por Paulo em 30/12/2026: um radar de diagnóstico cuja cunha de varredura
carrega o pulso — ao varrer a máquina, revela a saúde dela. Vetor próprio,
desenhado em código; nenhum elemento da marca anterior foi reaproveitado.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="logo/assinatura-fundo-escuro.svg">
    <img src="logo/assinatura-fundo-claro.svg" width="340" alt="TechInfoCare: radar com pulso na cunha de varredura, o nome e a marca 2HBORGES">
  </picture>
</p>

## O logo

Todas as versões têm fundo transparente — a de fundo escuro é tinta clara para
pôr sobre fundo escuro, não um retângulo desenhado. Só o ícone do aplicativo
leva o quadrado marinho, para ler na barra de tarefas clara e na escura.

| Forma | Arquivos | Quando usar |
|---|---|---|
| **Assinatura** (símbolo, nome e 2HBORGES) | `logo/assinatura-fundo-claro.svg`, `-fundo-escuro`, `-preto`, `-branco` | A forma principal: site, materiais e onde o nome precisa aparecer |
| **Símbolo** (o radar sozinho) | `logo/simbolo-fundo-claro.svg`, `-fundo-escuro`, `-preto`, `-branco` | Quando o nome já está por perto ou o espaço é pequeno |
| **Nome** (TechInfoCare e 2HBORGES, sem o radar) | `logo/nome-fundo-claro.svg`, `-fundo-escuro`, `-preto`, `-branco` | Quando o símbolo já aparece na mesma peça |
| **Ícone do aplicativo** | [`../assets/TechInfoCare.svg`](../assets/TechInfoCare.svg) e `../assets/TechInfoCare.ico` | O programa no Windows (barra de tarefas, Menu Iniciar, atalho), download, avatar e favicon |

- **As cores certas para cada fundo:** no claro, anéis e nome em marinho
  `#0B2B4B`, com cunha, pulso, pontos e Care em teal `#0E9C8C`; no escuro,
  anéis e nome em gelo `#EAF2F8`, com o destaque em teal claro `#2EC4B6`. As
  versões de uma cor só (preto e branco) são para quando a cor não aparece
  bem: impressão em uma cor, gravação e fundos coloridos. Nelas, a cunha e o
  anel interno mantêm a transparência (30% e 55%), então o desenho continua o
  mesmo.
- **O nome** está em texto (Segoe UI, com Noto Sans e Arial de reserva), não
  em contornos: onde a fonte não existir, o navegador/sistema troca a fonte e
  a largura muda um pouco. O símbolo não depende de fonte. Se um dia a
  assinatura for para material impresso ou de terceiros, converter o nome em
  contornos antes de entregar.
- **O ícone do Windows** (`assets/TechInfoCare.ico`) tem 6 tamanhos: 16, 32,
  48, 64, 128 e 256 px, todos em PNG dentro do ICO. O quadro de 16 px é
  simplificado para o radar continuar legível: sem o pulso fino e sem o anel
  interno, cunha mais forte, anel e pontos mais grossos. Os demais são fiéis
  ao símbolo. A folha [`prova-icone.png`](prova-icone.png) mostra os tamanhos
  reais sobre fundo claro e escuro, com zoom do 16 e do 32.
- **Regenerar o ícone:** `python3 tools/New-TechInfoCareIcon.py --prova
  brand/prova-icone.png` — só biblioteca padrão do Python 3, sem Pillow; o
  script redesenha o símbolo pelas mesmas medidas do SVG e regrava o `.ico`,
  o `assets/TechInfoCare.svg` e a folha de prova.

**Espaço e tamanho mínimo:** em volta da assinatura, deixe livre pelo menos a
altura do símbolo; em volta do ícone, um quarto da largura dele. Na tela, a
assinatura com pelo menos 170 px de largura, o símbolo com 24 px e o ícone
com 16 px (abaixo de 24 px, use o ícone, que já é a versão simplificada);
impressos, 40 mm, 8 mm e 10 mm.

**O que não fazer:** esticar, girar, trocar as cores, pôr sombra ou contorno,
separar o pulso da cunha, escrever o nome com outra fonte ou usar o logo num
fundo que tira a leitura (teal claro sobre branco, por exemplo: 2,17:1).

## As cores

Estão em [`cores.json`](cores.json) (com RGB, CMYK aproximado e os contrastes
medidos) e [`cores.css`](cores.css). As cores da janela e as de estado (tudo
certo, atenção, problema) ficam no código da interface, não aqui.

| Cor | Hex | Uso |
|---|---|---|
| Marinho | `#0B2B4B` | Anéis e nome no fundo claro |
| Teal | `#0E9C8C` | Cunha, pulso, pontos e Care no fundo claro |
| Gelo | `#EAF2F8` | Anéis e nome no fundo escuro |
| Teal claro | `#2EC4B6` | Destaque no fundo escuro |
| Marinho fundo | `#0B1F33` | Quadrado do ícone e fundos escuros da marca |
| Cinza-azulado | `#5A7186` | 2HBORGES na assinatura clara e texto secundário no claro |
| Branco | `#FFFFFF` | Fundo claro e versão mono branca |
| Preto | `#000000` | Versão mono preta |

### Contraste (WCAG 2.x, calculado)

| Frente | Fundo | Razão | Leitura |
|---|---|---|---|
| Marinho `#0B2B4B` | Branco | 14,37:1 | AA e AAA |
| Teal `#0E9C8C` | Branco | 3,41:1 | Só texto grande/gráfico — **não** usar em texto pequeno |
| Cinza-azulado `#5A7186` | Branco | 5,07:1 | AA |
| Gelo `#EAF2F8` | Marinho fundo `#0B1F33` | 14,75:1 | AA e AAA |
| Teal claro `#2EC4B6` | Marinho fundo `#0B1F33` | 7,70:1 | AA e AAA |
| Branco | Teal `#0E9C8C` | 3,41:1 | Botão teal com texto branco pequeno não passa AA |
| Marinho fundo `#0B1F33` | Teal `#0E9C8C` | 4,89:1 | AA — preferir texto escuro sobre teal |
| Teal claro `#2EC4B6` | Branco | 2,17:1 | Não usar; no claro o destaque é o teal |

## A fonte

Segoe UI (a do Windows) em negrito no nome e regular espaçada no 2HBORGES,
com Noto Sans e Arial de reserva — é a pilha declarada nos SVG. É fonte do
sistema, não distribuída com o programa.

## Como o TechInfoCare fala

Frases curtas, palavras do dia a dia, "programas" (e não "software") e o verbo
no botão ("Limpar agora", "Reparar"). Sem exclamação, sem superlativo e sem
susto. O site e as redes não prometem velocidade, não dizem que o
TechInfoCare remove vírus (quem verifica é o Microsoft Defender) nem que ele
"desfaz tudo", e não usam depoimentos ou números que não existem.

O nome é sempre **TechInfoCare**: junto, com T, I e C maiúsculos. A marca é
**2HBorges**; na assinatura, ela aparece em maiúsculas espaçadas: 2HBORGES.

## Licença do código × marca

São duas coisas separadas:

- **O código** é software livre sob a GNU GPL v3 (ver `LICENSE` na raiz). Os
  avisos de copyright e a licença acompanham qualquer cópia ou derivado, como
  a GPL manda.
- **A marca** — o nome TechInfoCare, o nome 2HBorges, o símbolo 17B e os
  arquivos desta pasta e de `assets/` — não é licenciada pela GPL. Quem fizer
  um derivado do código deve trocar nome e logo, para não passar por versão
  oficial nem usar a marca como endosso. Usar o logo para falar do
  TechInfoCare (artigo, vídeo, captura de tela) é o uso normal e bem-vindo.

## Marcas de terceiros

Windows e Microsoft Defender são marcas da Microsoft. Use os nomes só para
dizer o que o TechInfoCare faz, sem o logotipo nem as cores do Windows junto
da marca.
