// Peças comuns dos vídeos. O tempo é contado em compassos da trilha (105 bpm, 4 por 4): b(8) é a virada do oitavo compasso.
const COMPASSO = 240 / 105;
const b = (n) => 0.09 + n * COMPASSO;
const tl = gsap.timeline({ paused: true });
const IMG = "comum/img/";

const cria = (pai, html) => {
  const t = document.createElement("template");
  t.innerHTML = html.trim();
  const e = t.content.firstElementChild;
  (typeof pai === "string" ? document.querySelector(pai) : pai).appendChild(e);
  return e;
};
const caixa = (x, y, w, h) => `left:${x}px;top:${y}px;width:${w}px;height:${h}px`;

// ---- aparelhos: medidas das molduras geradas pelo gerar-material.ps1 (largura, altura, canto e tamanho da tela)
const MOLDE = {
  "preta-tablet": [2816, 1856, 128, 128, 2560, 1600],
  "prata-tablet": [2824, 1864, 132, 132, 2560, 1600],
  "azul-informa-tablet": [2800, 1940, 120, 120, 2560, 1600],
  "preta-celular": [1592, 3424, 76, 112, 1440, 3200],
};
const BOTOES = ["carga", "girar", "print", "config", "fechar"];
function aparelho(pai, { id, tipo = "tablet", skin = "preta", telas, x, y, w, barra = true }) {
  const m = MOLDE[`${skin}-${tipo}`];
  const k = w / m[0], h = m[1] * k;
  const [lado, ini, vao, alto] = tipo === "tablet" ? [0.0197, 0.8651, 0.02426, 0.0228] : [0.0679, 0.5536, 0.0839, 0.0857];
  const imgs = telas.map(([n, arq], i) => `<img id="${id}-${n}" class="cheio" src="${IMG}${arq}" alt="" style="opacity:${i ? 0 : 1}">`).join("");
  const bts = !barra ? "" : BOTOES.map((n, i) => {
    const arq = n === "girar" && tipo === "celular" ? "girar-em-pe" : n;
    const cx = `left:${(ini + vao * i) * w}px;top:${-alto * w}px;width:${lado * w}px`;
    return `<img id="${id}-bt-${n}" class="${id}-bt" src="${IMG}btn-${arq}-normal.png" alt="" style="${cx}"><img id="${id}-bs-${n}" src="${IMG}btn-${arq}-sobre.png" alt="" style="${cx};opacity:0">`;
  }).join("");
  cria(pai, `<div id="${id}" class="abs" style="${caixa(x, y, w, h)}"><div id="${id}-corpo" class="abs cheio"><img class="cheio" src="${IMG}moldura-${skin}-${tipo}.png" alt=""><div id="${id}-tela" class="tela" style="${caixa(m[2] * k, m[3] * k, m[4] * k, m[5] * k)}">${imgs}</div></div>${bts}</div>`);
  return {
    x, y, w, h,
    tela: { x: x + m[2] * k, y: y + m[3] * k, w: m[4] * k, h: m[5] * k },
    bt: (n) => [x + (ini + vao * BOTOES.indexOf(n) + lado / 2) * w, y + (lado / 2 - alto) * w],
    // ponto da tela do aparelho, em pixels do Android
    ponto: (px, py, larg = tipo === "tablet" ? 1280 : 720) => [x + m[2] * k + (px / larg) * m[4] * k, y + m[3] * k + (py / larg) * m[4] * k],
  };
}
const janela = (pai, id, x, y, w, h, nome, corpo, icone = "icone-tablet.png") =>
  cria(pai, `<div id="${id}" class="janela" style="${caixa(x, y, w, h)}"><div class="barra"${icone ? "" : ' style="padding-left:26px"'}>${icone ? `<img src="${IMG}${icone}" alt="">` : ""}${nome}<svg width="18" height="18" viewBox="0 0 18 18"><path d="M2 2 L16 16 M16 2 L2 16" stroke="#1c2733" stroke-width="1.8" stroke-linecap="round"/></svg></div><div class="corpo">${corpo}</div></div>`);

// ---- texto: palavras que ficam nítidas uma a uma e depois não se mexem mais
const titulo = (pai, id, linhas, x, y, tam, claro = false) =>
  cria(pai, `<h2 id="${id}" class="titulo${claro ? " claro" : ""}" style="left:${x}px;top:${y}px;font-size:${tam}px">${linhas.map((l) => l.split(" ").map((p) => `<span class="p">${p}</span>`).join(" ")).join("<br>")}</h2>`);
const sub = (pai, id, html, x, y, w, claro = false) => cria(pai, `<p id="${id}" class="sub${claro ? " claro" : ""}" style="left:${x}px;top:${y}px;width:${w}px;opacity:0">${html}</p>`);
const palavras = (id, em, passo = 0.08) =>
  tl.fromTo(`${id} .p`, { opacity: 0, filter: "blur(9px)" }, { opacity: 1, filter: "blur(0px)", duration: 0.2, stagger: passo, ease: "power2.out" }, em);
