"use strict";

const VERSION = "1.17.0";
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

const TRAZA = Object.freeze({
  maximo: 64 * 1024 * 1024,
  trozoMs: 4,
  descansoMs: 25,
  miraMs: 500,
  profundidad: 64,
  profundidadFunciones: 400,
  funciones: 2000,
  recursos: 40,
  causas: 10,
  lentoUs: 50000,
  largo: 65536
});

const EVENTO = Object.freeze({ empieza: 0, entra: 1, sale: 2, abre: 3, cierra: 4, acaba: 5 });

function lectorMsgpack(b) {
  let i = 0;
  const falta = (n) => {
    if (i + n > b.length) throw new Error("corto");
  };
  const uno = () => {
    falta(1);
    return b[i++];
  };
  const entero = (n, conSigno) => {
    falta(n);
    const grande = n === 8;
    const v = grande ? Number(conSigno ? b.readBigInt64BE(i) : b.readBigUInt64BE(i)) : conSigno ? b.readIntBE(i, n) : b.readUIntBE(i, n);
    i += n;
    return v;
  };
  const texto = (n) => {
    falta(n);
    const v = b.toString("utf8", i, i + Math.min(n, 256));
    i += n;
    return v;
  };
  function numero() {
    const c = uno();
    if (c < 0x80) return c;
    if (c >= 0xe0) return c - 256;
    if (c >= 0xcc && c <= 0xcf) return entero(1 << (c - 0xcc), false);
    if (c >= 0xd0 && c <= 0xd3) return entero(1 << (c - 0xd0), true);
    throw new Error("numero");
  }
  function cadena() {
    const c = uno();
    if (c >= 0xa0 && c <= 0xbf) return texto(c & 31);
    if (c === 0xd9 || c === 0xc4) return texto(entero(1, false));
    if (c === 0xda || c === 0xc5) return texto(entero(2, false));
    if (c === 0xdb || c === 0xc6) return texto(entero(4, false));
    throw new Error("cadena");
  }
  function cuantos(corto, mascara, medio) {
    const c = uno();
    if (c >= corto && c <= corto + mascara) return c & mascara;
    if (c === medio) return entero(2, false);
    if (c === medio + 1) return entero(4, false);
    throw new Error("lista");
  }
  return { numero, cadena, lista: () => cuantos(0x90, 15, 0xdc), mapa: () => cuantos(0x80, 15, 0xde) };
}

