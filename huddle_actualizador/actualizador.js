"use strict";

const HUDDLE = "huddle";
const RUTA_CONSULTA = "/api/fivem/recurso/v1/actualizacion";
const RUTA_VERSIONES = "/fivem/recurso";
const TIEMPOS = Object.freeze({
  descargaMs: 30000,
  consultaMs: 3600000,
  frenoMs: 10000,
  repetirMs: 3000000,
  repetirAvisadoMs: 60000,
  plazoMs: 600000,
  reinicioS: 300,
  cierreMs: 1500,
  vidaMs: 15000,
  contactoMs: 180000,
  firmeMs: 30000,
  vueltaMs: 60000,
  repasoMs: 30000,
  paradaMs: 90000,
  pasoMs: 1000,
  diaMs: 86400000
});
const FALLIDAS_DIA = 3;
const PUESTAS_DIA = 10;
const CORTES_MAXIMOS = 4;
const CIERRE_SERVIDOR = 7;
const CAMBIADOS_MAXIMOS = 20;
const PARADAS_MAXIMAS = 120;
const MINUTO_MS = 60000;
const ADELANTO_PAUSA = 10;
const RETIRADAS_MAXIMAS = 50;
const EN_REPOSO = Object.freeze({ fase: "reposo", nueva: null, motivo: null, origen: null, arranques: 0, cortes: 0, parada: false, pega: null });
const COPIA = "copia.json";
const PREVIA = "previa.json";
const RUTA_AJENA = /^(?:nucleo|adaptadores)\/[^/\\]{1,64}\.lua$/i;
const FASES = ["reposo", "descargada", "copiada", "escribiendo", "probando", "al_reiniciar", "deshaciendo"];

const TEXTOS = {
  es: {
    sin_llaves: "Sin llaves: las versiones nuevas no se instalan solas. Este paquete no trae la lista de llaves.",
    llaves_malas: "No se puede leer llaves.json. No se instala nada hasta que copies [huddle] del zip encima de la tuya y reinicies el servidor.",
    sin_base: "Falta o no vale instalada.json. No se instala nada: copia [huddle] del zip encima de la tuya y reinicia el servidor.",
    estado_malo: "No se puede leer estado.json. No se instala nada: borra ese fichero de huddle_actualizador y reinicia el servidor. No pierdes la versión puesta ni tus ajustes, pero se olvida qué versiones fallaron o se retiraron.",
    apagada: "Actualización automática apagada con huddle_actualizar 0.",
    descargando: "Hay una versión nueva, la {v}. Se comprueban sus dos firmas.",
    rechazada: "La versión con serie {s} no se instala: {m}.",
    esperando: "Versión {v} comprobada ({c}). Se instala cuando no haya nadie entrando, en 10 minutos como mucho.",
    aplicando: "Se pone la versión {v}. Quien ya juega no se desconecta.",
    puesta: "Versión {v} puesta y funcionando.",
    deshecha: "La versión {v} no ha funcionado ({m}). Se ha vuelto a la {a}.",
    retirada: "La versión {v} se ha retirado. Se vuelve a la {a}.",
    repuesta: "La actualización se cortó a medias. Se han repuesto los ficheros de la versión {a}.",
    parado: "El recurso huddle está parado. La lista blanca y las sanciones de Huddle no se están aplicando. Arráncalo con: ensure huddle",
    sin_vuelta: "El recurso huddle no funciona. La lista blanca y las sanciones de Huddle no se están aplicando. Reinicia el servidor. Si sigue igual, copia [huddle] del zip encima de la tuya y reinícialo otra vez. No borres nada: las actualizaciones siguen solas.",
    sin_reponer: "No se ha podido volver a la versión {a}: el servidor no deja escribir en la carpeta huddle o no queda disco. huddle sigue en marcha. Arregla los permisos o el espacio y reinicia el servidor.",
    sin_parar: "Los ficheros de la versión {a} ya están en su sitio, pero el servidor no deja reiniciar huddle y sigue en marcha la otra versión. Reinicia el servidor para terminar.",
    sin_contacto_suelo: "La versión {v} funciona, pero no consigue hablar con Huddle. No se vuelve a la {a} porque esta versión no lo permite. Cuando haya otra, se pone sola.",
    en_su_sitio: "En la carpeta huddle está la versión {v}. Las actualizaciones siguen.",
    recogida: "huddle se ha parado antes de confirmar la versión {v}. Se han repuesto los ficheros de la {a}. Se vuelve a intentar cuando huddle esté en marcha.",
    retirada_espera: "La versión {v} se ha retirado antes de ponerla. Sigue la {a}.",
    cambiados: "No se actualiza porque has cambiado ficheros del recurso: {f}. Tus cambios siguen ahí.",
    detenida: "No se puede actualizar: {m}.",
    al_reiniciar: "La versión {v} está copiada, pero huddle no se ha podido reiniciar. Entra en el próximo reinicio del servidor.",
    llaves_nuevas: "Lista de llaves cambiada, serie {s}.",
    pausa: "Las actualizaciones están en pausa.",
    reloj: "El reloj de este servidor va atrasado al menos {m} minutos y no puede quitar la pausa de las actualizaciones. Pon en hora el servidor; se vuelve a probar solo.",
    fallo: "Fallo interno: {m}. No se ha tocado nada más."
  },
  en: {
    sin_llaves: "No keys: new versions won't install themselves. This package has no key list.",
    llaves_malas: "Can't read llaves.json. Nothing will be installed until you copy [huddle] from the zip over yours and restart the server.",
    sin_base: "instalada.json is missing or not valid. Nothing will be installed: copy [huddle] from the zip over yours and restart the server.",
    estado_malo: "Can't read estado.json. Nothing will be installed: delete that file from huddle_actualizador and restart the server. You keep the installed version and your settings, but it forgets which versions failed or were withdrawn.",
    apagada: "Automatic updates are off (huddle_actualizar 0).",
    descargando: "There's a new version, {v}. Checking its two signatures.",
    rechazada: "The version with serial {s} won't be installed: {m}.",
    esperando: "Version {v} checked ({c}). It installs when nobody is joining, in 10 minutes at most.",
    aplicando: "Installing version {v}. Players who are already in stay connected.",
    puesta: "Version {v} is installed and working.",
    deshecha: "Version {v} didn't work ({m}). Back to {a}.",
    retirada: "Version {v} has been withdrawn. Going back to {a}.",
    repuesta: "The update was cut short. The files of version {a} have been put back.",
    parado: "The huddle resource is stopped. Huddle's allowlist and bans aren't being applied. Start it with: ensure huddle",
    sin_vuelta: "The huddle resource isn't working. Huddle's allowlist and bans aren't being applied. Restart the server. If nothing changes, copy [huddle] from the zip over yours and restart it again. Don't delete anything: updates carry on by themselves.",
    sin_reponer: "Couldn't go back to version {a}: the server can't write to the huddle folder or the disk is full. huddle is still running. Fix the permissions or the space and restart the server.",
    sin_parar: "The files of version {a} are back in place, but the server won't restart huddle, so the other version is still running. Restart the server to finish.",
    sin_contacto_suelo: "Version {v} works, but it can't reach Huddle. It won't go back to {a} because this version doesn't allow it. When there's another one, it installs by itself.",
    en_su_sitio: "The huddle folder has version {v}. Updates carry on.",
    recogida: "huddle was stopped before version {v} was confirmed. The files of {a} have been put back. It tries again once huddle is running.",
    retirada_espera: "Version {v} was withdrawn before it was installed. Staying on {a}.",
    cambiados: "Not updating because you changed files in the resource: {f}. Your changes are still there.",
    detenida: "Can't update: {m}.",
    al_reiniciar: "Version {v} is in place, but huddle couldn't be restarted. It will load the next time the server restarts.",
    llaves_nuevas: "Key list changed, serial {s}.",
    pausa: "Updates are paused.",
    reloj: "This server's clock is at least {m} minutes slow, so it can't lift the pause on updates. Set the server's clock; it tries again by itself.",
    fallo: "Internal error: {m}. Nothing else has been changed."
  }
};

