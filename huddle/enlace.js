"use strict";

const VERSION = "1.16.0";
const ACTUALIZADOR = "huddle_actualizador";
const ENLACE = Object.freeze({
  pingMs: 30000,
  silencioMs: 90000,
  esperaMinMs: 1000,
  esperaMaxMs: 60000,
  estableMs: 60000,
  mensajeMaximo: 131072,
  billeteMaximo: 160,
  binarioMaximo: 32784,
  traficoMaximo: 213344,
  colaMaxima: 65536,
  pong: "pong"
});

const ESPERAS_CIERRE = Object.freeze({
  4003: 45000,
  4004: 45000,
  4008: 60000,
  4029: 3600000
});

function esperaCierre(codigo) {
  return Object.prototype.hasOwnProperty.call(ESPERAS_CIERRE, codigo) ? ESPERAS_CIERRE[codigo] : 0;
}

function esperaCon(intento, azar) {
  const techo = Math.min(ENLACE.esperaMaxMs, ENLACE.esperaMinMs * Math.pow(2, Math.min(intento, 16)));
  return Math.round(techo / 2 + (azar() * techo) / 2);
}

function textoDe(nombre, args) {
  if (nombre === "message") {
    const a = args[0];
    if (args[1] === true) return null;
    if (typeof a === "string") return a;
    if (a && typeof a.toString === "function" && typeof a.byteLength === "number") return a.toString("utf8");
    return null;
  }
  if (nombre === "close") return typeof args[0] === "number" ? args[0] : 1006;
  return null;
}

function escuchar(socket, nombre, fn) {
  socket.on(nombre, (...args) => fn(textoDe(nombre, args)));
}

function crearEnlace(e) {
  let socket = null;
  let abierto = false;
  let parado = false;
  let intento = 0;
  let abiertoEn = 0;
  let ultimo = 0;
  let latido = null;
  let reconexion = null;

  function cancelarLatido() {
    if (latido !== null) e.cancelar(latido);
    latido = null;
  }

  function programarReconexion(ms) {
    if (parado) return;
    if (reconexion !== null) e.cancelar(reconexion);
    reconexion = e.programar(() => {
      reconexion = null;
      if (!parado && !socket) e.pedirBillete();
    }, ms);
  }

  function soltar(s) {
    try {
      if (typeof s.terminate === "function") s.terminate();
      else s.close(1000);
    } catch (fallo) {
      e.registrar("soltar", String(fallo));
    }
  }

  function caer(motivo, minimo) {
    cancelarLatido();
    const s = socket;
    socket = null;
    if (s) soltar(s);
    if (abiertoEn && e.ahora() - abiertoEn >= ENLACE.estableMs) intento = 0;
    abiertoEn = 0;
    if (abierto) {
      abierto = false;
      e.alCerrar(motivo);
    }
    programarReconexion(Math.max(esperaCon(intento, e.azar), minimo || 0));
    intento += 1;
  }

  function revisar() {
    latido = null;
    if (!socket || !abierto) return;
    if (e.ahora() - ultimo > ENLACE.silencioMs) {
      caer("silencio");
      return;
    }
    try {
      socket.ping();
    } catch (fallo) {
      caer("ping");
      return;
    }
    latido = e.programar(revisar, ENLACE.pingMs);
  }

  return {
    abrir(url, billete) {
      if (parado || socket) return;
      if (reconexion !== null) e.cancelar(reconexion);
      reconexion = null;
      let s;
      try {
        s = e.crear(url, billete);
      } catch (fallo) {
        e.registrar("crear", String(fallo));
        caer("crear");
        return;
      }
      socket = s;
      ultimo = e.ahora();
      const actual = () => socket === s;
      escuchar(s, "open", () => {
        if (!actual()) return;
        abierto = true;
        abiertoEn = e.ahora();
        ultimo = abiertoEn;
        cancelarLatido();
        latido = e.programar(revisar, ENLACE.pingMs);
        e.alAbrir();
      });
      escuchar(s, "message", (texto) => {
        if (!actual()) return;
        ultimo = e.ahora();
        if (texto === null || texto === ENLACE.pong || texto.length > ENLACE.mensajeMaximo) return;
        e.alRecibir(texto);
      });
      escuchar(s, "pong", () => {
        if (actual()) ultimo = e.ahora();
      });
      escuchar(s, "close", (codigo) => {
        if (!actual()) return;
        caer(`cierre:${codigo}`, esperaCierre(codigo));
      });
      escuchar(s, "error", () => {
        if (actual()) caer("error");
      });
    },
    esperar(ms) {
      if (socket) return;
      const base = Math.max(0, Math.min(Number(ms) || 0, 3600000));
      programarReconexion(base > 0 ? base + Math.round(e.azar() * Math.min(base, 30000)) : esperaCon(intento++, e.azar));
    },
    enviar(texto) {
      if (!socket || !abierto || typeof texto !== "string" || texto.length > ENLACE.mensajeMaximo) return false;
      try {
        socket.send(texto);
        return true;
      } catch (fallo) {
        caer("enviar");
        return false;
      }
    },
    enviarSonda(texto) {
      if (!socket || !abierto || typeof texto !== "string" || texto.length > ENLACE.mensajeMaximo || socket.bufferedAmount > ENLACE.colaMaxima) return false;
      try {
        socket.send(texto);
        return true;
      } catch (fallo) {
        e.registrar("sonda", String(fallo));
        return false;
      }
    },
    enviarBinario(base64, maximo = ENLACE.binarioMaximo) {
      if (!socket || !abierto || typeof base64 !== "string" || base64.length > maximo || !/^[A-Za-z0-9+/]+={0,2}$/.test(base64)) return false;
      if (socket.bufferedAmount > ENLACE.colaMaxima) return true;
      try {
        socket.send(Buffer.from(base64, "base64"));
        return true;
      } catch (fallo) {
        caer("enviar");
        return false;
      }
    },
    reabrir() {
      if (socket) caer("reabrir");
    },
    parar() {
      parado = true;
      if (reconexion !== null) e.cancelar(reconexion);
      reconexion = null;
      cancelarLatido();
      const s = socket;
      socket = null;
      abierto = false;
      if (s) soltar(s);
    },
    estado() {
      return { abierto, intento, conectando: socket !== null && !abierto };
    }
  };
}