function* leerTraza(b, funciones) {
  const l = lectorMsgpack(b);
  const campos = l.mapa();
  const cuentas = new Map();
  const pilas = new Map();
  const ajenas = new Set();
  const inicio = { tick: null, primero: null, ultimo: 0 };
  const total = { ticks: 0, suma: 0, peor: 0, lentos: 0 };
  const hondo = funciones ? TRAZA.profundidadFunciones : TRAZA.profundidad;
  let tick = new Map();
  let vistos = false;

  const cuenta = (pedido) => {
    const nombre = funciones && !cuentas.has(pedido) && cuentas.size >= TRAZA.funciones ? "…" : pedido;
    let c = cuentas.get(nombre);
    if (!c) cuentas.set(nombre, (c = { suma: 0, peor: 0, causas: new Map() }));
    return c;
  };
  const cargar = (de, causa, us) => {
    const c = cuenta(de);
    c.suma += us;
    const clave = cuentas.has(de) ? de : "…";
    tick.set(clave, (tick.get(clave) || 0) + us);
    let x = c.causas.get(causa);
    if (!x) {
      if (c.causas.size >= 2000) return;
      c.causas.set(causa, (x = { n: 0, suma: 0, peor: 0 }));
    }
    x.n += 1;
    x.suma += us;
    x.peor = Math.max(x.peor, us);
  };
  const cerrarTick = (en) => {
    if (inicio.tick === null) return;
    const us = Math.max(0, en - inicio.tick);
    total.ticks += 1;
    total.suma += us;
    total.peor = Math.max(total.peor, us);
    if (us > TRAZA.lentoUs) total.lentos += 1;
    for (const [de, suyo] of tick) {
      const c = cuentas.get(de);
      c.peor = Math.max(c.peor, suyo);
    }
    tick = new Map();
    inicio.tick = null;
  };
  const evento = (quien, que, en, donde, porque) => {
    if (inicio.primero === null) inicio.primero = en;
    inicio.ultimo = Math.max(inicio.ultimo, en);
    if (que === EVENTO.empieza) {
      cerrarTick(en);
      inicio.tick = en;
      return;
    }
    if (que === EVENTO.acaba) {
      cerrarTick(en);
      return;
    }
    if (funciones && (que === EVENTO.entra || donde === "Resource Manager Tick")) ajenas.add(quien);
    if (ajenas.has(quien)) return;
    let pila = pilas.get(quien);
    if (!pila) pilas.set(quien, (pila = []));
    if (que === EVENTO.entra || que === EVENTO.abre) {
      if (pila.length >= hondo) throw new Error("honda");
      const padre = pila[pila.length - 1];
      if (funciones) pila.push({ de: que === EVENTO.abre && !/^Thread\b/.test(donde) ? donde : null, causa: "", en, dentro: 0 });
      else pila.push(que === EVENTO.entra ? { de: donde, causa: porque || "tick", en, dentro: 0 } : { de: padre ? padre.de : null, causa: donde, en, dentro: 0 });
    } else if (que === EVENTO.sale || que === EVENTO.cierra) {
      const x = pila.pop();
      if (!x) return;
      const dura = Math.max(0, en - x.en);
      const padre = pila[pila.length - 1];
      if (padre) padre.dentro += dura;
      if (x.de !== null) cargar(x.de, x.causa, Math.max(0, dura - x.dentro));
    } else throw new Error("evento");
  };

  for (let k = 0; k < campos; k += 1) {
    const clave = l.cadena();
    const n = l.lista();
    if (clave === "ticks") {
      for (let j = 0; j < n; j += 1) {
        l.numero();
        if (j % 512 === 511) yield;
      }
    } else if (clave === "events") {
      vistos = true;
      for (let j = 0; j < n; j += 1) {
        if (l.lista() !== 6) throw new Error("evento");
        const quien = l.numero();
        const que = l.numero();
        const en = l.numero();
        const donde = l.cadena();
        const porque = l.cadena();
        l.numero();
        evento(quien, que, en, donde, porque);
        if (j % 256 === 255) yield;
      }
    } else break;
  }
  if (!vistos || total.ticks === 0) throw new Error("vacia");
  if (funciones && cuentas.size === 0) throw new Error("sin_funciones");
  const ms = (us) => Math.round(us / 10) / 100;
  const orden = [...cuentas].sort((a, b2) => b2[1].suma - a[1].suma);
  yield;
  return {
    s: Math.round((inicio.ultimo - inicio.primero) / 100000) / 10,
    f: total.ticks,
    t: ms(total.suma / total.ticks),
    x: ms(total.peor),
    l: total.lentos,
    o: Math.max(0, orden.length - TRAZA.recursos),
    ...(funciones ? { fr: 1 } : {}),
    r: orden.slice(0, TRAZA.recursos).map(([nombre, c]) => [
      limpiarError(nombre, funciones ? 80 : 64) || "?",
      ms(c.suma / total.ticks),
      ms(c.peor),
      [...(funciones ? [] : c.causas)]
        .sort((a, b2) => b2[1].suma - a[1].suma)
        .slice(0, TRAZA.causas)
        .map(([q, x]) => [limpiarError(q, 80) || "?", x.n, ms(x.suma), ms(x.peor)])
    ])
  };
}

function porTrozos(trabajo, e, listo) {
  const seguir = () => {
    const hasta = e.ahora() + TRAZA.trozoMs;
    try {
      for (;;) {
        const paso = trabajo.next();
        if (paso.done) return listo(paso.value, null);
        if (e.ahora() >= hasta) break;
      }
    } catch (fallo) {
      return listo(null, String((fallo && fallo.message) || fallo));
    }
    e.programar(seguir, TRAZA.descansoMs);
  };
  seguir();
}

