/* La página que sale cuando builtalist.com no carga y no hay nada guardado (server.errorPath).
   "Try again" vuelve a la web; si sigue sin red, Capacitor vuelve a traer aquí. En inglés, y en español con el móvil en
   español, catalán, gallego o euskera, como la web. */
(function () {
  var WEB = "https://builtalist.com/";
  var es = /^(es|ca|gl|eu)\b/i.test(navigator.language || "");
  if (es) {
    document.documentElement.lang = "es";
    document.getElementById("titulo").textContent = "No hay conexión";
    document.getElementById("texto").textContent = "La primera vez, Builtalist tiene que bajarse el mapa. Conéctate y vuelve a probar. Después se abre también sin cobertura, con lo que ya hayas visto.";
    document.getElementById("otra").textContent = "Probar otra vez";
  }
  document.getElementById("otra").addEventListener("click", function () {
    document.getElementById("nota").textContent = es ? "Abriendo…" : "Opening…";
    location.href = WEB;
  });
})();
