// Refaz as marcas <audio> dos efeitos de um vídeo a partir dos som(...) do script da página: node marcar-sons.mjs ciclo.html
import fs from "node:fs";
import vm from "node:vm";

const arquivo = process.argv[2];
const DURACAO = { click: 0.36, pop: 0.3, whoosh: 0.57 };
let html = fs.readFileSync(arquivo, "utf8");

// roda o script da página sem navegador: gsap e document viram objetos que aceitam qualquer chamada
const nada = () => new Proxy(function () {}, { get: (_, k) => (k === Symbol.toPrimitive ? () => 0 : k === "length" ? 0 : nada()), apply: () => nada(), set: () => true });
const window = {};
const pagina = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]).join("\n");
const pecas = [...html.matchAll(/<script src="(comum\/[^"]+)"/g)].map((m) => fs.readFileSync(new URL(m[1], import.meta.url), "utf8")).join("\n");
vm.runInNewContext(pecas + "\n" + pagina, { gsap: nada(), document: nada(), window });

const livre = Array(6).fill(0); // quando cada trilha fica livre: dois sons não podem se cruzar na mesma
const marcas = window.__sons.sort((a, b) => a[1] - b[1]).map(([nome, em, volume], i) => {
  const t = livre.findIndex((fim) => fim <= em - 0.02);
  livre[t] = em + DURACAO[nome];
  return `      <audio id="som${i + 1}" class="clip" src="comum/som/${nome}.mp3" data-start="${em.toFixed(3)}" data-duration="${DURACAO[nome]}" data-track-index="${12 + t}" data-volume="${volume}"></audio>\n`;
});
html = html.replace(/( *<!-- sons -->\n)(?: *<audio id="som[1-9][^\n]*\n)*/, (_, m) => m + marcas.join(""));
fs.writeFileSync(arquivo, html);
console.log(`${marcas.length} sons`);
