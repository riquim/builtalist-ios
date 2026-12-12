// Lo que mete prueba_guia.sh en la página antes de apagar la pantalla: cada posición, cada play() y evento de los audios,
// la visibilidad, los eventos freeze/resume de la página y un latido cada 15 s, por console.log (Capacitor/Console en logcat).
(function () {
  if (window.__btReg) return "ya";
  window.__btReg = true;
  const log = (...a) => console.log("BTPRUEBA", new Date().toISOString().slice(11, 23), ...a);
  document.addEventListener("visibilitychange", () => log("visibilidad", document.visibilityState), true);
  document.addEventListener("freeze", () => log("CONGELADA"), true);
  document.addEventListener("resume", () => log("DESCONGELADA"), true);
  const vistos = new WeakSet();
  const oir = (a) => {
    if (vistos.has(a)) return; vistos.add(a);
    ["play", "playing", "pause", "ended", "error", "stalled", "waiting"].forEach((n) =>
      a.addEventListener(n, () => log("audio", n, (a.currentSrc || a.src || "").split("/").pop().slice(0, 45), a.currentTime.toFixed(1))));
  };
  const play = HTMLMediaElement.prototype.play;
  HTMLMediaElement.prototype.play = function () { oir(this); log("play()", (this.src || "").split("/").pop().slice(0, 45)); return play.apply(this, arguments); };
  window.Capacitor.addListener("Builtalist", "posicion", (p) => log("posicion", p.lat.toFixed(5), p.lng.toFixed(5), "prec", Math.round(p.precision)));
  setInterval(() => log("latido", document.visibilityState), 15000);
  log("registro puesto");
  return "ok";
})();
