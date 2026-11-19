/* La página que sale cuando builtalist.com no carga y no hay nada guardado (server.errorPath).
   «Probar otra vez» vuelve a la web; si sigue sin red, Capacitor vuelve a traer aquí. */
(function () {
  var WEB = "https://builtalist.com/";
  var en = String(navigator.language || "es").toLowerCase().indexOf("es") !== 0;
  if (en) {
    document.documentElement.lang = "en";
    document.getElementById("titulo").textContent = "No connection";
    document.getElementById("texto").textContent = "The first time, Builtalist needs to download the map. Connect and try again. After that it also opens offline, with what you have already seen.";
    document.getElementById("otra").textContent = "Try again";
  }
  document.getElementById("otra").addEventListener("click", function () {
    document.getElementById("nota").textContent = en ? "Opening…" : "Abriendo…";
    location.href = WEB;
  });
})();