const RAZONES = {
  sin_base: ["falta la lista de ficheros de la versión puesta", "the file list of the installed version is missing"],
  enlace: ["hay un enlace simbólico dentro de la carpeta huddle", "there's a symbolic link inside the huddle folder"],
  sin_escritura: ["el servidor no deja escribir en la carpeta huddle o no queda disco", "the server can't write to the huddle folder or the disk is full"],
  sin_refresco: ["falta add_ace resource.huddle_actualizador command.refresh allow", "add_ace resource.huddle_actualizador command.refresh allow is missing"],
  sin_copia: ["no hay copia de la versión anterior a la que volver", "there's no copy of the previous version to go back to"],
  tope: ["en 24 horas han fallado 3 actualizaciones o se han puesto 10", "in 24 hours, 3 updates have failed or 10 have been installed"],
  descarga: ["no se ha podido descargar", "it couldn't be downloaded"],
  tamano: ["un fichero pasa del tamaño permitido", "a file is over the allowed size"],
  firma_construccion: ["la firma de construcción no es buena", "the build signature isn't valid"],
  aprobacion: ["la aprobación del móvil no es buena", "the phone approval isn't valid"],
  caducada: ["la firma ha caducado o el reloj del servidor va mal", "the signature has expired or the server clock is wrong"],
  serie: ["no es más nueva que la puesta", "it isn't newer than the installed one"],
  manifiesto: ["el manifiesto no vale", "the manifest isn't valid"],
  paquete: ["los ficheros no coinciden con lo firmado", "the files don't match what was signed"],
  muda: ["no ha arrancado bien", "it didn't start properly"],
  sin_contacto: ["no ha podido hablar con Huddle", "it couldn't reach Huddle"],
  tumba: ["el servidor se cerró varias veces antes de confirmarla", "the server stopped several times before it was confirmed"],
  escritura: ["falló al poner los ficheros", "writing the files failed"],
  retirada: ["se ha retirado", "it was withdrawn"]
};

function errorCon(motivo) {
  return Object.assign(new Error(motivo), { motivo });
}

function baseValida(base) {
  const limpia = String(base || "").replace(/\/+$/, "");
  return /^https:\/\/[A-Za-z0-9.-]+(?::\d+)?(?:\/[A-Za-z0-9/]*)?$/.test(limpia) || /^http:\/\/(?:127\.0\.0\.1|localhost)(?::\d+)?$/.test(limpia) ? limpia : null;
}

