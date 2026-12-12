/* =====================================================================================
   Builtalist · lo propio de la app (iPhone y Android).

   Lo inyecta la app al empezar cada página de builtalist.com (ViewController.swift en iOS,
   MainActivity.kt en Android); no está en la web ni se publica con ella. Delante va
   window.__BT_APP_CONFIG, que escribe la app.

   Qué hace, sin tocar la web:
     · window.BuiltalistApp y la clase bt-app en <html>: la web sabe que está dentro de la app
       (para esconder lo que no toca aquí, como «Instalar en el móvil» o el enlace de Ko-fi).
     · navigator.geolocation va por la app: un solo permiso, el de iOS, con su texto, en vez de
       dos (el de la app y el de WebKit, que además vuelve a preguntar cada día). Y mientras hay
       una guía en marcha, la posición sigue llegando con la pantalla apagada.
     · navigator.permissions.query({name: "geolocation"}) contesta lo que sabe la app.
     · navigator.wakeLock (la guía lo pide al empezar y lo suelta al acabar) avisa además a la app
       de que hay una guía en marcha.
     · navigator.share: el de WebKit ya abre la hoja del sistema; solo si faltara, se usa el de la app.
     · Los mandos de la pantalla de bloqueo los pone WebKit con navigator.mediaSession. Si esta
       compilación lleva mandosNativos, los pone la app (por si en algún iOS fallaran los de WebKit).
       En Android siempre los pone la app: su WebView no tiene navigator.mediaSession, y aquí se
       pone uno que solo recoge lo que dice la web.
   ===================================================================================== */