function seguirTraza(e, ruta, esperaMs, responder, funciones = false) {
  const fin = e.ahora() + Math.max(0, Math.min(Number(esperaMs) || 0, 120000));
  let antes = -1;
  let hecho = false;
  const acabar = (resumen, fallo) => {
    if (hecho) return;
    hecho = true;
    e.fs.promises.rm(ruta, { force: true }).catch(() => undefined).then(() => responder(resumen, fallo));
  };
  const otra = () => {
    if (e.ahora() >= fin) return acabar(null, "no_legible");
    e.programar(mirar, TRAZA.miraMs);
  };
  const mirar = () => {
    e.fs.promises.stat(ruta).then(
      (x) => {
        if (x.size > TRAZA.maximo) return acabar(null, "grande");
        if (x.size === 0 || x.size !== antes) {
          antes = x.size;
          return otra();
        }
        return e.fs.promises.readFile(ruta).then((b) =>
          porTrozos(leerTraza(b, funciones), e, (resumen, fallo) => {
            if (resumen) return acabar(resumen, null);
            if (fallo !== "corto") return acabar(null, fallo === "sin_funciones" ? fallo : "no_legible");
            antes = -1;
            return otra();
          })
        );
      }
    ).catch(otra);
  };
  mirar();
}

const LIMPIEZA = (() => {
  const MARCA = String.raw`\[(?:enlace|id|correo|ip|host|oculto|dato|ruta|numero)\]`;
  const FIN = String.raw`\.?(?![^\s,;)}\]"'])`;
  const VACIO = String.raw`(?:nil|null|undefined|true|false|yes|no|s[ií]|none|not|is|must|should|cannot|debe|empty|missing|required|invalid|incorrect|wrong|expected|expired|error|failed|string|number|table|boolean|function|incorrect[ao]|inv[aá]lid[ao]|vac[ií][ao]|falta|caducad[ao])${FIN}`;
  const ENLACE_FRASE = String.raw`(?:a|an|the|too|set|unset|already|being|used|stored|short|long|weak|different|deprecated|ready|ok|correct|valid|un|una|la|el|muy|demasiado|obligatori[ao]|necesari[ao]|correct[ao]|in|at|on|for|from|with|and|or|to|by|does|did|has|have|was|are|were|near|field|column|variable|convar|value|when|if|as|line|en|de|del|para|con|por|y|o)${FIN}`;
  const ENTRE = String.raw`(?:\\"(?:(?!\\").)*(?:\\"|$)|"(?:\\.|[^"\\])*\\?(?:"|$)|'(?:\\.|[^'\\])*\\?(?:'|$)|\x60[^\x60]*(?:\x60|$))`;
  const LIBRE = String.raw`(?!["'\x60]?${MARCA}(?:["'\x60\s;,)}\]]|$))(?!${VACIO})`;
  const VALOR = String.raw`${LIBRE}(?:(?:bearer|basic|bot|token|api-?key|key|oauth|digest)\s+)?(?:${ENTRE}|[^\s;"'\x60][^\s;]*)`;
  const CIERRA = String.raw`["'\x60\]\\]{0,3}`;
  const PASE = String.raw`(?:passw(?:or)?d|passphrase|passcode|pwd|contrase[ñn]a)`;
  const CLAVE = String.raw`(?<!expected )(?:${PASE}|secret|token|api[_ -]?key|(?:access|private|secret|license|auth|client|encryption|webhook)[_ -]?(?:key|secret)|clave|authorization|credentials?|webhook)s?(?:[_-]?(?:hash|value|key|\d{1,3}))?`;
  const DENTRO = String.raw`(?:value|args?|source|src|player|user|user_?name|name|id|e-?mail|self|hash(?:ed)?|bcrypt|scrypt|argon2\w*|sha-?\d+|md5|plain(?:_?text)?|text|texto|str|char|varchar|int|integer|uuid|base64|utf-?8|(?:min|max|len(?:gth)?|longitud|m[ií]n|m[aá]x)[:=<>]*\d*|\d{1,3}(?:-\d{1,3})?|optional|opcional|hidden|ocult[ao]|encrypted|cifrad[ao]|confirm\w*|confirmaci[oó]n|repeat|again|repetir|otra|new|old|nuev[ao]|viej[ao]|current|actual|primary|primaria|foreign|for[aá]nea|unique|[uú]nica|duplicad[ao]|[\w@./-]{1,80}\.(?:lua|js|ts|json|sql|cfg)(?::\d+)*)(?:\(\d+(?:,\d+)?\))?(?=\)|$)`;
  const DATO = String.raw`(?<![a-z[])(?:db|mysql)?(?:server|host(?:_?name)?|data source|addr(?:ess)?|endpoint|uid|user(?:[_ ]?(?:name|id))?|usuario|login)${CIERRA}\s*`;
  const LETRA = String.raw`(?:[^\\/:*?"<>|'\x60]|(?<=[A-Za-z])'(?=[A-Za-z]))`;
  const LETRA_JUNTA = String.raw`(?:[^\\/:*?"<>|'\x60\s,;)]|(?<=[A-Za-z])'(?=[A-Za-z]))`;
  const TRAMO = String.raw`(?:${LETRA}{0,120}(?<!\s))?[\\/]`;
  const RAIZ = String.raw`(?:(?<![A-Za-z0-9])[A-Za-z]:[\\/]|(?<![\w:\]\\])\\{2,4}(?=[\w.$-]+\\)|(?<![\w.\]\\/-])[\\/](?:[Hh]ome|[Uu]sers|[Uu]suarios|root|etc|app|opt|srv|var|mnt|media|data|usr|tmp|volumes?|Volumes|storage|games|servers?|fxserver|txData)[\\/]|(?<![\w~])~[\\/](?=[\w.]))`;
  const FICHERO = String.raw`(?=[^\\/:*?"'<>|\s]{1,80}\.(?:lua|js|mjs|cjs|ts|json|cfg|log|sql|txt|html|css|bin|dll|so|exe|ya?ml|xml|meta|db|ini|md|node)(?![\w\\/]))`;
  const OCTETO = String.raw`(?:25[0-5]|2[0-4]\d|1?\d?\d)`;
  const IPV4 = String.raw`${OCTETO}(?:\.${OCTETO}){3}`;
  const HEX = String.raw`[0-9a-f]{1,4}`;
  const DOMINIO = String.raw`(?:com|net|org|gg|io|xyz|cloud|eu)(?:\.[a-z]{2})?`;
  const ETIQUETA = String.raw`(?<![\w.@\\/-])(?:[a-z0-9-]{1,63}\.)`;
  const PALABRA = String.raw`(?:[A-Z]{0,20}[a-z]{2,20}(?![a-z])|[A-Z]{1,20}(?![A-Za-z])|(?:As|At|By|Do|Id|If|In|Is|My|No|Of|On|To|Up)(?![a-z])|(?<![A-Za-z\d])[a-z](?![a-z])|v(?=\d)|\d{1,4}(?!\d)|[_-])`;
  const patrones = [
    [String.raw`\b[a-z][a-z0-9+.-]{1,20}:\/\/[^\s"'<>]+`, "gi", "[enlace]"],
    [String.raw`${ETIQUETA}{1,6}(?:${DOMINIO}|es)\/[^\s"'<>]*`, "gi", "[enlace]"],
    [String.raw`[\p{L}\p{N}._%+-]{1,64}@[\p{L}\p{N}.-]{1,190}\.\p{L}{2,}`, "gu", "[correo]"],
    [String.raw`\bSTEAM_\d:[01]:\d{1,12}\b|\[[UGM]:1:\d{1,12}(?::\d{1,6})?\]|\b1100001[0-9a-f]{8}\b`, "gi", "[id]"],
    [String.raw`(?<![a-z[])(?:license2?|discord|steam|fivem|xbl|live|ip|citizenid|identifier)${CIERRA}\s*[:=]{1,2}\s*["'\x60]?(?=[\w:.-]{0,80}\d)[\w:.-]{4,}`, "gi", "[id]"],
    [String.raw`(\bbearer\s+)(?!(?:auth\w*|token|scheme|format)${FIN})[\w.~+/=-]{6,}`, "gi", "$1[oculto]"],
    [String.raw`(\b[Bb]asic\s+)(?=[\w+/]*[A-Z0-9])[\w+/]{8,}={0,2}`, "g", "$1[oculto]"],
    [String.raw`(?<![\w-])eyJ[\w-]{2,}\.[\w-]{2,}(?:\.[\w-]*)?`, "g", "[oculto]"],
    [String.raw`(?<![\w-])[MNO][\w-]{22,28}\.[\w-]{6}\.[\w-]{20,}|\b\d{8,10}:[\w-]{35}(?![\w-])`, "g", "[oculto]"],
    [String.raw`\b(?:cfxk|hgfx|gh[pousr]|github_pat|glpat|whsec|xox[a-z]|[srp]k[_-](?:live|test))[_.-][\w.-]{8,}|\b[sp]k[_.-](?=[\w.-]{0,80}\d)[\w.-]{16,}`, "gi", "[oculto]"],
    [String.raw`(\b\w{0,20}convar\w{0,20}\s*\(\s*["'\x60][\w:.-]{0,60}?${CLAVE}["'\x60]\s*,\s*)${LIBRE}${ENTRE}`, "gi", "$1[oculto]"],
    [String.raw`(\bidentified\s+(?:with\s+\S{1,60}\s+)?by\s+(?:password\s+)?)${LIBRE}${ENTRE}`, "gi", "$1[oculto]"],
    [String.raw`(\b(?:mysql|mariadb)(?:dump|admin)?\s(?:[^\n]{0,200}?\s)?-p)(?!ath\b|ort\b|rotocol\b|assword\b|\[oculto\])[^\s-]\S*`, "g", "$1[oculto]"],
    [String.raw`(connection_?string${CIERRA}(?:\s*[:=]\s*|\s+))(?![\s:=])(?!${ENLACE_FRASE})${VALOR}`, "gi", "$1[oculto]"],
    [String.raw`((?:${CLAVE}|(?<!com|by|tres)pass|(?<![a-z])pw)${CIERRA}\s*[:=]{1,2}>?(?![:=>])\s*)${VALOR}`, "gi", "$1[oculto]"],
    [String.raw`(${CLAVE}\s+(?:is|was|are|es|era)(?:\s+set\s+to)?\s+)(?!${ENLACE_FRASE})${VALOR}`, "gi", "$1[oculto]"],
    [String.raw`(\b\w{1,40}_${PASE}\s+)(?![=:<>~(@,.])(?!${ENLACE_FRASE})${VALOR}`, "gi", "$1[oculto]"],
    [String.raw`(${CLAVE}\s+)(?![=:<>~(@,.])(?=["'\x60]|(?=\S{4})\S{0,80}\d)(?!\S{0,120}\.(?:lua|js|ts|json|sql)\b)${VALOR}`, "gi", "$1[oculto]"],
    [String.raw`((?:(?:${PASE}|(?<![a-z])clave)s?|${CLAVE}(?=\s+\(\s*\S{0,80}\d))${CIERRA}\s+\(\s*)${LIBRE}(?!${ENLACE_FRASE})(?!${DENTRO})(?:${ENTRE}|[^\s()\[][^\s]{1,119}?)(?=\s*\)(?![^\s,;.:)}\]"'\x60])|$)`, "gi", "$1[oculto]"],
    [String.raw`(${DATO}=(?![=>])\s*)(?!localhost\b)${LIBRE}(?:${ENTRE}|[^\s;&,)"'\x60]+)`, "gi", "$1[dato]"],
    [String.raw`(${DATO}:\s*)(?!["'\x60]localhost\b)${LIBRE}${ENTRE}`, "gi", "$1[dato]"],
    [String.raw`(duplicate entry\s+)'.*?'(?=\s+for key\b)`, "gi", "$1[dato]"],
    [String.raw`(to use near\s+)'(?=[^']*'(?!\s+at line\b)).*?(?:'(?=\s+at line\b)|$)`, "gi", "$1[dato]"],
    [String.raw`((?:duplicate entry|value:|for value)\s*|\b(?:user|usuario|player|jugador|character|personaje)\s+)(["'\x60])(?!${MARCA})(?:(?!\2).)*(?:\2|$)(?:@(["'\x60])(?:(?!\3).)*(?:\3|$))?`, "gi", "$1[dato]"],
    [String.raw`(\b(?:host|server on|connect(?:ion)? to)\s+)(?!["'\x60]?(?:localhost\b|${MARCA}))(?:"[^"]*"|'[^']*'|${ETIQUETA}{1,6}[a-z]{2,20}(?![\w(]))`, "gi", "$1[host]"],
    [String.raw`(\b(?:ENOTFOUND|EAI_AGAIN|getaddrinfo)\s+)(?!localhost\b|at\b|E[A-Z]{3,}|EAI_)[\w-]+(?:\.[\w-]+)*(?::\d{1,5})?|(\b(?:ECONN[A-Z]+|ETIMEDOUT|EHOSTUNREACH|ENETUNREACH)\s+)(?!\d)[\w-]+(?:\.[\w-]+)+(?::\d{1,5})?`, "g", "$1$2[host]"],
    [String.raw`(?<!\w)(?:[0-9a-f]{2}[:-]){5}[0-9a-f]{2}(?![\w:-])`, "gi", "[id]"],
    [String.raw`\[?(?<!\w)(?=[0-9a-f:]{0,40}\d)(?:${HEX}(?::${HEX}){0,6})?::(?:${HEX}(?::${HEX}){0,6}(?::${IPV4})?|${IPV4})?(?:%[\w.-]{1,20})?(?:\](?::\d{1,5})?|(?::\d{5})?(?!\w|:\w|\.\d))`, "gi", "[ip]"],
    [String.raw`(?<!\w)(?:${HEX}:){7}${HEX}(?::\d{1,5})?(?!\w|:\w)`, "gi", "[ip]"],
    [String.raw`(?<!\d|\d\.)(?=\d{1,3}(?:\.\d{1,3}){3})(?<!(?:\bv|\b(?:version|versi[oó]n|ver|release|artifact|build)["':= ]{1,3}v?)(?=\d{1,2}\.))(?<!\b[a-z0-9]{1,40}[_-][a-z0-9_-]{1,60}[ @/(]{1,2}(?=[01](?:\.\d{1,2}){3}(?!\d|[.:]\d)))${IPV4}(?::\d{1,5})?(?!\d|\.\d)`, "gi", "[ip]"],
    [String.raw`${RAIZ}(?:${TRAMO})*?resources[\\/]+`, "g", "[ruta]/"],
    [String.raw`${RAIZ}(?:${TRAMO})*${FICHERO}`, "g", "[ruta]/"],
    [String.raw`${RAIZ}(?:${TRAMO})*(?:${LETRA_JUNTA}{1,120}(?:(?:\s(?:de|del|la|las|los|da|do|dos|das|van|von|der)){0,3}\s\p{Lu}[\p{L}\d]*){0,2})?`, "gu", "[ruta]"],
    [String.raw`${ETIQUETA}{1,6}(?:${DOMINIO}|(?!js|ts|cs|rb|py|sh|md)[a-z]{2}):\d{3,5}(?!\w)|${ETIQUETA}{2,6}${DOMINIO}(?![\w(\[-]|\.\w)`, "gi", "[host]"],
    [String.raw`(?<![\w-])(?!${PALABRA}+(?![\w-]))[\w-]{24,}`, "g", "[oculto]"],
    [String.raw`(\b(?:phone|tel[eé]fono|telf|tlfn?o?|tfno|tel|m[oó]vil|mobile)(?:_?n[uú]m(?:ber|ero)?)?${CIERRA}\s*[:=]?\s*["'\x60]?)\+?(?:[\s().-]{0,2}\d){6,15}(?!\d)`, "gi", "$1[numero]"],
    [String.raw`(?<!\w|\d\.)(?:\+|00[\s.-]?(?=[1-9]))(?:[\s().-]{0,2}\d){8,15}(?!\d)`, "g", "[numero]"],
    [String.raw`(?<!\w|\d\.)(?<!(?:^|[\s(,=])-)\d{9,}(?!\w|\.\d)`, "g", "[numero]"]
  ];
  return patrones.map(([patron, modo, por]) => [new RegExp(patron, modo), por]);
})();