const surge = (sel, em, dur = 0.3) => tl.fromTo(sel, { opacity: 0 }, { opacity: 1, duration: dur, ease: "power2.out" }, em);
const some = (sel, em) => tl.to(sel, { opacity: 0, filter: "blur(10px)", duration: 0.18, ease: "power2.in" }, em);
const troca = (sai, entra, em, dur = 0.12) => { tl.to(sai, { opacity: 0, duration: dur }, em + dur / 2); tl.to(entra, { opacity: 1, duration: dur }, em); };
const fundo = (cor, em, dur = 0.45) => tl.to("#fundo", { backgroundColor: cor, duration: dur, ease: "power2.inOut" }, em);

// ---- câmera: centro (cx, cy) do mundo e escala; a origem do .cam é o canto
const cam = (cx, cy, s) => ({ x: 960 - cx * s, y: 540 - cy * s, scale: s });

// ---- cursor
let onde = [1980, 1130];
const mouse = (para, em, dur = 0.75, de) => {
  // com o ponto de partida informado, o cursor entra em cena ali mesmo, no instante em que começa a andar
  if (de) { onde = de; tl.set("#cursor", { opacity: 1 }, em); }
  tl.fromTo("#cursor", { x: onde[0], y: onde[1] }, { x: para[0], y: para[1], duration: dur, ease: "power3.inOut", immediateRender: false }, em);
  onde = para;
};
const clique = (em) => {
  tl.fromTo("#cursor", { scale: 1 }, { scale: 0.84, duration: 0.07, ease: "power2.in", transformOrigin: "10% 5%", immediateRender: false }, em - 0.07);
  tl.to("#cursor", { scale: 1, duration: 0.16, ease: "power2.out" }, em);
};
const mostraCursor = (em) => tl.set("#cursor", { opacity: 1 }, em);
const escondeCursor = (em) => tl.to("#cursor", { opacity: 0, duration: 0.12 }, em);
cria("#mouse", `<svg id="cursor" viewBox="0 0 52 74"><path d="M4 3 L4 59 L17.5 47 L27 69 L37 64.6 L27.6 43 L46 43 Z" fill="#fff" stroke="#10181f" stroke-width="4" stroke-linejoin="round"/></svg>`);

// ---- digitação gravada no aparelho: 48 quadros, 10 por segundo, da região dos campos (680x330 a partir de 600,120)
const quadrosDaDigitacao = (tela, id) => {
  let h = "";
  for (let i = 1; i <= 48; i++) h += `<img id="tec${i}" src="${IMG}tec/${String(i).padStart(2, "0")}.jpg" alt="" style="left:${(600 / 1280) * 100}%;top:${(120 / 800) * 100}%;width:${(680 / 1280) * 100}%;height:${(330 / 800) * 100}%;opacity:0">`;
  return cria(tela, `<div id="${id}" class="abs cheio">${h}</div>`);
};
const digita = (em, passo = 0.1) => { for (let i = 1; i <= 48; i++) tl.set(`#tec${i}`, { opacity: 1 }, em + (i - 1) * passo); };

// ---- cartão final
function cartaoFinal(em, { linhas, tam = 138, chamada, larg = 660, linha, dur = 0, telas = ["and-home.jpg", "and-fone.jpg"] }) {
  const s = "#fim";
  cria(s, `<div class="abs cheio" style="background:#003b72"></div>`);
  cria(s, `<div id="fdev" class="abs cheio"></div>`);
  cria(s, `<div id="ffone" class="abs cheio"></div>`);
  aparelho("#fdev", { id: "ft", skin: "prata", telas: [["a", telas[0]]], x: 965, y: 236, w: 1240, barra: false });
  aparelho("#ffone", { id: "ff", tipo: "celular", telas: [["a", telas[1]]], x: 1046, y: 160, w: 524, barra: false });
  cria(s, `<div id="fselo" class="selo" style="left:96px;top:170px"><img src="${IMG}logo-informa.png" alt="In Forma"></div>`);
  titulo(s, "ftit", linhas, 90, 396, tam, true);
  cria(s, `<div id="fcham" class="chamada" style="left:96px;top:742px;width:${larg}px;opacity:0">${chamada}</div>`);
  sub(s, "flin", linha, 96, 878, 860, true);
  tl.fromTo("#fdev", { y: 960 }, { y: 0, duration: 0.9, ease: "expo.out" }, em + 0.05);
  tl.fromTo("#ffone", { y: 960 }, { y: 0, duration: 0.9, ease: "expo.out" }, em + 0.05);
  tl.fromTo("#fselo", { clipPath: "inset(0% 100% 0% 0% round 40px)" }, { clipPath: "inset(0% 0% 0% 0% round 40px)", duration: 0.45, ease: "power3.inOut" }, em + 0.1);
  palavras("#ftit", em + 0.45, 0.12);
  tl.fromTo("#fcham", { opacity: 0, scale: 0.9 }, { opacity: 1, scale: 1, duration: 0.35, ease: "back.out(1.4)" }, em + 1.3);
  surge("#flin", em + 1.6);
}
const pronto = () => { window.__timelines = window.__timelines || {}; window.__timelines["main"] = tl; };
