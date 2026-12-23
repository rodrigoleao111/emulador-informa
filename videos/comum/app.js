// Peças dos vídeos do EqM Móvel, por cima do comum.js: a capa que vira a faixa dos passos, o tablet, os toques e as notas.
const SONS = []; // [efeito, quando, volume]: viram as marcas <audio> do HTML, que o HyperFrames exige fixas
const som = (n, em, v) => SONS.push([n, em, v]);
const pct = (v, t) => `${(v / t) * 100}%`;

// passos: [compasso, título, dica, rótulo da capa]
function faixa({ linhas, tam = 168, resumo, passos, fim }) {
  cria("#topo", `<div id="capa"></div>`);
  titulo("#topo", "t0", linhas, 92, 190, tam, true);
  gsap.set("#t0", { fontSize: tam });
  sub("#topo", "u0", resumo, 102, 606, 1500, true);
  gsap.set("#t0 .p", { opacity: 1 });
  surge("#u0", 0.6);
  const vao = 1736 / passos.length, larg = vao - 17;
  passos.forEach(([n, tit, dica, curto], i) => {
    const x = 100 + i * vao;
    cria("#topo", `<div id="seg${i}" class="seg" style="left:${x}px;top:822px;width:${larg}px"></div>`);
    cria("#topo", `<div id="rot${i}" class="rot" style="left:${x}px;top:852px;width:${vao}px;opacity:0">${curto}</div>`);
    const em = b(0.5) + i * 0.13;
    tl.fromTo(`#seg${i}`, { scaleX: 0 }, { scaleX: 1, duration: 0.25, ease: "power3.out" }, em);
    surge(`#rot${i}`, em + 0.05, 0.2);
    tl.to(`#seg${i}`, { x: 1866 - (passos.length - i) * 54 - x, y: 80 - 822, scaleX: 44 / larg, scaleY: 0.72, backgroundColor: "#4a769f", duration: 0.55, ease: "power3.inOut" }, b(2) - 0.5);
    tl.to(`#seg${i}`, { backgroundColor: "#b4d11b", duration: 0.2 }, b(n) + 0.1);
    cria("#topo", `<div id="num${i}" class="passo num">${i + 1}</div>`);
    titulo("#topo", `p${i}`, [tit], 196, 28, 54, true);
    sub("#topo", `d${i}`, dica, 198, 100, 1250, true).classList.add("dica");
    tl.fromTo(`#num${i}`, { opacity: 0, scale: 0.4 }, { opacity: 1, scale: 1, duration: 0.3, ease: "back.out(1.6)" }, b(n) + 0.02);
    palavras(`#p${i}`, b(n) + 0.08, 0.07);
    surge(`#d${i}`, b(n) + 0.45);
    if (i) some(`#num${i - 1}, #p${i - 1}, #d${i - 1}`, b(n) - 0.18);
  });
  tl.to("#t0, #u0, .rot", { opacity: 0, filter: "blur(10px)", duration: 0.2, ease: "power2.in" }, b(2) - 0.7);
  tl.to("#capa", { y: -910, duration: 0.6, ease: "power3.inOut" }, b(2) - 0.5);
  som("whoosh", b(2) - 0.5, 0.3);
  // no fim, a faixa volta a cobrir a tela
  const u = passos.length - 1;
  tl.to("#capa", { y: 0, duration: 0.5, ease: "power3.inOut" }, b(fim) - 0.42);
  tl.to(`#num${u}, #p${u}, #d${u}, .seg`, { opacity: 0, duration: 0.15 }, b(fim) - 0.42);
  som("whoosh", b(fim) - 0.42, 0.3);
}