(function () {
  "use strict";
  if (window.__btApp) return;
  if (location.protocol !== "https:" || location.hostname !== "builtalist.com") return;
  window.__btApp = true;

  var CONFIG = window.__BT_APP_CONFIG || {};
  var PLUGIN = "Builtalist";
  // «ios» o «android»: lo dice Capacitor (su guion va antes que este); si no, la configuración de la app.
  var PLATAFORMA = (function () {
    try {
      var c = window.Capacitor;
      var p = c && typeof c.getPlatform === "function" ? c.getPlatform() : "";
      if (p === "ios" || p === "android") return p;
    } catch (e) {}
    return CONFIG.plataforma === "android" ? "android" : "ios";
  })();

  function puente() { return window.Capacitor; }
  function nativo(metodo, opciones) {
    var c = puente();
    if (!c || typeof c.nativePromise !== "function") return Promise.reject(new Error("Sin puente con la app"));
    return c.nativePromise(PLUGIN, metodo, opciones || {});
  }
  function escuchar(plugin, evento, fn) {
    var c = puente();
    if (!c || typeof c.addListener !== "function") return null;
    return c.addListener(plugin, evento, fn);
  }
  function definir(obj, nombre, valor) {
    try {
      Object.defineProperty(obj, nombre, { value: valor, configurable: true, writable: true, enumerable: true });
      return true;
    } catch (e) {
      try { obj[nombre] = valor; return obj[nombre] === valor; } catch (e2) { return false; }
    }
  }

  /* ---------- 1. La web sabe que está en la app ---------- */
  var guiaActiva = false;
  var app = {
    plataforma: PLATAFORMA,
    version: String(CONFIG.version || "1"),
    compilacion: String(CONFIG.compilacion || "1"),
    /** Para la web, si algún día quiere decirlo ella: true al empezar una guía, false al acabar. */
    guia: function (on) { marcarGuia(!!on); },
    estado: function () { return nativo("estado"); }
  };
  try { Object.defineProperty(window, "BuiltalistApp", { value: Object.freeze(app), configurable: false, writable: false }); }
  catch (e) { window.BuiltalistApp = app; }
  function marcarClase() {
    var raiz = document.documentElement;
    if (raiz && raiz.classList) { raiz.classList.add("bt-app"); raiz.classList.add("bt-app-" + PLATAFORMA); return true; }
    return false;
  }
  if (!marcarClase()) document.addEventListener("DOMContentLoaded", marcarClase, { once: true });

  function marcarGuia(on) {
    if (on === guiaActiva) return;
    guiaActiva = on;
    nativo("guia", { activa: on }).catch(function () {});
  }

  /* ---------- 2. La posición, por la app ---------- */
  var geo = navigator.geolocation;
  if (geo) {
    var ERR = { PERMISSION_DENIED: 1, POSITION_UNAVAILABLE: 2, TIMEOUT: 3 };
    var vigilantes = {};
    var siguiente = 1;
    var oyendo = false;

    var aPosicion = function (p) {
      var c = {
        latitude: p.lat, longitude: p.lng, accuracy: p.precision,
        altitude: p.altitud != null ? p.altitud : null,
        altitudeAccuracy: p.precisionAltitud != null ? p.precisionAltitud : null,
        heading: p.rumbo != null ? p.rumbo : null,
        speed: p.velocidad != null ? p.velocidad : null
      };
      c.toJSON = function () { var o = {}; for (var k in c) { if (k !== "toJSON") o[k] = c[k]; } return o; };
      var pos = { coords: c, timestamp: Math.round(p.t || Date.now()) };
      pos.toJSON = function () { return { coords: c.toJSON(), timestamp: pos.timestamp }; };
      return pos;
    };
    var aError = function (codigo, mensaje) {
      var n = parseInt(codigo, 10);
      if (n !== 1 && n !== 3) n = 2;
      var e = { code: n, message: String(mensaje || "") };
      for (var k in ERR) e[k] = ERR[k];
      return e;
    };
    var algunoPreciso = function () {
      for (var k in vigilantes) { if (vigilantes[k].precisa) return true; }
      return false;
    };
    var asegurarOyentes = function () {
      if (oyendo) return;
      oyendo = true;
      escuchar(PLUGIN, "posicion", function (p) {
        var pos = aPosicion(p);
        Object.keys(vigilantes).forEach(function (k) {
          var v = vigilantes[k];
          if (v && typeof v.ok === "function") { try { v.ok(pos); } catch (e) { setTimeout(function () { throw e; }); } }
        });
      });
      escuchar(PLUGIN, "posicionError", function (d) {
        var err = aError(d && d.codigo, d && d.mensaje);
        Object.keys(vigilantes).forEach(function (k) {
          var v = vigilantes[k];
          if (v && typeof v.fallo === "function") { try { v.fallo(err); } catch (e) { setTimeout(function () { throw e; }); } }
        });
      });
    };

    definir(geo, "getCurrentPosition", function (ok, fallo, op) {
      op = op || {};
      var plazo = (typeof op.timeout === "number" && isFinite(op.timeout)) ? Math.max(0, op.timeout) : null;
      var edad = (typeof op.maximumAge === "number" && isFinite(op.maximumAge)) ? Math.max(0, op.maximumAge) : 0;
      nativo("posicionUna", { precisa: !!op.enableHighAccuracy, edadMax: edad, plazo: plazo }).then(
        function (p) { if (typeof ok === "function") ok(aPosicion(p)); },
        function (e) { if (typeof fallo === "function") fallo(aError(e && e.code, e && e.message)); }
      );
    });

    definir(geo, "watchPosition", function (ok, fallo, op) {
      op = op || {};
      var id = siguiente++;
      vigilantes[id] = { ok: ok, fallo: fallo, precisa: !!op.enableHighAccuracy };
      asegurarOyentes();
      nativo("posicionVigilar", { precisa: algunoPreciso() }).catch(function (e) {
        var v = vigilantes[id];
        if (v && typeof v.fallo === "function") v.fallo(aError(e && e.code, e && e.message));
      });
      return id;
    });

    definir(geo, "clearWatch", function (id) {
      if (!vigilantes[id]) return;
      delete vigilantes[id];
      if (!Object.keys(vigilantes).length) nativo("posicionParar").catch(function () {});
      else nativo("posicionVigilar", { precisa: algunoPreciso() }).catch(function () {});
    });

    // permissions.query de la posición: lo que sabe la app (la web enciende el punto azul si ya hay permiso).
    var permisoDeLaApp = function () {
      return nativo("posicionPermiso").then(function (r) {
        return { name: "geolocation", state: (r && r.estado) || "prompt", onchange: null,
                 addEventListener: function () {}, removeEventListener: function () {}, dispatchEvent: function () { return false; } };
      });
    };
    if (navigator.permissions && typeof navigator.permissions.query === "function") {
      var consultaOriginal = navigator.permissions.query.bind(navigator.permissions);
      definir(navigator.permissions, "query", function (d) {
        if (d && d.name === "geolocation") return permisoDeLaApp().catch(function () { return consultaOriginal(d); });
        return consultaOriginal(d);
      });
    } else {
      try {
        Object.defineProperty(navigator, "permissions", { configurable: true, value: {
          query: function (d) {
            if (d && d.name === "geolocation") return permisoDeLaApp();
            return Promise.reject(new TypeError("Unsupported permission"));
          }
        } });
      } catch (e) {}
    }
  }

  /* ---------- 3. Guía en marcha: el wakeLock de la guía avisa a la app ----------
     La guía pide la pantalla encendida al empezar (pantalla(true) en ui2/guias.js) y la suelta al
     acabar. Se deja que WebKit la tenga encendida, como en el navegador, y además se le dice a la
     app que hay guía, para que la posición siga con la pantalla apagada. Al ocultarse la página,
     WebKit suelta solo el cerrojo; eso no apaga la guía. La apaga soltarlo a propósito, o volver a
     la página sin que la guía lo pida otra vez. */
  var wl = navigator.wakeLock;
  if (wl && typeof wl.request === "function") {
    var pedirOriginal = wl.request.bind(wl);
    var vivos = 0;
    var desdeVisible = 0;
    var pedidoTrasVolver = false;
    definir(wl, "request", function (tipo) {
      pedidoTrasVolver = true;
      marcarGuia(true);
      return pedirOriginal(tipo).then(function (s) {
        vivos++;
        var soltarOriginal = s.release.bind(s);
        var soltado = false;
        definir(s, "release", function () {
          if (!soltado) {
            soltado = true;
            vivos = Math.max(0, vivos - 1);
            if (vivos === 0 && document.visibilityState === "visible") marcarGuia(false);
          }
          return soltarOriginal();
        });
        s.addEventListener("release", function () { if (!soltado) { soltado = true; vivos = Math.max(0, vivos - 1); } });
        return s;
      });
    });
    document.addEventListener("visibilitychange", function () {
      if (document.visibilityState !== "visible" || !guiaActiva) return;
      pedidoTrasVolver = false;
      var este = ++desdeVisible;
      setTimeout(function () {
        if (este === desdeVisible && !pedidoTrasVolver && vivos === 0) marcarGuia(false);
      }, 4000);
    });
  }

  /* ---------- 4. Compartir: el de WebKit; el de la app solo si faltara ---------- */
  if (typeof navigator.share !== "function") {
    var compartir = function (datos) {
      datos = datos || {};
      var op = {};
      if (datos.title) op.title = String(datos.title);
      if (datos.text) op.text = String(datos.text);
      if (datos.url) { try { op.url = new URL(String(datos.url), location.href).href; } catch (e) { op.url = String(datos.url); } }
      var c = puente();
      if (!c || typeof c.nativePromise !== "function") return Promise.reject(new DOMException("Share unavailable", "NotAllowedError"));
      return c.nativePromise("Share", "share", op).then(function () { return undefined; }, function (e) {
        throw new DOMException((e && e.message) || "Share canceled", "AbortError");
      });
    };
    definir(navigator, "share", compartir);
    definir(navigator, "canShare", function (d) { return !!(d && (d.url || d.text || d.title)); });
  }

  /* ---------- 5. Mandos de la pantalla de bloqueo hechos por la app (solo con mandosNativos) ---------- */
  var ms = navigator.mediaSession;
  // El WebView de Android no tiene Media Session: uno que solo guarda lo que dice la web (los mandos los hace la app).
  if (!ms && PLATAFORMA === "android" && CONFIG.mandosNativos) {
    ms = { metadata: null, playbackState: "none", setActionHandler: function () {}, setPositionState: function () {} };
    try { Object.defineProperty(navigator, "mediaSession", { configurable: true, enumerable: true, value: ms }); }
    catch (e) { ms = null; }
    if (ms && typeof window.MediaMetadata !== "function") {
      window.MediaMetadata = function MediaMetadata(d) {
        d = d || {};
        this.title = String(d.title || "");
        this.artist = String(d.artist || "");
        this.album = String(d.album || "");
        this.artwork = Array.isArray(d.artwork) ? d.artwork.slice() : [];
      };
    }
  }
  if (CONFIG.mandosNativos && ms && typeof ms.setActionHandler === "function") {
    var manejadores = {};
    var setOriginal = ms.setActionHandler.bind(ms);
    var mandar = function () {
      var acciones = Object.keys(manejadores).filter(function (k) { return typeof manejadores[k] === "function"; });
      nativo("mandos", { acciones: acciones }).catch(function () {});
    };
    definir(ms, "setActionHandler", function (accion, fn) {
      manejadores[accion] = fn || null;
      // A WebKit no se le dan: si en algún iOS pusiera también los suyos, «siguiente» saltaría dos capítulos.
      try { setOriginal(accion, null); } catch (e) {}
      mandar();
    });
    escuchar(PLUGIN, "mando", function (d) {
      var f = d && manejadores[d.accion];
      if (typeof f === "function") { try { f({ action: d.accion }); } catch (e) {} }
    });

    var activo = null;
    var ultimo = 0;
    var contar = function (forzar) {
      var a = activo;
      if (!a) return;
      var ahora = Date.now();
      if (!forzar && ahora - ultimo < 1000) return;
      ultimo = ahora;
      var meta = ms.metadata || {};
      nativo("sonido", {
        titulo: meta.title || document.title || "Builtalist",
        album: meta.album || "",
        artista: meta.artist || "Builtalist",
        duracion: isFinite(a.duration) ? a.duration : 0,
        posicion: a.currentTime || 0,
        sonando: !a.paused && !a.ended
      }).catch(function () {});
    };
    var protoPlay = HTMLMediaElement.prototype.play;
    HTMLMediaElement.prototype.play = function () {
      var el = this;
      if (el.tagName === "AUDIO" && !el.__btOido) {
        el.__btOido = true;
        ["play", "playing", "pause", "ended", "durationchange", "seeked"].forEach(function (n) {
          el.addEventListener(n, function () { activo = el; contar(true); });
        });
        el.addEventListener("timeupdate", function () { if (activo === el) contar(false); });
      }
      if (el.tagName === "AUDIO") activo = el;
      return protoPlay.apply(el, arguments);
    };
  }
})();
