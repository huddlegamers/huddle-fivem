"use strict";

const crypto = require("crypto");

const DIA = 86400000;
const TOPES = Object.freeze({
  serie: 1000000000,
  manifiesto: 65536,
  paquete: 2097152,
  ficheros: 80,
  fichero: 524288,
  firma: 128,
  aprobacion: 8192,
  llaves: 16384,
  llavesAprobacion: 8,
  cambiosLlaves: 10,
  respuesta: 262144,
  ruta: 96,
  caducaMs: 14 * DIA,
  relojMs: DIA
});
const PREFIJOS = Object.freeze({
  construccion: "huddle-fivem-construccion:v1\n",
  aprobacion: "huddle-fivem-aprobacion:v1\n",
  llaves: "huddle-fivem-llaves:v1\n",
  reanudar: "huddle-fivem-reanudar:v1\n",
  retirar: "huddle-fivem-retirar:v1\n"
});
const SPKI_ED25519 = Buffer.from("302a300506032b6570032100", "hex");
const RESERVADOS = /^(con|prn|aux|nul|com[0-9]|lpt[0-9])$/;
const SUELTOS = new Set(["fxmanifest.lua", "cliente.lua", "servidor.lua", "mapa.lua", "enlace.js", "vendor/ws/LICENSE"]);
const RUTA_LUA = /^(?:nucleo|adaptadores)\/[a-z0-9_-]+\.lua$/;
const RUTA_WS = /^vendor\/ws\/(?:[a-z0-9_-]+\/){0,2}[a-z0-9_-]+\.(?:js|json)$/;
const OBLIGADOS = ["fxmanifest.lua", "servidor.lua", "mapa.lua", "enlace.js"];
const ID_LLAVE = /^[A-Za-z0-9_-]{8,128}$/;
const LLAVES_RECORDADAS = 200;
const DOMINIO = /^(?=.{4,253}$)[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/;
const VERSION = /^(?:0|[1-9]\d{0,3})\.(?:0|[1-9]\d{0,3})\.(?:0|[1-9]\d{0,3})$/;

function sha256(...partes) {
  const h = crypto.createHash("sha256");
  for (const p of partes) h.update(p);
  return h.digest();
}

function esObjeto(v) {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}

function claves(v, nombres) {
  return esObjeto(v) && Object.keys(v).length === nombres.length && nombres.every((n) => Object.prototype.hasOwnProperty.call(v, n));
}

function entero(v, minimo, maximo) {
  return typeof v === "number" && Number.isSafeInteger(v) && v >= minimo && v <= maximo;
}

function esHex64(v) {
  return typeof v === "string" && /^[0-9a-f]{64}$/.test(v);
}

function esSerie(v) {
  return entero(v, 1, TOPES.serie);
}

function esVersion(v) {
  return typeof v === "string" && VERSION.test(v);
}

function deBase64Url(texto, maximo) {
  if (typeof texto !== "string" || texto.length === 0 || texto.length > Math.ceil((maximo * 4) / 3)) return null;
  const datos = Buffer.from(texto, "base64url");
  return datos.length <= maximo && datos.toString("base64url") === texto ? datos : null;
}

function deBase64(texto, maximo) {
  if (typeof texto !== "string" || texto.length > Math.ceil(maximo / 3) * 4) return null;
  const datos = Buffer.from(texto, "base64");
  return datos.length <= maximo && datos.toString("base64") === texto ? datos : null;
}

function leerJson(datos, maximo) {
  if (!Buffer.isBuffer(datos) || datos.length === 0 || datos.length > maximo) return null;
  const texto = datos.toString("utf8");
  if (!Buffer.from(texto, "utf8").equals(datos)) return null;
  try {
    return JSON.parse(texto);
  } catch (fallo) {
    return null;
  }
}

function jsonExacto(datos, maximo) {
  const v = leerJson(datos, maximo);
  return esObjeto(v) && [JSON.stringify(v), `${JSON.stringify(v)}\n`].includes(datos.toString("utf8")) ? v : null;
}

function esRuta(v) {
  if (typeof v !== "string" || v.length > TOPES.ruta) return false;
  if (!SUELTOS.has(v) && !RUTA_LUA.test(v) && !RUTA_WS.test(v)) return false;
  return v.split("/").every((tramo) => !RESERVADOS.test(tramo.split(".")[0].toLowerCase()));
}

function leerFicheros(ficheros) {
  if (!Array.isArray(ficheros) || ficheros.length === 0 || ficheros.length > TOPES.ficheros) return null;
  const vistas = new Set();
  const lista = [];
  for (const f of ficheros) {
    if (!claves(f, ["ruta", "bytes", "sha256"]) || !esRuta(f.ruta) || !entero(f.bytes, 0, TOPES.fichero) || !esHex64(f.sha256)) return null;
    const plana = f.ruta.toLowerCase();
    if (vistas.has(plana)) return null;
    vistas.add(plana);
    lista.push({ ruta: f.ruta, bytes: f.bytes, sha256: f.sha256 });
  }
  return OBLIGADOS.every((r) => vistas.has(r)) ? lista : null;
}

function leerManifiesto(datos) {
  const v = jsonExacto(datos, TOPES.manifiesto);
  if (!claves(v, ["formato", "recurso", "serie", "version", "suelo", "creado", "caduca", "paquete", "ficheros"])) return null;
  if (v.formato !== 1 || v.recurso !== "huddle" || !esSerie(v.serie) || !esVersion(v.version) || !entero(v.suelo, 0, v.serie)) return null;
  if (!entero(v.creado, 1, Number.MAX_SAFE_INTEGER) || !entero(v.caduca, v.creado + 1, v.creado + TOPES.caducaMs)) return null;
  if (!claves(v.paquete, ["bytes", "sha256"]) || !entero(v.paquete.bytes, 1, TOPES.paquete) || !esHex64(v.paquete.sha256)) return null;
  const ficheros = leerFicheros(v.ficheros);
  return ficheros && { serie: v.serie, version: v.version, suelo: v.suelo, creado: v.creado, caduca: v.caduca, paquete: { bytes: v.paquete.bytes, sha256: v.paquete.sha256 }, ficheros };
}

function leerPuesta(datos) {
  const v = leerJson(datos, TOPES.manifiesto);
  if (!claves(v, ["formato", "serie", "version", "suelo", "puesta", "ficheros"]) || v.formato !== 1) return null;
  if (!entero(v.serie, 0, TOPES.serie) || !esVersion(v.version) || !entero(v.suelo, 0, v.serie)) return null;
  if (v.puesta !== null && !entero(v.puesta, 0, Number.MAX_SAFE_INTEGER)) return null;
  const ficheros = leerFicheros(v.ficheros);
  return ficheros && { formato: 1, serie: v.serie, version: v.version, suelo: v.suelo, puesta: v.puesta, ficheros };
}

function claveConstruccion(cruda) {
  const datos = deBase64Url(cruda, 32);
  if (!datos || datos.length !== 32) return null;
  try {
    return crypto.createPublicKey({ key: Buffer.concat([SPKI_ED25519, datos]), format: "der", type: "spki" });
  } catch (fallo) {
    return null;
  }
}

function claveAprobacion(x, y) {
  const a = deBase64Url(x, 32);
  const b = deBase64Url(y, 32);
  if (!a || !b || a.length !== 32 || b.length !== 32) return null;
  try {
    return crypto.createPublicKey({ key: { kty: "EC", crv: "P-256", x, y }, format: "jwk" });
  } catch (fallo) {
    return null;
  }
}

function leerLlaves(datos) {
  const v = leerJson(datos, TOPES.llaves);
  if (!claves(v, ["formato", "serie", "construccion", "aprobacion"]) || v.formato !== 1 || !entero(v.serie, 0, TOPES.serie)) return null;
  if (!Array.isArray(v.aprobacion) || v.aprobacion.length > TOPES.llavesAprobacion) return null;
  if (v.serie === 0) return v.construccion === null && v.aprobacion.length === 0 ? { serie: 0, construccion: null, aprobacion: new Map() } : null;
  const construccion = claveConstruccion(v.construccion);
  if (!construccion || v.aprobacion.length === 0) return null;
  const aprobacion = new Map();
  for (const k of v.aprobacion) {
    if (!claves(k, ["id", "rpId", "origen", "x", "y", "copiable"])) return null;
    if (typeof k.id !== "string" || !ID_LLAVE.test(k.id) || aprobacion.has(k.id) || typeof k.copiable !== "boolean") return null;
    if (typeof k.rpId !== "string" || !DOMINIO.test(k.rpId) || typeof k.origen !== "string") return null;
    const host = (/^https:\/\/([a-z0-9.-]+)(?::[1-9]\d{0,4})?$/.exec(k.origen) || [])[1];
    if (!host || (host !== k.rpId && !host.endsWith(`.${k.rpId}`))) return null;
    const clave = claveAprobacion(k.x, k.y);
    if (!clave) return null;
    aprobacion.set(k.id, { id: k.id, rpId: k.rpId, origen: k.origen, x: k.x, y: k.y, copiable: k.copiable, clave });
  }
  return { serie: v.serie, construccion, aprobacion };
}

function firmaBuena(llaves, prefijo, datos, firma) {
  if (!llaves.construccion || !Buffer.isBuffer(firma) || firma.length !== 64) return false;
  try {
    return crypto.verify(null, Buffer.concat([Buffer.from(prefijo), datos]), llaves.construccion, firma);
  } catch (fallo) {
    return false;
  }
}

function leerAprobacion(v) {
  if (!claves(v, ["llave", "clientDataJSON", "authenticatorData", "signature"]) || typeof v.llave !== "string") return null;
  const cliente = deBase64Url(v.clientDataJSON, 4096);
  const autenticador = deBase64Url(v.authenticatorData, 1024);
  const firma = deBase64Url(v.signature, 72);
  return cliente && autenticador && firma ? { llave: v.llave, cliente, autenticador, firma } : null;
}

function aprobacionBuena(llaves, reto, aprobacion) {
  const a = leerAprobacion(aprobacion);
  const llave = a && llaves.aprobacion.get(a.llave);
  if (!llave) return false;
  const c = leerJson(a.cliente, 4096);
  if (!esObjeto(c) || c.type !== "webauthn.get" || c.challenge !== reto.toString("base64url") || c.origin !== llave.origen) return false;
  if ((c.crossOrigin !== undefined && c.crossOrigin !== false) || c.topOrigin !== undefined) return false;
  if (a.autenticador.length < 37 || !a.autenticador.subarray(0, 32).equals(sha256(llave.rpId))) return false;
  const marcas = a.autenticador[32];
  if ((marcas & 0x01) === 0 || (marcas & 0x04) === 0) return false;
  const copiable = (marcas & 0x08) !== 0;
  if (copiable !== llave.copiable || (!copiable && (marcas & 0x10) !== 0)) return false;
  if ((marcas & 0x40) !== 0 || ((marcas & 0x80) === 0 && a.autenticador.length !== 37)) return false;
  try {
    return crypto.verify("sha256", Buffer.concat([a.autenticador, sha256(a.cliente)]), { key: llave.clave, dsaEncoding: "der" }, a.firma);
  } catch (fallo) {
    return false;
  }
}

function retoVersion(manifiesto, firma) {
  return sha256(PREFIJOS.aprobacion, sha256(manifiesto), sha256(firma));
}

function retoLlaves(lista, firma) {
  return sha256(PREFIJOS.llaves, sha256(lista), sha256(firma));
}

function retoReanudar(n) {
  return sha256(`${PREFIJOS.reanudar}${n}`);
}

function retoRetirar(serie) {
  return sha256(`${PREFIJOS.retirar}${serie}`);
}

function vigente(m, ahora) {
  return ahora < m.caduca && m.creado <= ahora + TOPES.relojMs;
}

function serieAceptable(serie, puesta, vista, descartada) {
  return esSerie(serie) && serie > puesta && serie >= vista && serie !== descartada;
}

function comprobarVersion({ llaves, manifiesto, firma, aprobacion, ahora, serie, puesta, vista, descartada }) {
  if (!llaves.construccion || llaves.aprobacion.size === 0) return { motivo: "sin_llaves" };
  if (!Buffer.isBuffer(manifiesto) || manifiesto.length === 0 || manifiesto.length > TOPES.manifiesto) return { motivo: "tamano" };
  const cruda = Buffer.isBuffer(firma) && firma.length <= TOPES.firma ? deBase64Url(firma.toString("latin1").trim(), 64) : null;
  if (!cruda || !firmaBuena(llaves, PREFIJOS.construccion, manifiesto, cruda)) return { motivo: "firma_construccion" };
  if (!aprobacionBuena(llaves, retoVersion(manifiesto, cruda), leerJson(aprobacion, TOPES.aprobacion))) return { motivo: "aprobacion" };
  const m = leerManifiesto(manifiesto);
  if (!m) return { motivo: "manifiesto" };
  if (!vigente(m, ahora)) return { motivo: "caducada" };
  if (m.serie !== serie || !serieAceptable(m.serie, puesta, vista, descartada)) return { motivo: "serie" };
  return { motivo: null, manifiesto: m };
}

function abrirPaquete(m, datos) {
  if (!Buffer.isBuffer(datos) || datos.length !== m.paquete.bytes || sha256(datos).toString("hex") !== m.paquete.sha256) return null;
  const v = leerJson(datos, TOPES.paquete);
  if (!claves(v, ["formato", "ficheros"]) || v.formato !== 1 || !Array.isArray(v.ficheros) || v.ficheros.length !== m.ficheros.length) return null;
  const abiertos = new Map();
  for (let i = 0; i < m.ficheros.length; i += 1) {
    const f = m.ficheros[i];
    const par = v.ficheros[i];
    if (!Array.isArray(par) || par.length !== 2 || par[0] !== f.ruta) return null;
    const contenido = deBase64(par[1], TOPES.fichero);
    if (!contenido || contenido.length !== f.bytes || sha256(contenido).toString("hex") !== f.sha256) return null;
    abiertos.set(f.ruta, contenido);
  }
  return abiertos;
}

function datosDeLlave(l) {
  return sha256(Buffer.from(JSON.stringify([l.id, l.rpId, l.origen, l.x, l.y, l.copiable]))).toString("hex");
}

function usadasDe(llaves, previas = new Map()) {
  const r = new Map(previas);
  for (const l of llaves.aprobacion.values()) r.set(l.id, datosDeLlave(l));
  return r;
}

function leerUsadas(v) {
  if (v === undefined) return [];
  if (!Array.isArray(v) || v.length > LLAVES_RECORDADAS) return null;
  const buena = (p) => Array.isArray(p) && p.length === 2 && typeof p[0] === "string" && ID_LLAVE.test(p[0]) && typeof p[1] === "string" && /^[0-9a-f]{64}$/.test(p[1]);
  return v.every(buena) && new Set(v.map(([id]) => id)).size === v.length ? v : null;
}

function cambiaUnaLlave(usadas, nuevas) {
  return [...nuevas.aprobacion.values()].some((n) => usadas.has(n.id) && usadas.get(n.id) !== datosDeLlave(n));
}

function comprobarLlaves(llaves, cambio, usadas = usadasDe(llaves)) {
  if (!llaves.construccion || !esObjeto(cambio)) return null;
  const lista = deBase64Url(cambio.lista, TOPES.llaves);
  const firma = deBase64Url(cambio.construccion, 64);
  if (!lista || !firma || !firmaBuena(llaves, PREFIJOS.llaves, lista, firma)) return null;
  if (!aprobacionBuena(llaves, retoLlaves(lista, firma), cambio.aprobacion)) return null;
  const nuevas = jsonExacto(lista, TOPES.llaves) && leerLlaves(lista);
  if (!nuevas || nuevas.serie !== llaves.serie + 1 || cambiaUnaLlave(usadas, nuevas)) return null;
  const todas = usadasDe(nuevas, usadas);
  return todas.size <= LLAVES_RECORDADAS ? { llaves: nuevas, datos: lista, usadas: todas } : null;
}

function leerRespuesta(datos) {
  const v = leerJson(datos, TOPES.respuesta);
  if (!esObjeto(v) || v.v !== 1 || typeof v.activa !== "boolean") return null;
  const par = (x, campo) => (esObjeto(x) && esSerie(x[campo]) ? x : null);
  const version = par(v.version, "serie");
  const pausa = par(v.pausa, "n");
  const reanudar = par(v.reanudar, "n");
  const retirar = par(v.retirar, "serie");
  const reintentar = par(v.reintentar, "serie");
  return {
    activa: v.activa,
    version: version && esVersion(version.version) ? { serie: version.serie, version: version.version } : null,
    pausa: pausa && typeof pausa.activa === "boolean" ? { n: pausa.n, activa: pausa.activa } : null,
    reanudar: reanudar && { n: reanudar.n, aprobacion: reanudar.aprobacion },
    retirar: retirar && { serie: retirar.serie, aprobacion: retirar.aprobacion },
    reintentar: reintentar && esSerie(reintentar.n) ? { serie: reintentar.serie, n: reintentar.n } : null,
    pisar: esSerie(v.pisar) ? v.pisar : null,
    llaves: Array.isArray(v.llaves) ? v.llaves.slice(0, TOPES.cambiosLlaves) : []
  };
}

function codigoCorto(manifiesto) {
  const h = sha256(manifiesto).toString("hex");
  return `${h.slice(0, 4)}-${h.slice(4, 8)}-${h.slice(8, 12)}`;
}

module.exports = {
  TOPES, PREFIJOS, sha256, esObjeto, esRuta, esSerie, esVersion, deBase64, deBase64Url, leerJson, jsonExacto, leerManifiesto, leerPuesta, leerLlaves, leerAprobacion, firmaBuena, aprobacionBuena,
  retoVersion, retoLlaves, retoReanudar, retoRetirar, vigente, serieAceptable, comprobarVersion, abrirPaquete, cambiaUnaLlave, usadasDe, leerUsadas, comprobarLlaves, leerRespuesta, codigoCorto
};
