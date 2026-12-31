# Vídeos do site

Fonte dos 27 vídeos do site (`docs/videos`). Na página de download: `geral.html`, `instalacao.html`, `recursos.html`, `botoes.html` e `ciclo.html`. Na página do EqM Móvel (`docs/eqm-movel`): `conheca.html`, o `ciclo.html` de novo, `os.html`, `inspecao.html`, `medicao.html`, `avulsa.html`, `pesquisa.html`, `equipamento.html`, `configuracoes.html`, `banco.html` e `pendentes.html`. Na página do EqM Intervenção (`docs/eqm-intervencao`): `si-conheca.html`, `si-entrar.html`, `si-criar.html`, `si-equip.html`, `si-diaria.html`, `si-identica.html`, `si-pt.html`, `si-encaminhar.html`, `si-pesquisa.html`, `si-offline.html`, `si-config.html` e `si-telas.html`. Cada um é uma página animada com GSAP que o [HyperFrames](https://github.com/heygen-com/hyperframes) transforma em MP4. Nada daqui vai no instalador.

- `comum/comum.js`: aparelhos com moldura e botões, títulos, cursor, digitação, cartão final. O tempo é contado em compassos da música: `b(8)` é a virada do oitavo compasso, a 105 bpm.
- `comum/comum.css`: cores e estilos.
- `comum/app.js` e `comum/app.css`: o que os vídeos do EqM Móvel têm em comum, por cima do `comum.js`: a capa que vira a faixa dos passos, o tablet, os toques, a digitação, os contornos e as notas. O `ciclo.html` é anterior a eles e tem as próprias cópias. O `conheca.html` usa só os toques e as notas: o tablet troca de lado a cada tema, com as telas dos outros vídeos. Os `si-*.html` usam o `celularDoApp`, também do `app.js`: o celular em pé não cabe inteiro num tamanho legível, então a câmera segue os toques e o texto fica ao lado. O `si-conheca.html` segue o `conheca.html`, com o celular maior e cortado embaixo.
- `comum/img`: imagens. As molduras, os botões, o painel, os balões e as telas de espera saem do código do pacote com `gerar-material.ps1`; se uma dessas peças mudar, rode de novo. As `and-*.jpg` e `tec/` são capturas do Android e as `wiz-*.png` são do instalador, feitas à mão, sem versão nem caminho de usuário à vista. `site.jpg` é a página de download.
- `comum/img/botoes`: os botões de resolução e de tela cheia e a lista de resoluções, gerados pelo `gerar-material.ps1`, e três capturas do Android (`apps-1280`, `apps-1920` e `home-1920`), com o relógio em 10:00 e um segundo ícone de Wi-Fi apagado nas de 1920. São do `botoes.html`, que também vai dentro do pacote (abaixo).
- `comum/som`: fora do repositório, por causa da licença (veja abaixo).
- `comum/img/eqm`: telas do EqM Móvel. As da raiz são do `ciclo.html`, na ordem do uso; cada um dos outros vídeos tem a sua pasta (`config` é a do `configuracoes.html`), menos o `conheca.html`, que usa as dos outros. O número da OS, as pessoas, as empresas, a subestação e o servidor são fictícios. Algumas têm retoque: relógio, campos ainda vazios, a unidade "N/A" das medições e o título do segundo anexo.
- `comum/roboto-recorte.ttf`: a Roboto do Android (licença Apache 2.0), só com as letras latinas, para o que é redesenhado por cima das telas.

No `ciclo.html` e no `pendentes.html`, a sincronização é encenada: o cartão de progresso e a mensagem de sucesso foram redesenhados com os textos do app e nada foi enviado, como a etiqueta na tela avisa. No `ciclo.html`, as janelas do pacote e a de escolher arquivo também são desenhadas, e o texto digitado é a própria captura descoberta letra a letra. Os toques e os tempos ficam no próprio arquivo; as marcas `<audio>` dos cliques repetem o que o `som(...)` registra em `window.__sons`, então, ao mudar um tempo, rode `node marcar-sons.mjs ciclo.html` (vale para os outros vídeos do app).

Os outros vídeos do app usam telas reais com dados fictícios, capturadas a 1280×800 com o tablet em modo avião; nada foi enviado. Os retoques:

- Em todos: a faixa preta que o teclado deixa e o campo com foco ainda vazio, para o texto ser digitado no vídeo.
- `inspecao.html` (e a mesma cena no `conheca.html`): a câmera do emulador só mostra uma cena quadriculada, então a foto do radiador é uma ilustração desenhada para o vídeo, com a nota "Imagem ilustrativa".
- `configuracoes.html` e `banco.html`: o relógio, que o app desenha por cima da tela de Preferências, e o nome do arquivo exportado.
- `avulsa.html`: duas telas são montagens de capturas do mesmo fluxo (o executor já na lista antes de criar a OS e a OS retomada), e na da causa os dois campos seguintes foram esvaziados.
- `equipamento.html`: a posição do GPS é fictícia.
- `pendentes.html`: o aviso do Android foi recortado de outra captura da mesma tela, e a lista vazia do final é a do `ciclo.html`.

Os vídeos do EqM Intervenção (`comum/img/si`) usam telas reais do app, capturadas a 1080×2400 num celular do Android Studio, com uma base local fictícia. O que é encenado leva a etiqueta de simulação: a mudança de estado e o número da solicitação vêm de outra versão da mesma base. Os retoques:

- `si-entrar.html`: o nome do usuário na pergunta "Continuar com…", os pontos da senha, as descrições do andamento da carga e o título "SI" que mostra a diferença de dicionário entre empresas.
- `si-encaminhar.html` e `si-offline.html`: o aviso verde de sucesso, com os textos do app, e a hora da última atualização no menu.
- `si-offline.html`: o avião da barra de status, o espaço depois de "Atenção" na faixa amarela e a concordância de "sincronizado" no aviso do Encaminhar.
- `si-criar.html`: campos ainda vazios, estados que a gravação pulou e o tamanho do anexo. A foto é uma ilustração.
- `si-equip.html`: o campo da descrição ainda vazio e o rótulo "Rede operação" do equipamento cadastrado na hora.
- `si-config.html`: versão, ambiente, ID do dispositivo e usuário, trocados por exemplos, e a hora da última atualização no menu.
- `si-telas.html` (tablets e telas maiores): capturas de um tablet de 10 polegadas (2560×1600, deitado e em pé), de um de 7 (1200×1920), do celular e de uma janela de 1920×1080 dp no emulador, que faz o papel do monitor; não é o app no navegador. O "antes" é a versão anterior do app, no mesmo tablet e com a mesma base fictícia. Retoques: a alcinha de janela que o Android 15 desenha no alto da tela e, no monitor, a barra de status e a de gestos. As molduras são as do kit sem os ícones de navegação, porque ali o aparelho não é a janela do emulador. O texto digitado e o giro são capturas de uma edição de verdade, que não foi salva.

O aviso do Windows ("O Windows protegeu o computador") e a pergunta da Plataforma de Hipervisor foram redesenhados em HTML, não capturados.

## Gerar de novo

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -STA -File gerar-material.ps1 -Saida comum\img
```

Para conferir um vídeo, copie-o para `index.html` e rode `hyperframes check` e `hyperframes snapshot --at 2,5,10` nesta pasta. Para o MP4, `hyperframes render --quality high --video-frame-format png --output renders\geral.mp4`. O arquivo que vai para o site é recomprimido, com um limitador para o efeito sonoro não estourar por cima da música:

```powershell
ffmpeg -i renders\geral.mp4 -c:v libx264 -preset slower -crf 23 -tune animation -pix_fmt yuv420p -af "volume=3dB,alimiter=limit=0.8:level=false" -c:a aac -b:a 128k -movflags +faststart ..\docs\videos\geral.mp4
```

O `botoes.html` também toca dentro do pacote, na apresentação da 1.5.0. A versão de lá é menor, e a capa tem 640×360:

```powershell
ffmpeg -i renders\botoes.mp4 -vf scale=1280:720:flags=lanczos -c:v libx264 -preset slower -crf 25 -tune animation -profile:v main -pix_fmt yuv420p -af "volume=3dB,alimiter=limit=0.8:level=false" -c:a aac -b:a 96k -movflags +faststart ..\recursos\apresentacao\botoes.mp4
```

## Som

A música é "Close Up", de Michael Ramir C., baixada do [Mixkit](https://mixkit.co/free-stock-music/) sob a [Mixkit Stock Music Free License](https://mixkit.co/license/#musicFree), que permite usar em vídeo na web. Os efeitos (`click`, `click-soft`, `whoosh`, `whoosh-short`, `pop`) são do Pixabay (Pixabay Content License) e vêm dentro do HyperFrames, em `media-use/audio/assets/sfx`.

Cada trilha é a música cortada em trechos inteiros de 8 compassos, com o primeiro tempo em 0,09 s e 2,2857 s por compasso, e nivelada em -20 LUFS: `trilha-geral` usa os compassos 0 a 8 e do 32 ao fim; `trilha-instalacao`, 0 a 16 e do 32 ao fim; `trilha-recursos`, 0 a 16 e do 24 ao fim; `trilha-ciclo` é a `trilha-recursos` até o compasso 28, emendada nela mesma a partir do 8; `trilha-longa` (2 min 46 s) é a `trilha-ciclo` até o compasso 48, emendada nela mesma a partir do 28; `trilha-media` (1 min 33 s) e `trilha-media2` (1 min 42 s) são a `trilha-recursos` até o compasso 28, emendada nela mesma a partir do 20 e do 16. Os vídeos do EqM Móvel reaproveitam essas trilhas: 38 s com `trilha-geral` (o `botoes.html` também), 57 s com `trilha-instalacao`, 1 min 15 s com `trilha-recursos` e 2 min com `trilha-ciclo`.

## A página

`docs/site.css` e `docs/videos.js` servem às três páginas. Cada item da lista é um link para o MP4, então sem JavaScript o vídeo abre direto. Com ele, o clique troca o vídeo do player e, nas páginas do EqM Móvel e do EqM Intervenção, o passo a passo ao lado e o endereço (`eqm-movel/#medicao` abre na medição). Para acrescentar um vídeo: o MP4 e a capa JPG de 1280×720 em `docs/videos`, um item na lista e um `<article data-passos>` com o mesmo nome.