function crearActualizador(e, k) {
  const { fs } = e;
  const t = (clave, datos = {}) => TEXTOS[e.idioma === "en" ? "en" : "es"][clave].replace(/\{(\w)\}/g, (_, n) => String(datos[n]));
  const razon = (motivo) => (RAZONES[motivo] || [motivo, motivo])[e.idioma === "en" ? 1 : 0];
  const dormir = (ms) => new Promise((listo) => e.programar(listo, ms));

  let estado = null;
  let puesta = null;
  let llaves = null;
  let usadas = new Map();
  let trabajo = null;
  let activa = false;
  let consultando = null;
  let bloqueo = null;
  let ultimaConsulta = -TIEMPOS.frenoMs;
  let avisoPuesto = false;
  let intento = { serie: 0, en: 0 };
  let emitiendo = 0;
  let espera = null;
  let pausaDicha = false;
  let relojDicho = false;
  let pregunta = { n: 0, lua: null, node: null };
  let avisosParada = 0;
  let informe = { estado: "al_dia", motivo: null, objetivo: null, cambiados: [], mas: 0 };

  function mirar(ruta) {
    try {
      return fs.lstatSync(ruta);
    } catch (fallo) {
      if (fallo && (fallo.code === "ENOENT" || fallo.code === "ENOTDIR")) return null;
      throw fallo;
    }
  }

  function carpetaDe(base, ruta, crear) {
    let actual = base;
    const tramos = ruta.split("/").slice(0, -1);
    for (let i = 0; i <= tramos.length; i += 1) {
      const l = mirar(actual);
      if (!l) {
        if (!crear || i === 0) return false;
        fs.mkdirSync(actual);
      } else if (l.isSymbolicLink() || !l.isDirectory()) {
        throw errorCon("enlace");
      }
      if (i < tramos.length) actual = `${actual}/${tramos[i]}`;
    }
    return true;
  }

  function hueco(base, ruta, crear) {
    if (!carpetaDe(base, ruta, crear)) return null;
    const l = mirar(`${base}/${ruta}`);
    if (l && (l.isSymbolicLink() || !l.isFile())) throw errorCon("enlace");
    return l;
  }

  function leer(base, ruta, tope) {
    const l = hueco(base, ruta, false);
    if (!l) return null;
    if (l.size > tope) throw errorCon("tamano");
    const datos = fs.readFileSync(`${base}/${ruta}`);
    if (datos.length > tope) throw errorCon("tamano");
    return datos;
  }

  function quitarSuelto(ruta) {
    try {
      if (mirar(ruta)) fs.unlinkSync(ruta);
    } catch (fallo) {
      return;
    }
  }

  function volcar(nuevo, datos) {
    const fd = fs.openSync(nuevo, "wx");
    try {
      let i = 0;
      while (i < datos.length) i += fs.writeSync(fd, datos, i, datos.length - i);
      fs.fsyncSync(fd);
    } finally {
      fs.closeSync(fd);
    }
  }

  function escribirNuevo(base, ruta, datos) {
    hueco(base, ruta, true);
    const nuevo = `${base}/${ruta}.nuevo`;
    if (mirar(nuevo)) fs.unlinkSync(nuevo);
    try {
      volcar(nuevo, datos);
    } catch (fallo) {
      quitarSuelto(nuevo);
      throw fallo;
    }
  }

  function colocar(base, ruta) {
    hueco(base, ruta, false);
    fs.renameSync(`${base}/${ruta}.nuevo`, `${base}/${ruta}`);
  }

  function quitar(base, ruta) {
    if (hueco(base, ruta, false)) fs.unlinkSync(`${base}/${ruta}`);
  }

  function guardarPropio(nombre, valor) {
    escribirNuevo(e.raiz, nombre, Buffer.isBuffer(valor) ? valor : Buffer.from(`${JSON.stringify(valor)}\n`, "utf8"));
    colocar(e.raiz, nombre);
  }

  function guardar(cambios) {
    const siguiente = { ...estado, ...cambios };
    guardarPropio("estado.json", siguiente);
    estado = siguiente;
  }

  function apuntar(cambios) {
    try {
      guardar(cambios);
    } catch (fallo) {
      estado = { ...estado, ...cambios };
    }
  }

  function calladaDe(i) {
    return k.esObjeto(i) && i.estado === "detenida" && i.motivo === "sin_contacto" && k.esSerie(i.objetivo) ? i.objetivo : null;
  }

  function leerEstado() {
    const datos = leer(e.raiz, "estado.json", 262144);
    if (!datos) return { v: 1, vista: 0, suelo: 0, descartada: null, reintento: 0, pausa: { n: 0, activa: false, firmada: 0 }, intentos: [], buenas: [], retiradas: [], callada: null, usadas: [], ...EN_REPOSO, informe: null };
    const v = k.leerJson(datos, 262144);
    const numero = (x) => Number.isSafeInteger(x) && x >= 0;
    if (!k.esObjeto(v) || v.v !== 1 || !FASES.includes(v.fase) || !numero(v.vista) || !numero(v.suelo) || !numero(v.reintento) || !numero(v.arranques)) return null;
    if (!k.esObjeto(v.pausa) || !numero(v.pausa.n) || !numero(v.pausa.firmada) || !Array.isArray(v.intentos)) return null;
    if (v.descartada !== null && (!k.esObjeto(v.descartada) || !numero(v.descartada.serie))) return null;
    const retiradas = v.retiradas === undefined ? [] : v.retiradas;
    if (!Array.isArray(retiradas) || retiradas.length > RETIRADAS_MAXIMAS || !retiradas.every(k.esSerie)) return null;
    const recordadas = k.leerUsadas(v.usadas);
    if (!recordadas) return null;
    const { cortes = 0, parada = false, pega = null, buenas = [] } = v;
    if (!Array.isArray(buenas)) return null;
    if (!numero(cortes) || typeof parada !== "boolean" || (pega !== null && pega !== "sin_contacto")) return null;
    const callada = v.callada === undefined ? calladaDe(v.informe) : v.callada;
    if (callada !== null && !k.esSerie(callada)) return null;
    const nueva = k.esObjeto(v.nueva) ? k.leerPuesta(Buffer.from(JSON.stringify(v.nueva))) : null;
    if (!nueva && !["reposo", "descargada", "copiada"].includes(v.fase)) return null;
    return { ...v, nueva, buenas, retiradas, callada, usadas: recordadas, cortes, parada, pega };
  }

  function delDia(marcas) {
    const ahora = e.ahora();
    return marcas.filter((x) => Number.isSafeInteger(x) && x > ahora - TIEMPOS.diaMs && x <= ahora);
  }

  function topeDelDia() {
    const fallidas = delDia(estado.intentos).length;
    return fallidas >= FALLIDAS_DIA || fallidas + delDia(estado.buenas).length >= PUESTAS_DIA;
  }

  function conIntento() {
    return [...delDia(estado.intentos), e.ahora()];
  }

  function sinIntento() {
    return delDia(estado.intentos.slice(0, -1));
  }

  function destino() {
    const ruta = e.destino();
    if (!ruta) throw errorCon("sin_base");
    const a = `${e.resolver(ruta)}/`;
    const b = `${e.resolver(e.raiz)}/`;
    if (a.startsWith(b) || b.startsWith(a)) throw errorCon("sin_base");
    return ruta;
  }

  function mismoTexto(datos, f) {
    if (k.sha256(datos).toString("hex") === f.sha256) return true;
    const sinRetorno = Buffer.from(datos.toString("latin1").replace(/\r\n/g, "\n"), "latin1");
    return sinRetorno.length === f.bytes && k.sha256(sinRetorno).toString("hex") === f.sha256;
  }

  function repasar(lista) {
    const base = destino();
    const conocidas = new Set(lista.map((f) => f.ruta));
    const cambiados = [];
    const ajenos = [];
    for (const f of lista) {
      let datos = null;
      try {
        datos = leer(base, f.ruta, k.TOPES.fichero);
      } catch (fallo) {
        if (fallo.motivo !== "tamano") throw fallo;
      }
      if (!datos || !mismoTexto(datos, f)) cambiados.push(f.ruta);
    }
    for (const carpeta of ["nucleo", "adaptadores"]) {
      if (!carpetaDe(base, `${carpeta}/x`, false)) continue;
      for (const nombre of fs.readdirSync(`${base}/${carpeta}`)) {
        const ruta = `${carpeta}/${nombre}`;
        if (/\.lua$/i.test(nombre) && !conocidas.has(ruta)) ajenos.push(ruta);
      }
    }
    return { cambiados, ajenos };
  }

  function copiar(rutas) {
    const base = destino();
    const ficheros = [];
    for (const ruta of rutas) {
      const datos = leer(base, ruta, k.TOPES.fichero);
      if (datos) ficheros.push([ruta, datos.toString("base64")]);
    }
    return ficheros;
  }

  function coherente(version) {
    try {
      return repasar(version.ficheros).cambiados.length === 0;
    } catch (fallo) {
      return false;
    }
  }

  function leerCopia(nombre) {
    const v = k.leerJson(leer(e.raiz, nombre, 16777216), 16777216);
    const de = k.esObjeto(v) && v.formato === 1 && k.esObjeto(v.puesta) && k.leerPuesta(Buffer.from(JSON.stringify(v.puesta)));
    if (!de || !Array.isArray(v.ficheros) || v.ficheros.length === 0) return null;
    const ficheros = new Map();
    for (const par of v.ficheros) {
      if (!Array.isArray(par) || (!k.esRuta(par[0]) && !RUTA_AJENA.test(String(par[0])))) return null;
      const datos = k.deBase64(par[1], k.TOPES.fichero);
      if (!datos || k.sha256(datos).toString("hex") !== par[2]) return null;
      ficheros.set(par[0], datos);
    }
    return { puesta: de, ficheros };
  }

  function limpiarNuevos(rutas) {
    for (const ruta of rutas) {
      try {
        const base = destino();
        if (carpetaDe(base, ruta, false) && mirar(`${base}/${ruta}.nuevo`)) fs.unlinkSync(`${base}/${ruta}.nuevo`);
      } catch (fallo) {
        continue;
      }
    }
  }

  function copiaBuena(nombre) {
    try {
      return leerCopia(nombre);
    } catch (fallo) {
      return null;
    }
  }

  function soltarPrevia() {
    quitarSuelto(`${e.raiz}/${PREVIA}`);
    quitarSuelto(`${e.raiz}/${PREVIA}.nuevo`);
  }

  function ordenarCopias() {
    try {
      const previa = copiaBuena(PREVIA);
      if (previa && previa.puesta.serie < puesta.serie) {
        hueco(e.raiz, COPIA, false);
        fs.renameSync(`${e.raiz}/${PREVIA}`, `${e.raiz}/${COPIA}`);
      }
    } catch (fallo) {
      return;
    }
    soltarPrevia();
  }

  function quitarSobrantes() {
    const base = destino();
    const suyas = new Set(puesta.ficheros.map((f) => f.ruta.toLowerCase()));
    const nuestras = [estado.nueva, ...[PREVIA, COPIA].map((n) => (copiaBuena(n) || {}).puesta)].filter(Boolean).flatMap((v) => v.ficheros);
    for (const f of nuestras) {
      if (suyas.has(f.ruta.toLowerCase())) continue;
      try {
        const datos = leer(base, f.ruta, k.TOPES.fichero);
        if (datos && mismoTexto(datos, f)) quitar(base, f.ruta);
      } catch (fallo) {
        continue;
      }
    }
  }

  function restaurar(origen, nueva) {
    const copia = leerCopia(origen);
    if (!copia) throw errorCon("sin_copia");
    const base = destino();
    const quedan = new Set([...copia.ficheros.keys()].map((r) => r.toLowerCase()));
    for (const [ruta, datos] of copia.ficheros) escribirNuevo(base, ruta, datos);
    for (const ruta of copia.ficheros.keys()) colocar(base, ruta);
    for (const f of nueva.ficheros) if (!quedan.has(f.ruta.toLowerCase())) quitar(base, f.ruta);
    guardarPropio("instalada.json", copia.puesta);
    puesta = copia.puesta;
  }

  function descarte(serie, motivo) {
    return estado.descartada && estado.descartada.serie > serie ? estado.descartada : { serie, motivo };
  }

  function asentar() {
    const { nueva, fase } = estado;
    const vuelta = puesta.serie < nueva.serie;
    const motivo = fase === "deshaciendo" ? estado.motivo : fase === "probando" ? (estado.cortes > 0 ? "tumba" : "muda") : null;
    const pega = puesta.serie === nueva.serie ? estado.pega : null;
    limpiarNuevos([...puesta.ficheros, ...nueva.ficheros].map((f) => f.ruta));
    quitarSobrantes();
    ordenarCopias();
    if (vuelta && motivo) fijar("deshecha", motivo, nueva.serie);
    else if (pega) fijar("detenida", pega, puesta.serie);
    else fijarReposo();
    const descartada = vuelta ? (motivo ? descarte(nueva.serie, motivo) : estado.descartada) : estado.descartada && estado.descartada.serie > puesta.serie ? estado.descartada : null;
    guardar({ ...EN_REPOSO, descartada, suelo: Math.max(estado.suelo, puesta.suelo), callada: pega ? puesta.serie : estado.callada, informe });
    e.decir(vuelta && motivo ? t("deshecha", { v: nueva.version, m: razon(motivo), a: puesta.version }) : t("en_su_sitio", { v: puesta.version }));
  }

  function aMano() {
    try {
      const datos = leer(e.raiz, "instalada.json", k.TOPES.manifiesto);
      const leida = datos && k.leerPuesta(datos);
      return leida && JSON.stringify(leida) !== JSON.stringify(puesta) && coherente(leida) ? leida : null;
    } catch (fallo) {
      return null;
    }
  }

  function adoptar(mano) {
    puesta = mano;
    if (estado.fase === "reposo") ordenarCopias();
    else asentar();
  }

  function reiniciar() {
    e.recurso.refrescar();
    const paro = e.recurso.parar();
    if (!paro && e.recurso.estado() === "started") return "parar";
    return e.recurso.arrancar() ? null : "arrancar";
  }

  function recibir(texto) {
    if (typeof texto !== "string" || texto.length > 2048) return;
    const r = k.leerJson(Buffer.from(texto, "utf8"), 2048);
    if (!k.esObjeto(r) || r.n !== pregunta.n || (r.de !== "lua" && r.de !== "node")) return;
    pregunta[r.de] = r;
  }

  function emitir(evento, valor) {
    emitiendo += 1;
    try {
      e.emitir(evento, valor);
    } finally {
      emitiendo -= 1;
    }
  }

  async function salirDeHuddle() {
    while (emitiendo > 0) await dormir(0);
  }

  async function preguntar() {
    pregunta = { n: pregunta.n + 1, lua: null, node: null };
    const esta = pregunta;
    emitir("huddle:actualizador:pregunta", esta.n);
    if (!esta.lua || !esta.node) await dormir(50);
    return esta;
  }

  function fijar(estadoNuevo, motivo, objetivo, cambiados = []) {
    const limpios = cambiados.map((c) => c.replace(/[^\w./ -]/g, "_").slice(0, 96));
    informe = { estado: estadoNuevo, motivo, objetivo, cambiados: limpios.slice(0, CAMBIADOS_MAXIMOS), mas: Math.max(0, limpios.length - CAMBIADOS_MAXIMOS) };
  }

  function estaCallada() {
    return Boolean(estado && puesta) && estado.callada === puesta.serie;
  }

  function fijarReposo() {
    if (estaCallada()) fijar("detenida", "sin_contacto", puesta.serie);
    else fijar("al_dia", null, null);
  }

  function reponerInforme(r) {
    const { motivo, objetivo } = informe;
    if (enPausa() || !estaCallada() || objetivo === puesta.serie || motivo === "sin_parar" || motivo === "sin_reponer") return;
    if ((r.version && r.version.serie === objetivo) || (estado.descartada && estado.descartada.serie === objetivo)) return;
    fijarReposo();
    apuntar({ informe });
  }

  async function probar(version, conContacto) {
    let desde = e.ahora();
    let antes = desde;
    let vivo = false;
    let firme = null;
    let arrancado = e.recurso.estado() === "started";
    let paradas = 0;
    let sinHuddle = false;
    const bien = (x) => Boolean(x) && x.vivo === true && x.v === version;
    for (;;) {
      await dormir(TIEMPOS.pasoMs);
      const ahora = e.ahora();
      if (e.recurso.estado() !== "started") {
        desde += ahora - antes;
        antes = ahora;
        paradas += 1;
        firme = null;
        if (paradas >= PARADAS_MAXIMAS) return arrancado ? "detenido" : "muda";
        continue;
      }
      arrancado = true;
      antes = ahora;
      const { lua, node } = await preguntar();
      const ahoraVivo = bien(lua) && (bien(node) || !conContacto);
      vivo = vivo || ahoraVivo;
      if (!vivo && ahora - desde >= TIEMPOS.vidaMs) return "muda";
      if (ahoraVivo && (!conContacto || lua.contacto === true)) return null;
      firme = ahoraVivo ? (firme === null ? ahora : firme) : null;
      if (firme !== null && ahora - firme >= TIEMPOS.firmeMs && estado.arranques > 0) apuntar({ arranques: 0 });
      if (vivo && ahora - desde >= TIEMPOS.contactoMs) {
        if (!ahoraVivo) return "muda";
        const contesta = (await consultar(false)) === 200;
        if (contesta && !sinHuddle) return "sin_contacto";
        sinHuddle = !contesta;
        if (estado.cortes > 0) apuntar({ arranques: 0, cortes: 0 });
        desde = e.ahora();
        antes = desde;
        paradas = 0;
      }
    }
  }

  async function confirmar(pega = null) {
    const mano = aMano();
    if (mano) return adoptar(mano);
    const { nueva } = estado;
    const anterior = puesta.version;
    if (estado.pega !== pega) guardar({ pega });
    puesta = { ...nueva, puesta: e.ahora() };
    guardarPropio("instalada.json", puesta);
    ordenarCopias();
    if (pega) fijar("detenida", pega, nueva.serie);
    else fijar("al_dia", null, null);
    const cuenta = pega ? {} : { intentos: sinIntento(), buenas: [...delDia(estado.buenas), e.ahora()] };
    guardar({ ...EN_REPOSO, ...cuenta, descartada: null, suelo: Math.max(estado.suelo, nueva.suelo), callada: pega ? nueva.serie : null, informe });
    e.decir(t(pega ? "sin_contacto_suelo" : "puesta", { v: nueva.version, a: anterior }));
    return undefined;
  }

  async function prepararVuelta() {
    const momento = await esperarMomento(() => null, true);
    await preparar(momento.cerrar);
  }

  async function sinVuelta(motivo, serie, pega = "sin_reponer") {
    const { lua } = await preguntar();
    const sigue = Boolean(lua) && lua.vivo === true;
    fijar(sigue ? "detenida" : "parado", sigue ? pega : motivo, serie);
    apuntar({ informe });
    e.decir(t(sigue ? pega : "sin_vuelta", { a: puesta.version }));
  }

  async function volver(motivo, origen = PREVIA) {
    const { nueva } = estado;
    const preparada = origen === COPIA;
    let mano = null;
    let negado = null;
    apuntar({ fase: "deshaciendo", motivo, origen });
    for (let vez = 0; vez < 2; vez += 1) {
      if (vez > 0) await dormir(2000);
      negado = null;
      try {
        if (!mano) {
          mano = aMano();
          if (mano) adoptar(mano);
          else restaurar(origen, nueva);
        }
        if (vez > 0 || !preparada) await prepararVuelta();
        negado = reiniciar();
        if (negado) continue;
        if (mano) return;
        fijar("deshecha", motivo, nueva.serie);
        guardar({ ...EN_REPOSO, descartada: descarte(nueva.serie, motivo), informe });
      } catch (fallo) {
        continue;
      }
      const prueba = await probar(puesta.version, false);
      if (!prueba || prueba === "detenido") {
        if (origen === PREVIA) soltarPrevia();
        if (!preparada) e.decir(t("deshecha", { v: nueva.version, m: razon(motivo), a: puesta.version }));
        return;
      }
    }
    await sinVuelta(motivo, nueva.serie, negado === "parar" ? "sin_parar" : "sin_reponer");
  }

  async function recoger(motivo) {
    const { nueva } = estado;
    apuntar({ ...(estado.fase === "al_reiniciar" ? { intentos: sinIntento() } : {}), fase: "deshaciendo", motivo, origen: PREVIA });
    await salirDeHuddle();
    try {
      restaurar(PREVIA, nueva);
      e.recurso.refrescar();
    } catch (fallo) {
      await sinVuelta(motivo, nueva.serie);
      return;
    }
    if (motivo) fijar("detenida", motivo, nueva.serie);
    else fijarReposo();
    guardar({ ...EN_REPOSO, descartada: motivo ? descarte(nueva.serie, motivo) : estado.descartada, informe });
    soltarPrevia();
    e.decir(t(motivo ? "retirada_espera" : "recogida", { v: nueva.version, a: puesta.version }));
  }

  async function terminarPrueba() {
    const { nueva } = estado;
    const fallo = await probar(nueva.version, true);
    if (fallo === "detenido") await recoger(null);
    else if (fallo === "sin_contacto" && puesta.serie < Math.max(estado.suelo, nueva.suelo)) await confirmar(fallo);
    else if (fallo) await volver(fallo);
    else await confirmar();
    if (estado.fase === "reposo" && estado.retiradas.includes(puesta.serie) && !permitida()) await retirar(puesta.serie);
  }

  function enPausa() {
    return estado.pausa.activa || pausaDicha;
  }

  function permitida() {
    if (!e.encendida()) return "apagada_local";
    if (!activa) return "apagada";
    return null;
  }

  async function ponerseAlDia() {
    if (consultando) await consultando;
    else if (e.ahora() - ultimaConsulta >= TIEMPOS.repasoMs) await consultar(false);
  }

  async function esperarMomento(corte, vuelta = false) {
    const limite = e.ahora() + (vuelta ? TIEMPOS.vueltaMs : TIEMPOS.plazoMs);
    let alDia = vuelta;
    for (;;) {
      const motivo = corte();
      if (motivo) return { motivo };
      const tarde = e.ahora() >= limite;
      let momento = null;
      if (e.recurso.estado() === "started") {
        const { lua } = await preguntar();
        if (!lua && vuelta) return { cerrar: false };
        const reinicia = !vuelta && Boolean(lua) && typeof lua.reinicio === "number" && lua.reinicio <= TIEMPOS.reinicioS;
        const gente = lua ? Number(lua.conectando) + Number(lua.cola) : 0;
        if (lua && !reinicia && gente === 0 && lua.envio === false) momento = { cerrar: false };
        else if (tarde && !reinicia) momento = { cerrar: gente > 0 };
      } else if (vuelta) {
        return { cerrar: false };
      } else if (tarde) {
        return { motivo: "parado" };
      }
      if (momento && alDia) return momento;
      if (!alDia && (momento || e.ahora() >= limite - TIEMPOS.descargaMs - TIEMPOS.pasoMs)) {
        alDia = true;
        await ponerseAlDia();
      } else {
        await dormir(TIEMPOS.pasoMs);
      }
    }
  }

  async function preparar(cerrar) {
    emitir("huddle:actualizador:prepara", cerrar);
    if (cerrar) await dormir(TIEMPOS.cierreMs);
    await salirDeHuddle();
  }

  async function descargar(serie, pieza, tope) {
    const r = await e.pedir({ metodo: "GET", url: `${e.base}${RUTA_VERSIONES}/${serie}/${pieza}`, tope, plazoMs: TIEMPOS.descargaMs });
    if (r.codigo !== 200) throw errorCon("descarga");
    return r.datos;
  }

  async function traer(serie) {
    let piezas;
    try {
      piezas = {
        manifiesto: await descargar(serie, "manifiesto.json", k.TOPES.manifiesto),
        firma: await descargar(serie, "construccion.txt", k.TOPES.firma),
        aprobacion: await descargar(serie, "aprobacion.json", k.TOPES.aprobacion)
      };
    } catch (fallo) {
      throw errorCon("descarga");
    }
    const v = comprobar(serie, piezas);
    if (v.motivo) throw errorCon(v.motivo);
    if (v.manifiesto.serie > estado.vista) guardar({ vista: v.manifiesto.serie });
    let paquete;
    try {
      paquete = await descargar(serie, "paquete.json", Math.min(k.TOPES.paquete, v.manifiesto.paquete.bytes));
    } catch (fallo) {
      throw errorCon("descarga");
    }
    const ficheros = k.abrirPaquete(v.manifiesto, paquete);
    if (!ficheros) throw errorCon("paquete");
    return { piezas, manifiesto: v.manifiesto, ficheros };
  }

  function comprobar(serie, piezas) {
    return k.comprobarVersion({ llaves, ...piezas, ahora: e.ahora(), serie, puesta: puesta.serie, vista: Math.max(estado.vista, puesta.serie), descartada: estado.descartada ? estado.descartada.serie : null });
  }

  function detener(motivo, serie, cambiados) {
    const cerrado = ["firma_construccion", "aprobacion", "caducada", "serie", "manifiesto", "paquete", "tamano"].includes(motivo);
    fijar(motivo === "parado" ? "parado" : "detenida", motivo === "parado" ? null : motivo, serie, cambiados);
    apuntar({ informe });
    if (motivo === "cambiados") e.decir(t("cambiados", { f: [...informe.cambiados, ...(informe.mas ? [`+${informe.mas}`] : [])].join(", ") }));
    else if (motivo === "parado") e.decir(t("parado"));
    else e.decir(t(cerrado ? "rechazada" : "detenida", { s: serie, m: razon(motivo) }));
  }

  function abandonar(rutas) {
    limpiarNuevos(rutas);
    soltarPrevia();
    fijarReposo();
    apuntar({ fase: "reposo", nueva: null, informe });
  }

  function guardarCambiados(rutas) {
    let carpeta = `cambiados/${puesta.version}`;
    for (let i = 2; mirar(`${e.raiz}/${carpeta}`); i += 1) carpeta = `cambiados/${puesta.version}-${i}`;
    const base = destino();
    for (const ruta of rutas) {
      const datos = leer(base, ruta, k.TOPES.fichero);
      if (!datos) continue;
      escribirNuevo(e.raiz, `${carpeta}/${ruta}`, datos);
      colocar(e.raiz, `${carpeta}/${ruta}`);
    }
  }

  function nuevosIntactos(ficheros) {
    const base = destino();
    return [...ficheros].every(([ruta, datos]) => {
      const nuevo = leer(base, `${ruta}.nuevo`, k.TOPES.fichero);
      return Boolean(nuevo) && nuevo.equals(datos);
    });
  }

  function igualQueCopia(copia, repaso) {
    const base = destino();
    const ahora = repasar(puesta.ficheros);
    if (ahora.ajenos.join("|") !== repaso.ajenos.join("|") || ahora.cambiados.join("|") !== repaso.cambiados.join("|")) return false;
    return copia.every(([ruta, texto]) => {
      const datos = leer(base, ruta, k.TOPES.fichero);
      return Boolean(datos) && datos.toString("base64") === texto;
    });
  }

  async function instalar(serie, version, pisar) {
    espera = { serie, motivo: null };
    fijar("descargando", null, serie);
    e.decir(t("descargando", { v: version }));
    if (!e.recurso.puedeRefrescar()) return detener("sin_refresco", serie);
    let repaso;
    try {
      repaso = repasar(puesta.ficheros);
    } catch (fallo) {
      return detener(fallo.motivo || "sin_escritura", serie);
    }
    const tocados = [...repaso.cambiados, ...repaso.ajenos];
    if (tocados.length > 0 && pisar !== serie) return detener("cambiados", serie, tocados);
    let v;
    try {
      v = await traer(serie);
    } catch (fallo) {
      return detener(fallo.motivo || "sin_escritura", serie);
    }
    const { manifiesto, ficheros, piezas } = v;
    const nueva = { formato: 1, serie, version: manifiesto.version, suelo: manifiesto.suelo, puesta: null, ficheros: manifiesto.ficheros };
    const rutas = [...ficheros.keys()];
    let copia;
    try {
      guardar({ fase: "descargada", intentos: conIntento() });
      copia = copiar([...puesta.ficheros.map((f) => f.ruta), ...repaso.ajenos]);
      guardarPropio(PREVIA, { formato: 1, puesta, ficheros: copia.map(([ruta, texto]) => [ruta, texto, k.sha256(Buffer.from(texto, "base64")).toString("hex")]) });
      const leida = leerCopia(PREVIA);
      if (!leida || leida.ficheros.size !== copia.length) throw errorCon("sin_escritura");
      guardar({ fase: "copiada", nueva });
      for (const [ruta, datos] of ficheros) escribirNuevo(destino(), ruta, datos);
      guardar({ intentos: sinIntento() });
    } catch (fallo) {
      abandonar(rutas);
      return detener(fallo.motivo || "sin_escritura", serie);
    }
    fijar("esperando", null, serie);
    e.decir(t("esperando", { v: manifiesto.version, c: k.codigoCorto(piezas.manifiesto) }));
    consultar(false);
    const corte = () => permitida() || (enPausa() ? "pausa" : null) || espera.motivo || comprobar(serie, piezas).motivo;
    const momento = await esperarMomento(corte);
    if (momento.motivo) {
      abandonar(rutas);
      if (momento.motivo === "retirada") {
        fijar("detenida", "retirada", serie);
        guardar({ descartada: descarte(serie, "retirada"), informe });
        e.decir(t("retirada_espera", { v: manifiesto.version, a: puesta.version }));
      } else if (!["apagada", "apagada_local", "pausa", "cambio"].includes(momento.motivo)) {
        detener(momento.motivo, serie);
      }
      return undefined;
    }
    let intacto = false;
    try {
      guardar({ intentos: conIntento() });
      if (!nuevosIntactos(ficheros)) throw errorCon("escritura");
      intacto = igualQueCopia(copia, repaso);
      if (intacto && tocados.length > 0) guardarCambiados(tocados);
    } catch (fallo) {
      abandonar(rutas);
      return detener(fallo.motivo || "sin_escritura", serie);
    }
    if (!intacto) {
      apuntar({ intentos: sinIntento() });
      abandonar(rutas);
      return detener("cambiados", serie, tocados);
    }
    espera = null;
    await preparar(momento.cerrar);
    e.decir(t("aplicando", { v: manifiesto.version }));
    let sinReinicio = null;
    try {
      const base = destino();
      guardar({ ...EN_REPOSO, fase: "escribiendo", nueva });
      for (const ruta of rutas) colocar(base, ruta);
      const quedan = new Set(rutas.map((r) => r.toLowerCase()));
      for (const [ruta] of copia) if (!quedan.has(ruta.toLowerCase())) quitar(base, ruta);
      guardar({ fase: "probando" });
      sinReinicio = reiniciar();
    } catch (fallo) {
      if (estado.fase !== "escribiendo" && estado.fase !== "probando") {
        abandonar(rutas);
        return detener(fallo.motivo || "sin_escritura", serie);
      }
      return volver("escritura");
    }
    if (sinReinicio === "parar") {
      fijar("esperando", "al_reiniciar", serie);
      guardar({ fase: "al_reiniciar", informe });
      e.decir(t("al_reiniciar", { v: manifiesto.version }));
      return undefined;
    }
    if (sinReinicio) return volver("muda");
    fijar("probando", null, serie);
    return terminarPrueba();
  }

  async function retirar(serie) {
    const copia = copiaBuena(COPIA);
    if (!copia || copia.puesta.serie >= puesta.serie || copia.puesta.serie < Math.max(estado.suelo, puesta.suelo)) return detener("sin_copia", serie);
    const momento = await esperarMomento(permitida);
    if (momento.motivo) return undefined;
    const { cambiados } = repasar(puesta.ficheros);
    if (cambiados.length > 0) guardarCambiados(cambiados);
    await preparar(momento.cerrar);
    guardar({ fase: "deshaciendo", motivo: "retirada", origen: COPIA, nueva: { ...puesta }, intentos: conIntento(), buenas: delDia(estado.buenas).slice(0, -1) });
    e.decir(t("retirada", { v: puesta.version, a: copia.puesta.version }));
    return volver("retirada", COPIA);
  }

  function recordarLlaves() {
    const previas = new Map(estado ? estado.usadas : []);
    usadas = k.usadasDe(llaves, previas);
    const cambia = [...usadas].some(([id, datos]) => previas.get(id) !== datos);
    if (estado && !bloqueo && cambia && k.leerUsadas([...usadas])) apuntar({ usadas: [...usadas] });
  }

  function cambiarLlaves(cambios) {
    if (!estado) return;
    for (const cambio of cambios) {
      const r = k.comprobarLlaves(llaves, cambio, usadas);
      if (!r) continue;
      guardar({ usadas: [...r.usadas] });
      usadas = r.usadas;
      guardarPropio("llaves.json", r.datos);
      llaves = r.llaves;
      e.decir(t("llaves_nuevas", { s: llaves.serie }));
    }
  }

  function atenderPausa(r) {
    const { n, activa: parada, firmada } = estado.pausa;
    pausaDicha = Boolean(r.pausa) && r.pausa.activa;
    const tope = Math.floor(e.ahora() / MINUTO_MS) + ADELANTO_PAUSA;
    const dicha = pausaDicha ? Math.min(r.pausa.n, tope) : 0;
    if (pausaDicha && dicha >= n && !(parada && dicha === n)) {
      guardar({ pausa: { n: dicha, activa: true, firmada } });
      if (!parada) e.decir(t("pausa"));
    }
    const vale = r.reanudar && r.reanudar.n >= (estado.pausa.activa ? estado.pausa.n : firmada + 1) && k.aprobacionBuena(llaves, k.retoReanudar(r.reanudar.n), r.reanudar.aprobacion);
    if (vale && r.reanudar.n > tope) {
      if (!relojDicho) e.decir(t("reloj", { m: r.reanudar.n - tope + ADELANTO_PAUSA }));
      relojDicho = true;
    } else if (vale) {
      relojDicho = false;
      guardar({ pausa: { n: Math.max(estado.pausa.n, r.reanudar.n), activa: false, firmada: r.reanudar.n } });
      if (pausaDicha && r.pausa.n <= r.reanudar.n) pausaDicha = false;
    }
  }

  function retirada(r, serie) {
    return Boolean(r.retirar) && r.retirar.serie === serie && k.aprobacionBuena(llaves, k.retoRetirar(serie), r.retirar.aprobacion);
  }

  function quitada(r, serie) {
    return estado.retiradas.includes(serie) || retirada(r, serie);
  }

  function recordarRetirada(r) {
    const serie = r.retirar && r.retirar.serie;
    if (!serie || estado.retiradas.includes(serie) || !retirada(r, serie)) return;
    const retiradas = [...estado.retiradas, serie].sort((a, b) => b - a).slice(0, RETIRADAS_MAXIMAS);
    if (retiradas.includes(serie)) apuntar({ retiradas });
  }

  function repasarEspera(r) {
    if (retirada(r, espera.serie)) espera.motivo = "retirada";
    else if (!espera.motivo && !permitida() && !enPausa() && (!r.version || r.version.serie !== espera.serie)) espera.motivo = "cambio";
  }

  function empezar(tarea) {
    trabajo = tarea()
      .catch((fallo) => e.decir(t("fallo", { m: razon(fallo.motivo || fallo.code || "interno") })))
      .then(() => {
        trabajo = null;
        espera = null;
        return puedeContar() ? informar() : 0;
      });
  }

  function atender(r, empujon) {
    activa = r.activa;
    cambiarLlaves(r.llaves);
    atenderPausa(r);
    recordarRetirada(r);
    if (trabajo) {
      if (espera) repasarEspera(r);
      return;
    }
    if (estado.fase === "al_reiniciar") {
      const fuera = quitada(r, estado.nueva.serie);
      if (fuera || enPausa() || permitida()) empezar(() => recoger(fuera ? "retirada" : null));
      return;
    }
    if (estado.fase !== "reposo") return;
    reponerInforme(r);
    if (permitida()) return;
    if (quitada(r, puesta.serie)) {
      if (informe.motivo === "sin_copia" && informe.objetivo === puesta.serie) return;
      empezar(() => retirar(puesta.serie));
      return;
    }
    if (!r.version || enPausa() || e.recurso.estado() !== "started") return;
    const { serie, version } = r.version;
    const otraVez = Boolean(r.reintentar) && r.reintentar.serie === serie && r.reintentar.n > estado.reintento;
    if (otraVez) guardar({ reintento: r.reintentar.n, descartada: estado.descartada && estado.descartada.serie === serie && estado.descartada.motivo !== "retirada" ? null : estado.descartada });
    if (!k.serieAceptable(serie, puesta.serie, Math.max(estado.vista, puesta.serie), estado.descartada ? estado.descartada.serie : null) || estado.retiradas.includes(serie)) return;
    const ahora = e.ahora();
    const pisa = r.pisar === serie && informe.motivo === "cambiados" && informe.objetivo === serie;
    if (!otraVez && !pisa && intento.serie === serie && ahora - intento.en < (empujon ? TIEMPOS.repetirAvisadoMs : TIEMPOS.repetirMs)) return;
    intento = { serie, en: ahora };
    if (topeDelDia()) {
      if (informe.motivo !== "tope" || informe.objetivo !== serie) empezar(async () => detener("tope", serie));
      return;
    }
    empezar(() => instalar(serie, version, r.pisar));
  }

  function numeroCopia() {
    const copia = copiaBuena(COPIA);
    return copia && copia.puesta.serie < puesta.serie ? copia.puesta.serie : null;
  }

  function cuerpoBloqueado(sinVida, vida) {
    const { serie, version, puesta: cuando } = puesta || { serie: 0, version: null, puesta: null };
    return {
      v: 1,
      serie,
      version,
      puesta: cuando,
      vista: Math.max(estado ? estado.vista : 0, serie),
      copia: null,
      llaves: llaves.serie,
      encendida: e.encendida(),
      pausa: 0,
      pausada: false,
      estado: sinVida ? "parado" : "detenida",
      motivo: e.encendida() ? bloqueo : "apagada_local",
      objetivo: null,
      cambiados: [],
      masCambiados: 0,
      sinContacto: estaCallada(),
      vida
    };
  }

  async function cuerpoConsulta() {
    const { lua, node } = await preguntar();
    const version = (x) => (x && k.esVersion(x.v) ? x.v : null);
    const vida = { lua: version(lua), node: version(node) };
    const sinVida = !trabajo && (e.recurso.estado() !== "started" || !lua || lua.vivo !== true);
    if (estaCallada() && lua && lua.v === puesta.version && lua.contacto === true) {
      if (informe.motivo === "sin_contacto" && informe.objetivo === puesta.serie) fijar("al_dia", null, null);
      apuntar({ callada: null, informe });
    }
    if (bloqueo) return cuerpoBloqueado(sinVida, vida);
    const quieto = !trabajo && estado.fase === "reposo";
    const parado = quieto && sinVida;
    const repuesto = informe.motivo && informe.objetivo ? "deshecha" : "al_dia";
    return {
      v: 1,
      serie: puesta.serie,
      version: puesta.version,
      puesta: puesta.puesta,
      vista: Math.max(estado.vista, puesta.serie),
      copia: numeroCopia(),
      llaves: llaves.serie,
      encendida: e.encendida(),
      pausa: estado.pausa.n,
      pausada: estado.pausa.activa === true,
      estado: parado ? "parado" : quieto && informe.estado === "parado" ? repuesto : informe.estado,
      motivo: e.encendida() ? informe.motivo : "apagada_local",
      objetivo: informe.objetivo,
      cambiados: informe.cambiados,
      masCambiados: informe.mas,
      sinContacto: estaCallada(),
      vida
    };
  }

  async function pedirConsulta(empujon) {
    try {
      const cuerpo = await cuerpoConsulta();
      const r = await e.pedir({ metodo: "POST", url: `${e.base}${RUTA_CONSULTA}`, cuerpo: JSON.stringify(cuerpo), cabeceras: { "content-type": "application/json", authorization: `Bearer ${e.clave}` }, tope: k.TOPES.respuesta, plazoMs: TIEMPOS.descargaMs });
      const respuesta = r.codigo === 200 ? k.leerRespuesta(r.datos) : null;
      if (respuesta && !bloqueo) atender(respuesta, empujon);
      return r.codigo === 200 && !respuesta ? 0 : r.codigo;
    } catch (fallo) {
      return 0;
    }
  }

  function consultar(empujon) {
    if (consultando) return consultando;
    ultimaConsulta = e.ahora();
    consultando = pedirConsulta(empujon).then((codigo) => {
      consultando = null;
      return codigo;
    });
    return consultando;
  }

  function informar() {
    return (consultando || Promise.resolve()).then(() => consultar(false));
  }

  function avisar() {
    if (avisoPuesto || !puedeContar()) return;
    avisoPuesto = true;
    e.programar(() => {
      (consultando || Promise.resolve()).then(() => {
        avisoPuesto = false;
        consultar(true);
      });
    }, Math.max(TIEMPOS.pasoMs, ultimaConsulta + TIEMPOS.frenoMs - e.ahora()));
  }

  function lista() {
    return Boolean(estado && puesta && llaves && llaves.construccion && e.base && e.clave);
  }

  function puedeContar() {
    return Boolean(e.base && e.clave && (bloqueo || lista()));
  }

  function cadaHora() {
    e.programar(() => {
      consultar(false);
      cadaHora();
    }, Math.round(TIEMPOS.consultaMs * (0.9 + e.azar() * 0.2)));
  }

  async function recargar() {
    await dormir(TIEMPOS.pasoMs);
    if (e.recurso.estado() !== "started") {
      e.recurso.refrescar();
      return;
    }
    await prepararVuelta();
    reiniciar();
  }

  async function igualarMemoria() {
    await dormir(TIEMPOS.pasoMs);
    if (e.recurso.estado() !== "started") return;
    const { lua } = await preguntar();
    if (!lua || lua.v === puesta.version) return;
    await prepararVuelta();
    reiniciar();
  }

  function recuperar() {
    const { fase, nueva } = estado;
    if (fase === "reposo") {
      ordenarCopias();
      if (informe.motivo === "sin_parar") {
        fijarReposo();
        apuntar({ informe });
      }
      return null;
    }
    if (fase === "descargada" || fase === "copiada") {
      limpiarNuevos([...puesta.ficheros, ...(nueva ? nueva.ficheros : [])].map((f) => f.ruta));
      ordenarCopias();
      guardar({ fase: "reposo", nueva: null });
      return null;
    }
    const origen = estado.origen === COPIA ? COPIA : PREVIA;
    const retirando = fase === "deshaciendo" && origen === COPIA && puesta.serie === nueva.serie;
    const entera = coherente(puesta);
    const enSuSitio = puesta.serie >= nueva.serie ? entera || fase !== "deshaciendo" : entera && !coherente(nueva);
    if (enSuSitio && !retirando) {
      asentar();
      return igualarMemoria;
    }
    if (fase === "probando" || fase === "al_reiniciar") {
      const corte = fase === "al_reiniciar" || estado.parada ? 0 : 1;
      const arranques = estado.arranques + corte;
      const cortes = estado.cortes + corte;
      if (arranques < 2 && cortes < CORTES_MAXIMOS) {
        guardar({ fase: "probando", arranques, cortes, parada: false });
        fijar("probando", null, nueva.serie);
        return terminarPrueba;
      }
      guardar({ fase: "deshaciendo", motivo: "tumba", origen });
    }
    const motivo = estado.fase === "escribiendo" ? null : estado.motivo;
    try {
      restaurar(origen, nueva);
    } catch (fallo) {
      if (!retirando || !coherente(puesta)) throw fallo;
      fijar("detenida", "sin_copia", puesta.serie);
      guardar({ ...EN_REPOSO, informe });
      e.decir(t("detenida", { m: razon("sin_copia") }));
      return null;
    }
    e.decir(motivo ? t("deshecha", { v: nueva.version, m: razon(motivo), a: puesta.version }) : t("repuesta", { a: puesta.version }));
    if (motivo) fijar("deshecha", motivo, nueva.serie);
    else fijarReposo();
    guardar({ ...EN_REPOSO, descartada: motivo ? descarte(nueva.serie, motivo) : estado.descartada, informe });
    if (origen === PREVIA) soltarPrevia();
    return recargar;
  }

  function arrancar() {
    let ilegible = null;
    const intentar = (leerlo, motivo) => {
      try {
        return leerlo();
      } catch (fallo) {
        ilegible = ilegible || motivo;
        e.decir(t("detenida", { m: razon(fallo.motivo || fallo.code || "interno") }));
        return null;
      }
    };
    estado = intentar(leerEstado, "sin_estado");
    if (!estado && !ilegible) {
      ilegible = "sin_estado";
      e.decir(t("estado_malo"));
    }
    puesta = intentar(() => {
      const base = leer(e.raiz, "instalada.json", k.TOPES.manifiesto);
      return base && k.leerPuesta(base);
    }, "sin_base");
    if (estado && k.esObjeto(estado.informe) && typeof estado.informe.estado === "string" && Array.isArray(estado.informe.cambiados)) informe = estado.informe;
    let pendiente = null;
    if (estado && puesta) {
      try {
        pendiente = recuperar();
      } catch (fallo) {
        fijar("parado", fallo.motivo || "sin_escritura", estado.nueva ? estado.nueva.serie : null);
        e.decir(t("sin_vuelta"));
      }
      if (estado.vista < puesta.serie) estado.vista = puesta.serie;
    }
    try {
      const datos = leer(e.raiz, "llaves.json", k.TOPES.llaves);
      llaves = datos && k.leerLlaves(datos);
    } catch (fallo) {
      llaves = null;
    }
    if (!llaves) e.decir(t("llaves_malas"));
    else if (!llaves.construccion) e.decir(t("sin_llaves"));
    else if (!puesta && !ilegible) e.decir(t("sin_base"));
    else if (!ilegible && !e.encendida()) e.decir(t("apagada"));
    if (!llaves) bloqueo = ilegible || "sin_llaves";
    else if (llaves.construccion) bloqueo = ilegible || (puesta ? null : "sin_base");
    if (!llaves) llaves = { serie: 0, construccion: null, aprobacion: new Map() };
    recordarLlaves();
    if (pendiente) empezar(pendiente);
    if (!puedeContar()) return false;
    e.programar(() => consultar(false), 10000 + Math.round(e.azar() * 20000));
    cadaHora();
    return lista() && !bloqueo;
  }

  function olvidarParada(n) {
    if (n !== avisosParada || !estado.parada) return;
    try {
      guardar({ parada: false });
    } catch (fallo) {
      e.programar(() => olvidarParada(n), TIEMPOS.paradaMs);
    }
  }

  function apagando() {
    if (!estado || estado.fase !== "probando") return;
    if (!estado.parada) apuntar({ parada: true });
    avisosParada += 1;
    const n = avisosParada;
    e.programar(() => olvidarParada(n), TIEMPOS.paradaMs);
  }

  return { arrancar, recibir, avisar, apagando, consultar: () => consultar(false), estado: () => ({ estado, puesta, informe, trabajando: Boolean(trabajo), llaves: llaves && llaves.serie, trabajo, consultando }) };
}