// pasta: onde estão as telas, dentro de comum/img; primeira: a que já aparece quando o tablet entra
function tabletDoApp(pasta, primeira) {
  const T = aparelho("#mundo", { id: "t", telas: [["ini", `${pasta}/${primeira}.jpg`]], x: 260, y: 222, w: 1400 });
  tl.fromTo("#t", { y: 1000 }, { y: 0, duration: 0.7, ease: "power3.out" }, b(2) - 0.35);
  let n = 0;
  const mostra = (tela, em, dur = 0.12) => {
    const id = `s${n++}`;
    cria("#t-tela", `<img id="${id}" class="cheio" src="${IMG}${pasta}/${tela}.jpg" alt="" style="opacity:0">`);
    tl.to(`#${id}`, { opacity: 1, duration: dur, ease: "power1.out" }, em);
  };
  const zoom = (px, py, s, em, dur = 0.55) => {
    const [wx, wy] = T.ponto(px, py);
    tl.to("#mundo", { x: 960 - wx * s, y: 625 - wy * s, scale: s, duration: dur, ease: "power2.inOut" }, em);
  };
  const semZoom = (em, dur = 0.55) => tl.to("#mundo", { x: 0, y: 0, scale: 1, duration: dur, ease: "power2.inOut" }, em);
  // toca num ponto da tela do Android e mostra o que o app abriu
  const toca = (px, py, em, abre, anda = 0.5) => {
    const id = `o${n++}`;
    mouse(T.ponto(px, py), em - anda - 0.06, anda);
    clique(em);
    cria("#t-tela", `<div id="${id}" class="onda" style="left:${pct(px, 1280)};top:${pct(py, 800)}"></div>`);
    tl.fromTo(`#${id}`, { opacity: 0.45, scale: 0.3 }, { opacity: 0, scale: 1.3, duration: 0.35, ease: "power2.out", immediateRender: false }, em);
    som("click", em, 0.42);
    if (abre) mostra(abre, em + 0.1);
  };
  // o texto digitado sai da própria captura, descoberto letra a letra; no fim fica a captura inteira
  const escreve = (tela, [x, y, w, h], letras, em, passo = 0.06) => {
    const id = `w${n++}`;
    cria("#t-tela", `<div id="${id}" class="digi" style="left:${pct(x, 1280)};top:${pct(y, 800)};width:${pct(w, 1280)};height:${pct(h, 800)}"><img src="${IMG}${pasta}/${tela}.jpg" alt="" style="left:${pct(-x, w)};top:${pct(-y, h)};width:${pct(1280, w)};height:${pct(800, h)}"></div>`);
    tl.fromTo(`#${id}`, { clipPath: "inset(0% 100% 0% 0%)" }, { clipPath: "inset(0% 0% 0% 0%)", duration: letras * passo, ease: `steps(${letras})` }, em);
    mostra(tela, em + letras * passo + 0.02, 0.01);
  };
  // contorno que chama a atenção para um pedaço da tela do app
  const anel = ([x, y, w, h], em, ate) => {
    const id = `a${n++}`;
    cria("#t-tela", `<div id="${id}" class="anel" style="left:${pct(x, 1280)};top:${pct(y, 800)};width:${pct(w, 1280)};height:${pct(h, 800)}"></div>`);
    tl.fromTo(`#${id}`, { opacity: 0, scale: 1.08 }, { opacity: 1, scale: 1, duration: 0.3, ease: "power3.out" }, em);
    tl.to(`#${id}`, { opacity: 0, duration: 0.15 }, ate);
  };
  return { T, mostra, zoom, semZoom, toca, escreve, anel };
}

// aviso curto embaixo do tablet
let nNota = 0;
const nota = (texto, em, ate) => {
  const id = `nt${nNota++}`;
  cria("#palco", `<div id="${id}" class="nota"><span>${texto}</span></div>`);
  tl.fromTo(`#${id}`, { opacity: 0, y: 26 }, { opacity: 1, y: 0, duration: 0.3, ease: "power3.out" }, em);
  tl.to(`#${id}`, { opacity: 0, y: 26, duration: 0.2, ease: "power2.in" }, ate);
};

