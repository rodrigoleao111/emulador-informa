// Um player só para todos os vídeos da página. Cada cartão de ".videos" é um link para o próprio arquivo, então funciona também sem JavaScript.
// Com <video data-enderecos>, cada vídeo ganha endereço próprio (#medicao). O passo a passo em texto ([data-passos]) acompanha o vídeo escolhido.
(function () {
  var player = document.getElementById("player");
  var cartoes = Array.prototype.slice.call(document.querySelectorAll(".videos a"));
  var passos = Array.prototype.slice.call(document.querySelectorAll("[data-passos]"));
  var comEndereco = player.hasAttribute("data-enderecos");

  function nome(cartao) { return cartao.getAttribute("href").replace(/^.*\//, "").replace(/\.mp4$/, ""); }

  function mostrarPassos(cartao) {
    passos.forEach(function (p) { p.hidden = p.getAttribute("data-passos") !== nome(cartao); });
  }

  function escolher(cartao) {
    cartoes.forEach(function (c) { c.removeAttribute("aria-current"); });
    cartao.setAttribute("aria-current", "true");
    player.poster = cartao.querySelector("img").getAttribute("src");
    player.setAttribute("aria-label", cartao.querySelector("strong").textContent);
    player.src = cartao.getAttribute("href");
    mostrarPassos(cartao);
  }

  function irParaPlayer() { player.scrollIntoView({ block: "nearest" }); }

  // Quem chega por um link direto encontra o vídeo escolhido e parado: nada é baixado antes do play.
  function abrirDoEndereco() {
    var cartao = cartoes.filter(function (c) { return "#" + nome(c) === location.hash; })[0];
    if (cartao) { escolher(cartao); irParaPlayer(); }
    return !!cartao;
  }

  cartoes.forEach(function (cartao) {
    cartao.addEventListener("click", function (e) {
      if (e.ctrlKey || e.shiftKey || e.metaKey) return;
      e.preventDefault();
      escolher(cartao);
      if (comEndereco) history.replaceState(null, "", "#" + nome(cartao));
      player.play();
      irParaPlayer();
    });
  });

  if (comEndereco) {
    if (!abrirDoEndereco()) mostrarPassos(cartoes[0]);
    window.addEventListener("hashchange", abrirDoEndereco);
  }
})();