function pedirRed(modulos) {
  return ({ metodo, url, cuerpo, cabeceras, tope, plazoMs }) => new Promise((listo, mal) => {
    const cliente = url.startsWith("https:") ? modulos.https : modulos.http;
    let hecho = false;
    let peticion = null;
    const acabar = (fn, valor) => {
      if (hecho) return;
      hecho = true;
      clearTimeout(reloj);
      fn(valor);
      if (peticion) peticion.destroy();
    };
    const reloj = setTimeout(() => acabar(mal, errorCon("descarga")), plazoMs);
    const datos = cuerpo === undefined ? null : Buffer.from(cuerpo, "utf8");
    peticion = cliente.request(url, { method: metodo, agent: false, headers: { ...cabeceras, "accept-encoding": "identity", ...(datos ? { "content-length": datos.length } : {}) } }, (respuesta) => {
      if (respuesta.statusCode !== 200) return acabar(listo, { codigo: respuesta.statusCode, datos: null });
      const forma = respuesta.headers["content-encoding"];
      if (forma && forma !== "identity") return acabar(mal, errorCon("descarga"));
      const trozos = [];
      let total = 0;
      respuesta.on("data", (trozo) => {
        total += trozo.length;
        if (total > tope) acabar(mal, errorCon("descarga"));
        else trozos.push(trozo);
      });
      respuesta.on("end", () => (respuesta.complete ? acabar(listo, { codigo: 200, datos: Buffer.concat(trozos) }) : acabar(mal, errorCon("descarga"))));
      respuesta.on("error", () => acabar(mal, errorCon("descarga")));
      respuesta.on("aborted", () => acabar(mal, errorCon("descarga")));
      return undefined;
    });
    peticion.on("error", () => acabar(mal, errorCon("descarga")));
    peticion.end(datos || undefined);
  });
}