// ---- celular em pé (1080x2400): o aparelho não cabe inteiro num tamanho legível, então a câmera segue os toques e o texto fica ao lado
function celularDoApp(pasta, primeira) {
  const LARG = 1080, ALT = 2400, EIXO = 610;
  const T = aparelho("#mundo", { id: "t", tipo: "celular", telas: [["ini", `${pasta}/${primeira}.jpg`]], x: 0, y: 0, w: 1000, barra: false });
  const k = T.tela.w / LARG;
  let ty = 0, s = 1, n = 0;
  const mira = (py, esc) => {
    s = esc;
    ty = T.h * s < 850 ? 622 - (T.h * s) / 2 : Math.min(196, Math.max(1052 - T.h * s, 622 - (T.tela.y + py * k) * s));
    return { x: EIXO - 500 * s, y: ty, scale: s };
  };
  let livre = 0; // um movimento de câmera só começa quando o anterior termina
  const foco = (py, em, esc = s, dur = 0.65) => {
    const ini = Math.max(em, livre);
    livre = ini + dur;
    tl.to("#mundo", { ...mira(py, esc), duration: dur, ease: "power2.inOut" }, ini);
  };
  const inteiro = (em, dur = 0.55) => foco(ALT / 2, em, 0.402, dur);
  gsap.set("#mundo", mira(ALT / 2, 0.402));
  tl.fromTo("#t", { y: 2600 }, { y: 0, duration: 0.7, ease: "power3.out" }, b(2) - 0.35);
  // a tela coberta some: dezenas de capturas empilhadas estouram a memória de imagens do navegador na renderização
  let atras = "#t-ini";
  const mostra = (tela, em, dur = 0.2) => {
    const id = `s${n++}`;
    cria("#t-tela", `<img id="${id}" class="cheio" src="${IMG}${pasta}/${tela}.jpg" alt="" style="opacity:0">`);
    tl.to(`#${id}`, { opacity: 1, duration: dur, ease: "power1.out" }, em);
    tl.set(atras, { opacity: 0 }, em + dur + 0.02);
    atras = `#${id}`;
  };
  // toca num ponto da tela; se ele estiver fora do quadro (ou rente à borda), a câmera vai antes e só então o cursor anda
  const toca = (px, py, em, abre, anda = 0.75) => {
    const de = ((165 - ty) / s - T.tela.y) / k, ate = ((1080 - ty) / s - T.tela.y) / k;
    if (py < de + 110 || py > ate - 150) foco(py, em - anda - 0.7, s, 0.65);
    const id = `o${n++}`;
    mouse(T.ponto(px, py, LARG), em - anda - 0.06, anda);
    clique(em);
    cria("#t-tela", `<div id="${id}" class="onda" style="left:${pct(px, LARG)};top:${pct(py, ALT)};width:13%;padding-top:13%;margin:-6.5% 0 0 -6.5%"></div>`);
    tl.fromTo(`#${id}`, { opacity: 0.6, scale: 0.3 }, { opacity: 0, scale: 1.4, duration: 0.6, ease: "power1.out", immediateRender: false }, em);
    som("click", em, 0.42);
    if (abre) mostra(abre, em + 0.25);
  };
  const escreve = (tela, [x, y, w, h], letras, em, passo = 0.06) => {
    const id = `w${n++}`;
    cria("#t-tela", `<div id="${id}" class="digi" style="left:${pct(x, LARG)};top:${pct(y, ALT)};width:${pct(w, LARG)};height:${pct(h, ALT)}"><img src="${IMG}${pasta}/${tela}.jpg" alt="" style="left:${pct(-x, w)};top:${pct(-y, h)};width:${pct(LARG, w)};height:${pct(ALT, h)}"></div>`);
    tl.fromTo(`#${id}`, { clipPath: "inset(0% 100% 0% 0%)" }, { clipPath: "inset(0% 0% 0% 0%)", duration: letras * passo, ease: `steps(${letras})` }, em);
    mostra(tela, em + letras * passo + 0.02, 0.01);
    tl.set(`#${id}`, { opacity: 0 }, em + letras * passo + 0.06);
  };
  const anel = ([x, y, w, h], em, ate) => {
    const id = `a${n++}`;
    cria("#t-tela", `<div id="${id}" class="anel" style="border-width:8px;left:${pct(x, LARG)};top:${pct(y, ALT)};width:${pct(w, LARG)};height:${pct(h, ALT)}"></div>`);
    tl.fromTo(`#${id}`, { opacity: 0, scale: 1.05 }, { opacity: 1, scale: 1, duration: 0.3, ease: "power3.out" }, em);
    tl.to(`#${id}`, { opacity: 0, duration: 0.15 }, ate);
  };
  return { T, mostra, foco, inteiro, toca, escreve, anel };
}

// texto ao lado do celular; aviso: a tarja das cenas simuladas
let nLado = 0;
const aoLado = (texto, em, ate) => {
  const id = `ld${nLado++}`;
  cria("#palco", `<div id="${id}" class="lado"><p>${texto}</p></div>`);
  tl.fromTo(`#${id}`, { opacity: 0, x: 24 }, { opacity: 1, x: 0, duration: 0.3, ease: "power3.out" }, em);
  tl.to(`#${id}`, { opacity: 0, duration: 0.18, ease: "power2.in" }, ate);
};
const simulado = (em, ate, texto = "Simulação com dados fictícios: nada foi enviado") => {
  cria("#palco", `<div id="simul" class="simul">${texto}</div>`);
  surge("#simul", em);
  tl.to("#simul", { opacity: 0, duration: 0.18 }, ate);
};
