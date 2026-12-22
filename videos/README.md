# Vídeos do site

Fonte dos quatro vídeos da página de download (`docs/videos`): `geral.html`, `instalacao.html`, `recursos.html` e `ciclo.html`. Cada um é uma página animada com GSAP que o [HyperFrames](https://github.com/heygen-com/hyperframes) transforma em MP4. Nada daqui vai no instalador.

- `comum/comum.js`: aparelhos com moldura e botões, títulos, cursor, digitação, cartão final. O tempo é contado em compassos da música: `b(8)` é a virada do oitavo compasso, a 105 bpm.
- `comum/comum.css`: cores e estilos.
- `comum/img`: imagens. As molduras, os botões, o painel, os balões e as telas de espera saem do código do pacote com `gerar-material.ps1`; se uma dessas peças mudar, rode de novo. As `and-*.jpg` e `tec/` são capturas do Android e as `wiz-*.png` são do instalador, feitas à mão, sem versão nem caminho de usuário à vista. `site.jpg` é a página de download.
- `comum/som`: fora do repositório, por causa da licença (veja abaixo).
- `comum/img/eqm`: telas do EqM Móvel usadas no `ciclo.html`, na ordem do uso. O número da OS, as pessoas, as empresas, a subestação e o servidor são fictícios. Algumas têm retoque: relógio, campos ainda vazios, a unidade "N/A" das medições e o título do segundo anexo.
- `comum/roboto-recorte.ttf`: a Roboto do Android (licença Apache 2.0), só com as letras latinas, para o que é redesenhado por cima das telas.

No `ciclo.html`, a sincronização é encenada: o cartão de progresso e a mensagem de sucesso foram redesenhados com os textos do app e nada foi enviado, como a etiqueta na tela avisa. As janelas do pacote e a de escolher arquivo também são desenhadas, e o texto digitado é a própria captura descoberta letra a letra. Os toques e os tempos ficam no próprio arquivo; as marcas `<audio>` dos cliques repetem o que o `som(...)` registra em `window.__sons`, então, ao mudar um tempo, rode `node marcar-sons.mjs ciclo.html`.

O aviso do Windows ("O Windows protegeu o computador") e a pergunta da Plataforma de Hipervisor foram redesenhados em HTML, não capturados.

## Gerar de novo

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -STA -File gerar-material.ps1 -Saida comum\img
```

Para conferir um vídeo, copie-o para `index.html` e rode `hyperframes check` e `hyperframes snapshot --at 2,5,10` nesta pasta. Para o MP4, `hyperframes render --quality high --video-frame-format png --output renders\geral.mp4`. O arquivo que vai para o site é recomprimido:

```powershell
ffmpeg -i renders\geral.mp4 -c:v libx264 -preset slower -crf 23 -tune animation -pix_fmt yuv420p -af volume=3dB -c:a aac -b:a 128k -movflags +faststart ..\docs\videos\geral.mp4
```

## Som

A música é "Close Up", de Michael Ramir C., baixada do [Mixkit](https://mixkit.co/free-stock-music/) sob a [Mixkit Stock Music Free License](https://mixkit.co/license/#musicFree), que permite usar em vídeo na web. Os efeitos (`click`, `click-soft`, `whoosh`, `whoosh-short`, `pop`) são do Pixabay (Pixabay Content License) e vêm dentro do HyperFrames, em `media-use/audio/assets/sfx`.

Cada trilha é a música cortada em trechos inteiros de 8 compassos, com o primeiro tempo em 0,09 s e 2,2857 s por compasso, e nivelada em -20 LUFS: `trilha-geral` usa os compassos 0 a 8 e do 32 ao fim; `trilha-instalacao`, 0 a 16 e do 32 ao fim; `trilha-recursos`, 0 a 16 e do 24 ao fim; `trilha-ciclo` é a `trilha-recursos` até o compasso 28, emendada nela mesma a partir do 8.