function cargarWs(ruta) {
  try {
    return require(ruta);
  } catch (fallo) {
    return null;
  }
}

function esBillete(texto) {
  return typeof texto === "string" && texto.length <= ENLACE.billeteMaximo && /^[A-Za-z0-9_-]+\.[0-9]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(texto);
}

function responderVida(entero) {
  on("huddle:actualizador:pregunta", (n) => {
    if (GetInvokingResource() === ACTUALIZADOR) emit("huddle:actualizador:respuesta", JSON.stringify({ n, de: "node", v: VERSION, vivo: entero() }));
  });
}

function medirProceso(proceso, so) {
  const total = so.totalmem();
  const limite = typeof proceso.constrainedMemory === "function" ? Number(proceso.constrainedMemory()) : 0;
  const conLimite = limite > 0 && limite < total;
  const libre = typeof proceso.availableMemory === "function" ? Number(proceso.availableMemory()) : so.freemem();
  return [proceso.memoryUsage.rss(), conLimite ? limite : total, Math.min(libre, conLimite ? limite : total), Math.floor(proceso.uptime())];
}

function responderSonda(propio) {
  on("huddle:sonda:mide", () => {
    if (!propio()) return;
    try {
      emit("huddle:sonda:medida", ...medirProceso(process, require("os")));
    } catch (fallo) {
      emit("huddle:sonda:medida");
    }
  });
}

function arrancar() {
  const recurso = GetCurrentResourceName();
  let entero = false;
  const propio = () => {
    const quien = GetInvokingResource();
    return !quien || quien === recurso;
  };
  responderVida(() => entero);
  responderSonda(propio);
  if (GetConvar("huddle_enlace", "auto") === "http") {
    entero = true;
    return;
  }
  const Ws = cargarWs(`${GetResourcePath(recurso)}/vendor/ws/lib/websocket.js`);
  if (!Ws) {
    emit("huddle:enlace:estado", "sin_ws");
    return;
  }
  const enlace = crearEnlace({
    crear: (url, billete) => new Ws(url, { handshakeTimeout: 10000, maxPayload: ENLACE.mensajeMaximo, perMessageDeflate: false, followRedirects: false, headers: { authorization: `Bearer ${billete}` } }),
    ahora: () => Date.now(),
    programar: (fn, ms) => setTimeout(fn, ms),
    cancelar: (t) => clearTimeout(t),
    azar: Math.random,
    pedirBillete: () => emit("huddle:enlace:billete"),
    alAbrir: () => emit("huddle:enlace:estado", "abierto"),
    alCerrar: (motivo) => emit("huddle:enlace:estado", "cerrado", motivo),
    alRecibir: (texto) => emit("huddle:enlace:recibido", texto),
    registrar: () => undefined
  });
  on("huddle:enlace:abrir", (url, billete) => {
    if (propio() && typeof url === "string" && /^wss?:\/\/[^?#]+$/.test(url) && esBillete(billete)) enlace.abrir(url, billete);
  });
  on("huddle:enlace:esperar", (ms) => {
    if (propio()) enlace.esperar(ms);
  });
  on("huddle:enlace:enviar", (texto) => {
    if (propio() && !enlace.enviar(texto)) emit("huddle:enlace:estado", "cerrado", "enviar");
  });
  on("huddle:enlace:sonda", (texto) => {
    if (propio()) enlace.enviarSonda(texto);
  });
  on("huddle:enlace:binario", (base64) => {
    if (propio()) enlace.enviarBinario(base64);
  });
  on("huddle:enlace:trafico", (base64) => {
    if (propio()) enlace.enviarBinario(base64, ENLACE.traficoMaximo);
  });
  on("huddle:enlace:caido", () => {
    if (propio()) enlace.reabrir();
  });
  on("onResourceStop", (nombre) => {
    if (nombre === recurso) enlace.parar();
  });
  setTimeout(() => emit("huddle:enlace:billete"), 2000);
  entero = true;
}

if (typeof GetCurrentResourceName === "function" && typeof on === "function" && typeof emit === "function") arrancar();
if (typeof module === "object" && module && module.exports) module.exports = { crearEnlace, esperaCon, esperaCierre, esBillete, medirProceso, ENLACE, VERSION };