const INVISIBLES = /[\u0000-\u001f\u007f-\u009f\u061c\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/g;

function quitarCodigos(texto) {
  const r = [];
  for (const c of texto) {
    if (c >= "0" && c <= "9" && r[r.length - 1] === "^") r.pop();
    else if (c === "~" && r[r.length - 2] === "~" && /^[a-zA-Z]$/.test(r[r.length - 1])) r.length -= 2;
    else r.push(c);
  }
  return r.join("");
}

function recortar(texto, largo) {
  const limpio = quitarCodigos(texto.normalize("NFC")).replace(INVISIBLES, " ").replace(/\s+/g, " ").trim();
  return [...limpio].slice(0, largo).join("").trim();
}

function limpiarError(valor, largo) {
  let texto = recortar(String(valor).slice(0, 4000), 2000);
  for (const [patron, por] of LIMPIEZA) texto = texto.replace(patron, por);
  return recortar(texto, largo);
}

const REGISTRO = Object.freeze({
  pasada: 262144,
  linea: 2000,
  lineas: 200,
  traza: 5,
  grupos: 40,
  mensaje: 300
});

function clasificar(linea) {
  let m = /SCRIPT ERROR(?: in [^:]{1,80})?:\s*(.+)$/.exec(linea);
  if (m) return { k: 0, r: null, m: m[1] };
  m = /Error (?:loading|parsing) script (\S{1,200}) in resource (\S{1,64}?)(?::\s*(.*))?$/.exec(linea);
  if (m) return { k: 1, r: m[2], m: `Error loading ${m[1]}${m[3] ? `: ${m[3]}` : ""}` };
  m = /(Couldn't (?:start|find|load) resource) ([^\s.]{1,64})\.?/.exec(linea);
  if (m) return { k: 1, r: m[2], m: m[1] };
  m = /\b([A-Za-z0-9_.-]{1,64}) took ([\d.]{1,20})ms to execute a query/.exec(linea);
  if (m) return { k: 2, r: m[1], m: `${Math.round(Number(m[2]))} ms` };
  return null;
}

function analizarRegistro(texto, ahoraS) {
  const grupos = new Map();
  let actual = null;
  let nuevas = 0;
  const cerrar = () => {
    if (!actual) return;
    const m = limpiarError([actual.m, ...actual.traza].join(" "), REGISTRO.mensaje);
    const clave = `${actual.k}|${actual.r}|${m.replace(/\d+/g, "#")}`;
    const g = grupos.get(clave);
    if (g) {
      g[3] += 1;
      g[2] = m;
    } else if (grupos.size < REGISTRO.grupos) grupos.set(clave, [limpiarError(actual.r, 64), actual.k, m, 1, ahoraS, ahoraS]);
    actual = null;
  };
  for (const cruda of texto.split("\n")) {
    const linea = cruda.slice(0, REGISTRO.linea).replace(/\u001b\[[\d;]*[A-Za-z]/g, "").replace(/\^\d/g, "").replace(/\r$/, "");
    const canal = /^\s*(?:║[^║]{0,40}║\s*)?\[\s*([^\]]{1,80})\]\s?(.*)$/.exec(linea);
    const de = canal ? canal[1].trim() : "";
    const cuerpo = (canal ? canal[2] : linea).trim();
    const recurso = /^script:(\S{1,64})$/.exec(de);
    if (/^(?:>|║\s*TXADMIN)/.test(linea.trim()) && !recurso) {
      cerrar();
      continue;
    }
    const x = clasificar(cuerpo);
    if (x) {
      cerrar();
      if (nuevas >= REGISTRO.lineas) break;
      nuevas += 1;
      const propio = /@([A-Za-z0-9_.-]{1,64})\//.exec(x.m);
      actual = { ...x, r: x.r || (recurso && recurso[1]) || (propio && propio[1]) || "", traza: [] };
      if (x.k !== 0) cerrar();
    } else if (actual && actual.traza.length < REGISTRO.traza && /^(?:>|at |stack traceback)/.test(cuerpo)) actual.traza.push(cuerpo.replace(/^stack traceback:?/, ""));
    else cerrar();
  }
  cerrar();
  return [...grupos.values()].filter((g) => g[2]);
}

function rutasRegistro(path, recurso) {
  const partes = recurso.split(/[\\/]+/);
  const en = partes.findLastIndex((x) => /^txdata$/i.test(x));
  return en < 0 ? null : partes.slice(0, en + 1).join(path.sep);
}

function crearRegistro(e) {
  let ruta = null;
  let leido = 0;
  let resto = "";
  let bloqueado = false;
  let ocupado = false;

  async function buscar(pedida) {
    if (pedida !== "auto") return e.path.isAbsolute(pedida) && /\.log$/i.test(pedida) ? pedida : null;
    const base = rutasRegistro(e.path, e.recurso);
    if (!base) return null;
    let mejor = null;
    const perfiles = (await e.fs.promises.readdir(base, { withFileTypes: true })).filter((x) => x.isDirectory()).slice(0, 50);
    for (const p of perfiles) {
      const f = e.path.join(base, p.name, "logs", "fxserver.log");
      const x = await e.fs.promises.stat(f).catch((fallo) => {
        if (fallo && fallo.code !== "ENOENT" && fallo.code !== "ENOTDIR") throw fallo;
        return null;
      });
      if (x && (!mejor || x.mtimeMs > mejor.en)) mejor = { f, en: x.mtimeMs };
    }
    return mejor && mejor.f;
  }

  async function pasar(pedida) {
    const primera = ruta === null;
    if (primera) ruta = await buscar(pedida);
    if (ruta === null) return ["no_esta", []];
    const f = await e.fs.promises.open(ruta, "r");
    try {
      const { size } = await f.stat();
      if (primera) {
        leido = size;
        return ["lee", []];
      }
      if (size < leido) {
        leido = 0;
        resto = "";
      }
      if (size - leido > REGISTRO.pasada) {
        leido = size - REGISTRO.pasada;
        resto = "";
      }
      if (size === leido) return ["lee", []];
      const b = Buffer.alloc(size - leido);
      const { bytesRead } = await f.read(b, 0, b.length, leido);
      leido += bytesRead;
      const texto = resto + b.toString("utf8", 0, bytesRead);
      const corte = texto.lastIndexOf("\n");
      resto = texto.slice(corte + 1).slice(-REGISTRO.linea);
      return ["lee", analizarRegistro(texto.slice(0, corte + 1), Math.floor(e.ahora() / 1000))];
    } finally {
      await f.close();
    }
  }

  return async function (pedida) {
    if (bloqueado) return ["bloqueado", []];
    if (ocupado) return null;
    ocupado = true;
    try {
      return await pasar(pedida);
    } catch (fallo) {
      const no = fallo && (fallo.code === "ENOENT" || fallo.code === "ENOTDIR");
      ruta = null;
      if (!no) bloqueado = true;
      return [no ? "no_esta" : "bloqueado", []];
    } finally {
      ocupado = false;
    }
  };
}

function responderDiagnostico(propio, casa) {
  const fs = require("fs");
  const path = require("path");
  const base = { fs, path, recurso: casa, ahora: () => Date.now(), programar: (fn, ms) => setTimeout(fn, ms) };
  const traza = `${casa}/medida-huddle.bin`;
  const leer = crearRegistro(base);
  on("huddle:sonda:traza", (id, esperaMs, funciones) => {
    if (!propio()) return;
    seguirTraza(base, traza, esperaMs, (resumen, fallo) => {
      const texto = resumen ? JSON.stringify(resumen) : "";
      const grande = texto.length > TRAZA.largo;
      emit("huddle:sonda:resumen", id, grande ? "" : texto, grande ? "grande" : fallo || "");
    }, funciones === true);
  });
  on("huddle:sonda:borra", () => {
    if (propio()) fs.promises.rm(traza, { force: true }).catch(() => undefined);
  });
  on("huddle:sonda:limpia", (de, mensaje) => {
    if (!propio() || typeof mensaje !== "string") return;
    const m = limpiarError(mensaje, REGISTRO.mensaje);
    const ahora = Math.floor(Date.now() / 1000);
    if (m) emit("huddle:sonda:errores", "", JSON.stringify([[limpiarError(typeof de === "string" ? de : "", 64), 3, m, 1, ahora, ahora]]));
  });
  on("huddle:sonda:registro", (pedida) => {
    if (!propio() || typeof pedida !== "string") return;
    leer(pedida).then((r) => {
      if (r) emit("huddle:sonda:errores", r[0], JSON.stringify(r[1]));
    });
  });
}

function conDiagnostico(propio, recurso) {
  try {
    responderDiagnostico(propio, GetResourcePath(recurso));
    return true;
  } catch (fallo) {
    return false;
  }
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
  conDiagnostico(propio, recurso);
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
if (typeof module === "object" && module && module.exports) module.exports = { crearEnlace, esperaCon, esperaCierre, esBillete, medirProceso, leerTraza, porTrozos, seguirTraza, LIMPIEZA, limpiarError, analizarRegistro, crearRegistro, ENLACE, VERSION };