function esParadaPedida(yo, evento, de, args) {
  const [dato, recurso, motivo] = args;
  if (evento === "onResourceStop") return !de && dato === yo;
  if (evento === "playerDropped") return !de && recurso === "__cfx_internal:server" && motivo === CIERRE_SERVIDOR;
  const autor = dato && dato.author;
  return evento === "txAdmin:events:serverShuttingDown" && de === "monitor" && typeof autor === "string" && autor !== "" && autor !== "txAdmin";
}

function arrancarEnServidor() {
  const yo = GetCurrentResourceName();
  const raiz = GetResourcePath(yo);
  const comprobar = require(`${raiz}/comprobar.js`);
  const actualizador = crearActualizador({
    fs: require("fs"),
    raiz,
    destino: () => GetResourcePath(HUDDLE),
    resolver: require("path").resolve,
    ahora: () => Date.now(),
    programar: (fn, ms) => setTimeout(fn, ms),
    azar: Math.random,
    base: baseValida(GetConvar("huddle_url", "https://huddlegamers.com")),
    clave: GetConvar("huddle_clave", ""),
    idioma: GetConvar("huddle_idioma", "es"),
    encendida: () => GetConvar("huddle_actualizar", "1") !== "0",
    pedir: pedirRed({ http: require("http"), https: require("https") }),
    recurso: {
      estado: () => GetResourceState(HUDDLE),
      parar: () => Boolean(StopResource(HUDDLE)),
      arrancar: () => Boolean(StartResource(HUDDLE)),
      refrescar: () => ExecuteCommand("refresh"),
      puedeRefrescar: () => Boolean(IsPrincipalAceAllowed(`resource.${yo}`, "command.refresh"))
    },
    emitir: (evento, ...args) => emit(evento, ...args),
    decir: (texto) => console.log(`[huddle_actualizador] ${texto}`)
  }, comprobar);
  const deHuddle = (fn) => (...args) => {
    if (GetInvokingResource() === HUDDLE) fn(...args);
  };
  on("huddle:actualizador:respuesta", deHuddle((texto) => actualizador.recibir(texto)));
  on("huddle:actualizador:mira", deHuddle(() => actualizador.avisar()));
  for (const evento of ["onResourceStop", "playerDropped", "txAdmin:events:serverShuttingDown"]) {
    on(evento, (...args) => {
      if (esParadaPedida(yo, evento, GetInvokingResource(), args)) actualizador.apagando();
    });
  }
  actualizador.arrancar();
}

if (typeof GetCurrentResourceName === "function" && typeof on === "function" && typeof emit === "function") arrancarEnServidor();
if (typeof module === "object" && module && module.exports) module.exports = { crearActualizador, pedirRed, baseValida, esParadaPedida, TIEMPOS };
