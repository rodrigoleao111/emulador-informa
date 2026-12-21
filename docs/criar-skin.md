# Como criar uma skin (moldura) nova

Uma skin é uma **pasta** em `recursos\skins\<id>\` (instalada em `{app}\skins\<id>\`). O nome da pasta é o id. Basta ter um `skin.json` dentro: a skin aparece sozinha na tela **Aparência** do painel, sem mexer em código. Quem já tem o emulador instalado pode até copiar a pasta direto para `skins\` dentro da pasta de instalação, sem reinstalar.

O jeito mais rápido: copie uma pasta que já existe (`preta`, `prata` ou `azul-informa`), troque o nome e edite o `skin.json`.

## Tipos

- **`nenhuma`**: sem moldura, só a tela. É a skin `sem-moldura` (a mais leve; a padrão, desde a 1.3.0, é a `preta`, porque o passeio pelos botões da apresentação aponta para a moldura).
- **`gerada`**: o programa desenha a moldura a partir das cores, margens e logo do `skin.json`. É o caminho recomendado.
- **`imagem`**: você traz o PNG da moldura (com fundo transparente nos cantos) e diz onde fica a tela.

## `skin.json` do tipo `gerada`

Só `nome` é realmente necessário; o resto tem valor padrão.

```json
{
  "nome": "Azul In Forma",
  "descricao": "Moldura azul com a logo da In Forma.",
  "ordem": 40,
  "tipo": "gerada",
  "corpo": ["#1d3f8f", "#0f2a5c"],
  "contorno": "#0a1d42",
  "raio": 30,
  "camera": true,
  "margem": { "tablet": [60, 60, 60, 110], "celular": [38, 110, 38, 60] },
  "botoes": { "tamanho": { "tablet": 48, "celular": 36 }, "cor": "#ffffff" },
  "logo": {
    "arquivo": "logo-informa.png",
    "posicao": { "tablet": "base-esquerda", "celular": "topo-esquerda" },
    "altura": { "tablet": 44, "celular": 34 },
    "fundo": "#ffffff"
  }
}
```

| Campo | O que é |
|---|---|
| `nome`, `descricao` | Texto mostrado na tela Aparência |
| `ordem` | Posição na lista (menor aparece antes; padrão 100) |
| `corpo` | Uma cor, ou duas para um degradê na diagonal |
| `contorno` | Cor da linha fina em volta do aparelho |
| `vidro`, `vidroEspessura` | Faixa escura em volta da tela (cor e espessura em pixels). **Padrão: 0, sem faixa** — a tela encosta direto na moldura. Só aparece se você pôr `vidroEspessura` maior que 0 |
| `raio` | Arredondamento dos cantos do aparelho (pixels; padrão 30, igual nos dois aparelhos). Quinas muito arredondadas aumentam o serrilhado que o emulador causa ao redimensionar a moldura (veja o README) |
| `camera` | `false` tira a câmera frontal desenhada |
| `margem` | `[esquerda, topo, direita, base]` em pixels do aparelho: quanto de moldura há em cada lado da tela |
| `botoes` | Os botões de ação ◁ ○ □ (voltar, início, recentes) na faixa de baixo da moldura são **clicáveis e vêm ligados em toda skin gerada**, mesmo sem este campo. Use-o só para ajustar: `tamanho` (pixels, por aparelho; padrão 44 no tablet e 34 no celular), `espaco` (distância entre eles), `cor` do ícone (padrão branco; em moldura clara use uma cor escura) e `ativo: false` para desligar. Só aparecem se a margem de baixo couber o botão (tamanho + 12 px): **ao criar uma skin, deixe pelo menos 56 px de margem embaixo**. O círculo ○ (início) fica sempre no centro da tela; ◁ vai à esquerda dele e □ e o botão do painel (▦, que abre o painel do emulador; `"painel": false` o tira) à direita |
| `logo` | Imagem (PNG) numa pastilha arredondada num canto. `posicao`: `base-esquerda`, `base-direita`, `topo-esquerda` ou `topo-direita`. Também aceita `margemInterna`, `afastamento` e `fundo` |

Qualquer campo de tamanho pode ser um valor único (vale para os dois aparelhos) ou `{ "tablet": ..., "celular": ... }`.

As medidas são em pixels da tela do Android (tablet 1280x800, celular 720x1600); o emulador reduz a janela para caber no monitor. A moldura do tablet é desenhada na horizontal e a do celular na vertical; a outra orientação é a mesma imagem girada, como num aparelho de verdade, então a câmera e a logo giram junto quando o aparelho é girado.

## `skin.json` do tipo `imagem`

```json
{
  "nome": "Minha moldura",
  "tipo": "imagem",
  "imagens": {
    "tablet":  { "arquivo": "tablet.png",  "tela": [60, 60] },
    "celular": { "arquivo": "celular.png", "tela": [38, 56] }
  }
}
```

`arquivo` é o PNG (fundo transparente nos cantos, na orientação natural do aparelho: horizontal no tablet, vertical no celular) e `tela` é o ponto `[x, y]` onde começa a tela do Android dentro da imagem. A imagem precisa ter o tamanho da tela mais as margens.

## Como testar

1. Coloque a pasta em `skins\` da instalação (ou em `recursos\skins\` e gere o instalador).
2. Abra o painel, **Aparência**, escolha a skin e **Salvar**.
3. Abra o tablet e o celular. A moldura é gerada na primeira abertura (fica guardada em `home\skins\<id>-tablet` e `-celular`) e só é refeita se algo na pasta da skin mudar.

Se a skin tiver erro (JSON quebrado, imagem faltando), o aparelho abre **sem moldura** e o motivo fica em `logs\skin.log`. Uma skin nunca impede o emulador de abrir. Uma pasta sem `skin.json` válido simplesmente não aparece na lista.

## Por trás

O emulador não lê o `skin.json`. O `skins.ps1` gera, para cada skin e aparelho, uma pasta no formato do emulador (duas imagens, `retrato.png` e `paisagem.png`, e um arquivo `layout`) e o `Iniciar.ps1` aponta o `config.ini` do aparelho para ela (`skin.path`, `skin.name`, `showDeviceFrame`). A convenção do `layout` é a das skins oficiais do Google (tela declarada em retrato, layout `portrait` sem rotação e `landscape` com `rotation 3`); se você mudar o gerador, aumente `VersaoGeradorSkin` no `skins.ps1` para as molduras guardadas serem refeitas.
