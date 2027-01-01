Huddle = Huddle or {}

local RECURSO = GetCurrentResourceName()
local FICHERO_LISTA = "cache-lista.json"
local KVP_ESTADO = "huddle:estado"
local RUTA_LOTE = "/api/fivem/recurso/v1/lote"
local RUTA_BILLETE = "/api/fivem/recurso/v2/billete"
local VERSION = "1.17.0"
local KVP_STAFF = "huddle:staff"
local KVP_SAL = "huddle:sal"
local KVP_AVISO = "huddle:av:"
local KVP_KO = "huddle:ko"
local KVP_SAN = "huddle:sa:"
local KVP_SAN_VERSION = "huddle:sanv"
local SAN_CARGA_MAXIMA_MS = 10000
local SAN_POR_TANDA = 20
local SAN_REVISAR_POR_RONDA = 64
local SAN_REINTENTO_MS = 600000
local KVP_EQUIPO = "huddle:eq:"
local KVP_COLA = "huddle:sc:"
local COLA_MAXIMA = 200
local COLA_POR_MENSAJE = 10
local COLA_REENVIO_MS = 60000
local HUELLAS_SUELTAS_MS = 1200000
local AVISO_VIDA_DIAS = 365
local AVISO_REFRESCO_DIAS = 30
local AVISO_MAXIMO_MS = 20000
local AVISOS_MAPA_POR_VUELTA = 50
local FICHAS_POR_MENSAJE = 32
local LISTA_COMPLETA_MS = 60000
local BORRAR_CADA_MS = 60000
local ENLACE_PAUSA_MS = 300000
local SIN_ENLACE_MIN_MS = 300000
local SIN_ENLACE_MAX_MS = 3600000
local ESPERA_RESPUESTA_MS = 8000
local LATIDO_MS = 10000
local LISTA_MS = 600000
local CODIGO_REPASO_MS = 5000
local CODIGO_MAXIMO_MS = 600000
local CODIGO_FALLOS_MAXIMOS = 2
local DESVINCULAR_CADA_MS = 10000
local COLA_REPASO_MS = 2000
local ENTRADAS_POR_LOTE = 32
local AVISOS_POR_LOTE = 8
local AVISOS_EN_ESPERA = 16
local GENTE_CADA_MS = 5000
local GENTE_REPASO_MS = 60000
local MOVIMIENTOS_MS = 120000
local MOVIMIENTOS_MAXIMOS = 128
local LARGO_TEXTO = 300
local LARGO_NOMBRE = 48
local PREGUNTAS_SEGUIDAS_MS = 5000
local SIN_CONTACTO_FALLOS = 3
local SIN_CONTACTO_CADA_MS = 1800000
local ENLACE_TARDA_MS = 120000
local REVISAR_COLAS_MS = 20000
local OTRAS_COLAS = { "hardcap", "connectqueue" }

local idioma = GetConvar("huddle_idioma", "es") == "en" and "en" or "es"
local T = Huddle.textos(idioma)
local clave = GetConvar("huddle_clave", "")
local base = GetConvar("huddle_url", "https://huddlegamers.com"):gsub("/+$", "")
local zona = GetConvar("huddle_zona", "Europe/Madrid")
local siCae = GetConvar("huddle_si_cae", "cerrar")
local comandosReporte = GetConvar("huddle_reporte", "")
local comandosAnuncio = GetConvar("huddle_anuncio", "")
local conEnlace = GetConvar("huddle_enlace", "auto") ~= "http"
local function testigo()
  local t = GetConvar("huddle_verificacion", "")
  if type(t) ~= "string" then return nil end
  t = t:gsub("^%s+", ""):gsub("%s+$", "")
  if #t < 5 or #t > 64 or not t:match("^hgv%-[%u%d%-]+$") then return nil end
  return t
end

local function esLocal(url)
  return url:match("^http://127%.0%.0%.1[:/]") or url:match("^http://127%.0%.0%.1$") or url:match("^http://localhost[:/]") or url:match("^http://localhost$")
end

local valida = true
if clave == "" then
  print(T("sin_clave"))
  valida = false
elseif not clave:match("^hgfx%.[%w]+%.[%w_%-]+%.[%w_%-]+$") then
  print(T("clave_mala"))
  valida = false
end
if not base:match("^https://[%w%.%-]+[%w:%d/]*$") and not esLocal(base) then
  print(T("url_mala"))
  valida = false
end

local servidorId = clave:match("^hgfx%.[%w]+%.([%w_%-]+)%.") or ""
local huellaClave = Huddle.sha256(clave)

local estado = {
  pendientes = {},
  jugadores = {},
  temporales = {},
  aplicados = {},
  enCamino = {},
  desvincular = {},
  puntos = {},
  calibra = nil,
  ajustes = { exigir = false, plazas = 0, graciaMin = 5, lista = false, registros = true },
  avisos = {},
  movimientos = {},
  ultimosMovimientos = 0,
  reinicioAvisado = nil,
  avisoHuddleRp = false,
  comunidad = "Huddle Gamers",
  lista = nil,
  indice = {},
  ultimoLatido = -LATIDO_MS,
  ultimaLista = -LISTA_MS,
  enEnvio = nil,
  frenoHasta = 0,
  reinicioEn = nil,
  latidoYa = false,
  claveRechazada = false,
  sinVerificar = false,
  avisoVerificar = false,
  quitado = false,
  enlace = { listo = false, n = 0, lote = 60000, refresco = 120000, firma = nil, billete = false, sinRuta = 0, ko = nil },
  ordenesVistas = {},
  staff = { panel = false, ordenes = false, sanciones = false, nombre = nil, sal = nil, mirando = false, cada = 2000, una = false, ultimo = -LISTA_COMPLETA_MS, completa = -LISTA_COMPLETA_MS, enviados = {}, refs = {}, porEnviar = {}, enviando = nil, esperaHasta = 0, borrar = {}, n = 0 },
  congelados = {},
  gente = { n = nil, m = nil, en = -GENTE_REPASO_MS },
  abiertos = {},
  conectando = {},
  preparado = nil,
  preguntado = nil,
  poniendo = nil,
  cerrando = nil,
  contacto = false,
  aviso = { fallos = {}, dichoEn = {}, dicho = {}, sinEscribir = false, verificado = nil, conectado = nil, colas = {} },
  vuelta = nil,
  relevo = nil,
  huellas = {},
  san = { v = 0, ix = Huddle.sanciones.nueva(), sal = nil, ko = nil, listo = false, partes = nil, revisar = nil, revisarEn = 0, trabajo = 0, malaEn = nil, cola = {}, colaEn = nil, colaN = 0, equipo = {}, limpieza = 0 }
}
Huddle.estado = estado

local cola = Huddle.cola.nueva()
Huddle.colaActual = cola

local function adaptador()
  local elegido = GetConvar("huddle_marco", "auto")
  if elegido ~= "auto" then return Huddle.adaptadores[elegido] or Huddle.adaptadores.ninguno end
  for _, nombre in ipairs({ "qbox", "qbcore", "esx" }) do
    local a = Huddle.adaptadores[nombre]
    if a and a.recurso and GetResourceState(a.recurso) == "started" then return a end
  end
  return Huddle.adaptadores.ninguno
end

local function esLicencia(valor)
  return type(valor) == "string" and #valor == 48 and valor:match("^license:%x+$") ~= nil and valor:lower() == valor
end

local function esGrupo(valor)
  return type(valor) == "string" and #valor >= 1 and #valor <= 32 and valor:match("^[a-z0-9_%-]+$") ~= nil
end

local function cargarLista()
  local texto = LoadResourceFile(RECURSO, FICHERO_LISTA)
  if not texto or texto == "" then return end
  local ok, l = pcall(json.decode, texto)
  if ok and Huddle.lista.verificar(servidorId, huellaClave, l) then
    estado.lista = l
    estado.indice = Huddle.lista.indice(l)
  end
end

local function guardarLista(l)
  if not Huddle.lista.verificar(servidorId, huellaClave, l) then return end
  estado.lista = l
  estado.indice = Huddle.lista.indice(l)
  local texto = json.encode(l)
  if SaveResourceFile(RECURSO, FICHERO_LISTA, texto, -1) and LoadResourceFile(RECURSO, FICHERO_LISTA) == texto then
    estado.aviso.sinEscribir = false
    return
  end
  if not estado.aviso.sinEscribir then print(T("sin_escribir", { recurso = RECURSO })) end
  estado.aviso.sinEscribir = true
end

local function huddleResponde()
  local v = estado.aviso
  v.fallos = {}
  if next(v.dicho) then print(T("vuelve_contacto")) end
  v.dicho = {}
end

local function huddleFalla(codigo)
  local clave = codigo == 0 and "sin_contacto" or codigo >= 500 and "huddle_falla" or "respuesta_ajena"
  local v = estado.aviso
  local ahora = GetGameTimer()
  local antes = v.dichoEn[clave]
  v.fallos[clave] = (v.fallos[clave] or 0) + 1
  if v.dicho[clave] or v.fallos[clave] < SIN_CONTACTO_FALLOS or antes and ahora - antes < SIN_CONTACTO_CADA_MS then return end
  v.dicho[clave] = true
  v.dichoEn[clave] = ahora
  print(T(codigo == 0 and "sin_contacto" or codigo >= 500 and "huddle_falla" or "respuesta_ajena", { url = base, n = codigo }))
end

local function avisarConexion()
  local v = estado.aviso
  if not v.verificado or v.conectado == "enlace" then return end
  if estado.enlace.listo then
    v.conectado = "enlace"
    print(T("conectado"))
  elseif not v.conectado and (not conEnlace or GetGameTimer() - v.verificado >= ENLACE_TARDA_MS) then
    v.conectado = "https"
    print(T("conectado_https"))
  end
end

local function avisarOtrasColas()
  local colas = estado.aviso.colas
  for _, nombre in ipairs(OTRAS_COLAS) do
    if not colas[nombre] and GetResourceState(nombre) == "started" then
      colas[nombre] = true
      print(T("otra_cola", { nombre = nombre }))
    end
  end
  if not colas.qbox and GetResourceState("qbx_core") == "started" and GetConvar("qbx:enableQueue", "true") ~= "false" then
    colas.qbox = true
    print(T("otra_cola_qbox"))
  end
end

local avisoAce = false

local function cambiarPrincipal(accion, licencia, grupo)
  if not esLicencia(licencia) or not esGrupo(grupo) then return end
  if not IsPrincipalAceAllowed("resource." .. RECURSO, "command." .. accion) then
    if not avisoAce then print(T("sin_permiso_ace", { recurso = RECURSO })) end
    avisoAce = true
    return
  end
  ExecuteCommand(("%s identifier.%s group.%s"):format(accion, licencia, grupo))
end

local function guardarEstado()
  local jugadores = {}
  for f, j in pairs(estado.jugadores) do jugadores[#jugadores + 1] = { f = f, u = j.usuario, l = j.licencia, s = j.staff == true, d = j.debil, p = j.avisoPermisos } end
  local aplicados = {}
  for licencia, grupos in pairs(estado.aplicados) do
    local lista = {}
    for g in pairs(grupos) do lista[#lista + 1] = g end
    aplicados[#aplicados + 1] = { l = licencia, g = lista }
  end
  if #jugadores == 0 and #aplicados == 0 then
    DeleteResourceKvp(KVP_ESTADO)
    return
  end
  SetResourceKvp(KVP_ESTADO, json.encode({ j = jugadores, a = aplicados, r = Huddle.reportes.actual and Huddle.reportes.actual.arranque }))
end

local function recuperarEstado()
  local texto = GetResourceKvpString(KVP_ESTADO)
  if type(texto) ~= "string" or texto == "" then return end
  local ok, d = pcall(json.decode, texto)
  if ok and type(d) == "table" then
    for _, a in ipairs(type(d.a) == "table" and d.a or {}) do
      if type(a) == "table" and type(a.g) == "table" then
        for _, g in ipairs(a.g) do cambiarPrincipal("remove_principal", a.l, g) end
      end
    end
    for _, j in ipairs(type(d.j) == "table" and d.j or {}) do
      local f = type(j) == "table" and math.tointeger(tonumber(j.f or ""))
      if f and esLicencia(j.l) and GetPlayerIdentifierByType(f, "license") == j.l then
        estado.jugadores[f] = { usuario = type(j.u) == "string" and j.u or nil, licencia = j.l, staff = j.s == true, marcoPendiente = true, debil = j.d == true or nil, avisoPermisos = j.p == true or nil }
      elseif f and esLicencia(j.l) then
        Huddle.reportes.actual.faltaba(f, type(j.u) == "string" and j.u or nil, d.r)
      end
    end
  end
  guardarEstado()
end

local function gruposAplicados(licencia)
  local lista = {}
  for g in pairs(estado.aplicados[licencia] or {}) do lista[#lista + 1] = g end
  table.sort(lista)
  return lista
end

local function aplicarMarco(f)
  local j = estado.jugadores[f]
  if not j then return end
  local ok, hecho = pcall(adaptador().alCambiarGrupos, f, gruposAplicados(j.licencia))
  j.marcoPendiente = ok and hecho == false or nil
end

local function fijarGrupos(licencia, grupos, f)
  if not esLicencia(licencia) then return end
  local previos = estado.aplicados[licencia] or {}
  local nuevos = {}
  for _, g in ipairs(grupos or {}) do
    if esGrupo(g) then nuevos[g] = true end
  end
  local cambio = false
  for g in pairs(nuevos) do
    if not previos[g] then
      cambiarPrincipal("add_principal", licencia, g)
      cambio = true
    end
  end
  for g in pairs(previos) do
    if not nuevos[g] then
      cambiarPrincipal("remove_principal", licencia, g)
      cambio = true
    end
  end
  estado.aplicados[licencia] = next(nuevos) and nuevos or nil
  if cambio then guardarEstado() end
  if f and (cambio or (estado.jugadores[f] and estado.jugadores[f].marcoPendiente)) then aplicarMarco(f) end
end

local function reinicioRestante()
  if not estado.reinicioEn then return nil end
  local s = estado.reinicioEn - os.time()
  if s < 0 then
    estado.reinicioEn = nil
    return nil
  end
  return math.floor(s)
end

local function jugadoresConCuenta()
  local r = {}
  for f, j in pairs(estado.jugadores) do
    if j.usuario then r[#r + 1] = { f, j.usuario } end
  end
  return r
end

local function fallarPendientes(ids, motivo)
  for f in pairs(ids) do
    local p = estado.pendientes[f]
    if p and not p.respuesta then p.respuesta = { t = motivo } end
  end
end

local function aChat(f, texto)
  TriggerClientEvent("chat:addMessage", f, { args = { "Huddle", texto } })
end

local function gruposAlDia(f, j, g)
  local grupos = type(g.g) == "table" and g.g or {}
  if g.c == true or (j.debil and (g.s == true or #grupos > 0)) then
    j.staff = false
    fijarGrupos(j.licencia, {}, f)
    if j.avisoPermisos then return end
    j.avisoPermisos = true
    guardarEstado()
    aChat(f, T("permisos_dentro"))
    return
  end
  j.staff = g.s == true
  fijarGrupos(j.licencia, grupos, f)
end

local function aplicarRespuesta(r, ids)
  if type(r) ~= "table" then return end
  if r.verificacion == "pendiente" or r.verificacion == "sin_verificar" then
    if not estado.avisoVerificar then print(T(r.verificacion == "pendiente" and "verificar_pendiente" or "verificar_perdida")) end
    estado.avisoVerificar = true
    estado.sinVerificar = true
    estado.aviso.verificado = nil
    estado.aviso.conectado = nil
    fallarPendientes(ids, "sin_verificar")
    return
  elseif r.verificacion == "verificado" then
    estado.sinVerificar = false
    estado.avisoVerificar = false
    estado.aviso.verificado = estado.aviso.verificado or GetGameTimer()
  end
  if type(r.ajustes) == "table" then
    estado.ajustes = {
      exigir = r.ajustes.exigir == true,
      plazas = math.tointeger(r.ajustes.plazas) or 0,
      graciaMin = math.tointeger(r.ajustes.graciaMin) or 0,
      lista = r.ajustes.lista == true,
      registros = r.ajustes.registros == true
    }
    if not estado.ajustes.registros then
      estado.avisos = {}
      estado.movimientos = {}
    end
  end
  if r.registros == "sin_ayudante" then
    if not estado.avisoHuddleRp then print(T("sin_huddle_rp")) end
    estado.avisoHuddleRp = true
  elseif r.registros == "ok" then
    estado.avisoHuddleRp = false
  end
  if type(r.comunidad) == "string" and #r.comunidad <= 80 then estado.comunidad = r.comunidad end
  for _, e in ipairs(type(r.entradas) == "table" and r.entradas or {}) do
    local p = type(e) == "table" and estado.pendientes[e.f]
    if p and ids[e.f] then p.respuesta = e end
  end
  if type(r.grupos) == "table" then
    for f, j in pairs(estado.jugadores) do
      local g = j.usuario and r.grupos[j.usuario]
      if type(g) == "table" then gruposAlDia(f, j, g) end
    end
  end
  if type(r.lista) == "table" then guardarLista(r.lista) end
  if type(r.sanciones) == "table" then Huddle.sancionesPorHttps(r.sanciones) end
  if type(r.cola) == "table" then Huddle.quitarDeCola(r.cola) end
end

local CODIGOS_CONTACTO = { [200] = true, [401] = true, [409] = true, [410] = true, [429] = true }

local function tratarRespuesta(codigo, r, cabeceras, ids, ilegible)
  if CODIGOS_CONTACTO[codigo] then
    estado.contacto = true
    huddleResponde()
  else
    huddleFalla(ilegible and 500 or math.tointeger(tonumber(codigo)) or 0)
  end
  if codigo == 200 and type(r) == "table" then
    estado.claveRechazada = false
    aplicarRespuesta(r, ids)
    return
  elseif codigo == 410 then
    if not estado.quitado then print(T("quitado")) end
    estado.quitado = true
    Huddle.olvidarSanciones()
    fallarPendientes(ids, "quitado")
    return
  elseif codigo == 401 then
    if not estado.claveRechazada then print(T("clave_mala")) end
    estado.claveRechazada = true
  elseif codigo == 429 then
    local espera = tonumber(type(cabeceras) == "table" and (cabeceras["Retry-After"] or cabeceras["retry-after"]) or nil) or 2
    estado.frenoHasta = GetGameTimer() + math.min(espera, 60) * 1000
    for f in pairs(ids) do
      local p = estado.pendientes[f]
      if p then p.enviada = false end
    end
    return
  end
  fallarPendientes(ids, "sin_huddle")
end

local function enviarHttps(cuerpo, ids)
  local marca = {}
  estado.enEnvio = marca
  local enviado = GetGameTimer()
  PerformHttpRequest(base .. RUTA_LOTE, function(codigo, texto, cabeceras)
    if estado.enEnvio ~= marca then return end
    estado.enEnvio = nil
    local r, ilegible = nil, false
    if codigo == 200 then
      local ok, d = pcall(json.decode, texto or "")
      if ok and type(d) == "table" then r = d else codigo, ilegible = 0, true end
    end
    tratarRespuesta(codigo, r, cabeceras, ids, ilegible)
  end, "POST", json.encode(cuerpo), { ["Content-Type"] = "application/json", ["Authorization"] = "Bearer " .. clave })
  CreateThread(function()
    Wait(ESPERA_RESPUESTA_MS)
    if estado.enEnvio == marca and GetGameTimer() - enviado >= ESPERA_RESPUESTA_MS then
      estado.enEnvio = nil
      huddleFalla(0)
      fallarPendientes(ids, "sin_huddle")
    end
  end)
end

local function enlaceCaido()
  if not estado.enlace.listo then return end
  estado.enlace.listo = false
  TriggerEvent("huddle:enlace:caido")
end

local function enviarEnlace(cuerpo, ids)
  estado.enlace.n = estado.enlace.n % 2147483647 + 1
  local marca = { n = estado.enlace.n, ids = ids }
  estado.enEnvio = marca
  local enviado = GetGameTimer()
  TriggerEvent("huddle:enlace:enviar", json.encode({ t = "lote", n = marca.n, c = cuerpo }))
  CreateThread(function()
    Wait(ESPERA_RESPUESTA_MS)
    if estado.enEnvio == marca and GetGameTimer() - enviado >= ESPERA_RESPUESTA_MS then
      estado.enEnvio = nil
      for f in pairs(ids) do
        local p = estado.pendientes[f]
        if p and not p.respuesta then p.enviada = false end
      end
      if cuerpo.latido then estado.latidoYa = true end
      enlaceCaido()
    end
  end)
end

local function enviar(cuerpo, ids)
  if estado.enlace.listo then enviarEnlace(cuerpo, ids) else enviarHttps(cuerpo, ids) end
end

local CODIGOS_ENLACE = { quitado = 410, credencial = 401, espera = 429, datos_invalidos = 500, fallo = 500 }

local function cargarStaff()
  local texto = GetResourceKvpString(KVP_STAFF)
  if type(texto) ~= "string" or texto == "" then return end
  local ok, d = pcall(json.decode, texto)
  if ok and type(d) == "table" then
    estado.staff.panel = d.panel == true
    estado.staff.ordenes = d.ordenes == true
    estado.staff.sanciones = d.sanciones == true
    if type(d.nombre) == "string" and d.nombre ~= "" then estado.staff.nombre = Huddle.staff.nombre(d.nombre) end
  end
end

local function hoy()
  return os.time() // 86400
end

local function leerAviso(clave)
  local v = GetResourceKvpString(clave)
  if type(v) ~= "string" then return nil, nil end
  local version, dia = v:match("^(%x+):(%d+)$")
  return version, math.tointeger(tonumber(dia))
end

local function purgarAvisos()
  local h = StartFindKvp(KVP_AVISO)
  if not h or h == -1 then return end
  local limite = hoy() - AVISO_VIDA_DIAS
  local viejas = {}
  repeat
    local k = FindKvp(h)
    if k then
      local _, dia = leerAviso(k)
      if not dia or dia < limite then viejas[#viejas + 1] = k end
    end
  until not k
  EndFindKvp(h)
  for _, k in ipairs(viejas) do DeleteResourceKvp(k) end
end

local function guardarStaff()
  SetResourceKvp(KVP_STAFF, json.encode({ panel = estado.staff.panel, ordenes = estado.staff.ordenes, sanciones = estado.staff.sanciones, nombre = estado.staff.nombre or "" }))
end

local function enviarCrudo(tabla)
  if not estado.enlace.listo then return false end
  TriggerEvent("huddle:enlace:enviar", json.encode(tabla))
  return true
end

local function tokensDe(f)
  local r = {}
  local n = math.tointeger(GetNumPlayerTokens(f)) or 0
  for i = 0, math.min(n, 6) - 1 do r[#r + 1] = GetPlayerToken(f, i) end
  return r
end

local function puedeRevivir()
  local a = adaptador()
  return a.puedeRevivir ~= nil and a.puedeRevivir() == true
end

local function conOneSync()
  return GetConvar("onesync", "off") ~= "off"
end

local function leerSancionable(f, usuario)
  local j = estado.jugadores[f] or estado.temporales[f]
  local u = usuario or (j and j.usuario)
  return function(tipo)
    if tipo == "huddle" then return u end
    return GetPlayerIdentifierByType(f, tipo)
  end
end

local function huellasJugador(f, usuario)
  local s = estado.san.sal
  if not s then return nil end
  local h = estado.huellas[f]
  if h and h.sal == s and (h.u ~= nil or usuario == nil) then return h end
  local e = Huddle.staff.entrada(s, f, leerSancionable(f, usuario), tokensDe(f), "")
  if not e then return nil end
  h = { sal = s, i = e.i, k = e.k, l = e.l, u = usuario, en = GetGameTimer() }
  estado.huellas[f] = h
  return h
end

local function clavesKvp(prefijo)
  local r = {}
  local h = StartFindKvp(prefijo)
  if not h or h == -1 then return r end
  repeat
    local k = FindKvp(h)
    if k then r[#r + 1] = k end
  until not k
  EndFindKvp(h)
  return r
end

local function mismaPieza(a, b)
  if a.t ~= b.t or a.s ~= b.s or a.b ~= b.b or a.t == "tx" then return false end
  return json.encode({ a.e and a.e.i, a.i, a.k }) == json.encode({ b.e and b.e.i, b.i, b.k })
end

local function enviarSancion(m)
  local s = estado.san
  for _, x in ipairs(s.cola) do
    if mismaPieza(x, m) then return end
  end
  if #s.cola >= COLA_MAXIMA then
    local vieja = table.remove(s.cola, 1)
    DeleteResourceKvpNoSync(KVP_COLA .. vieja.q)
    print(T("san_cola_llena", { n = COLA_MAXIMA }))
  end
  s.colaN = s.colaN + 1
  m.en = os.time() * 1000
  m.o = s.colaN
  m.q = Huddle.sha256(table.concat({ servidorId, m.t, m.en, GetGameTimer(), s.colaN, math.random(1, 2147483647) }, ":")):sub(1, 16)
  s.cola[#s.cola + 1] = m
  SetResourceKvpNoSync(KVP_COLA .. m.q, json.encode(m))
  FlushResourceKvp()
end

local function cargarCola()
  local s = estado.san
  local guardadas = {}
  for _, k in ipairs(clavesKvp(KVP_COLA)) do
    local ok, m = pcall(json.decode, GetResourceKvpString(k) or "")
    if ok and type(m) == "table" and type(m.q) == "string" and KVP_COLA .. m.q == k and type(m.en) == "number" then
      m.o = tonumber(m.o) or 0
      guardadas[#guardadas + 1] = m
    else
      DeleteResourceKvpNoSync(k)
    end
  end
  table.sort(guardadas, function(a, b)
    if a.en ~= b.en then return a.en < b.en end
    return a.o < b.o
  end)
  s.cola = guardadas
end

local function vaciarCola(tipoFuera)
  local quedan = {}
  for _, m in ipairs(estado.san.cola) do
    if tipoFuera(m) then DeleteResourceKvpNoSync(KVP_COLA .. m.q) else quedan[#quedan + 1] = m end
  end
  estado.san.cola = quedan
  FlushResourceKvp()
end

local function quitarDeCola(ids)
  local hechas = {}
  for _, q in ipairs(ids) do hechas[q] = true end
  vaciarCola(function(m) return hechas[m.q] == true end)
  estado.san.colaEn = nil
end
Huddle.quitarDeCola = quitarDeCola

local function tandaCola()
  local tanda = {}
  for i = 1, math.min(#estado.san.cola, COLA_POR_MENSAJE) do tanda[i] = estado.san.cola[i] end
  return tanda
end

local function mandarCola()
  local s = estado.san
  if #s.cola == 0 or not estado.enlace.listo then return end
  local ahora = GetGameTimer()
  if s.colaEn and ahora - s.colaEn < COLA_REENVIO_MS then return end
  s.colaEn = ahora
  enviarCrudo({ t = "cola", m = tandaCola() })
end

local function mandarGente()
  local g = estado.gente
  local ahora = GetGameTimer()
  if not estado.enlace.listo or ahora < estado.frenoHasta then return end
  local n, m = GetNumPlayerIndices(), GetConvarInt("sv_maxclients", 48)
  local lento = estado.enlace.lote > GENTE_REPASO_MS
  local espera = (n ~= g.n or m ~= g.m) and (lento and GENTE_REPASO_MS or GENTE_CADA_MS) or math.max(GENTE_REPASO_MS, estado.enlace.lote)
  if ahora - g.en < espera then return end
  g.n, g.m, g.en = n, m, ahora
  enviarCrudo({ t = "gente", n = n, m = m })
end

local function textoSancion(e)
  local datos = { servidor = estado.staff.nombre or estado.comunidad, fin = e.z, motivo = (e.m:gsub("%.+$", "")), id = e.i }
  return T(e.f == 0 and "juego_permanente" or "juego_suspendido", datos)
end

local function textoExpulsado(e)
  if e.a or not conEnlace then return textoSancion(e) end
  return textoSancion(e) .. " " .. T("ape_reconecta")
end

local function ampliarSancion(e, h)
  local i, k = Huddle.sanciones.nuevas(e, h.i, h.k)
  if i then enviarSancion({ t = "ampliar", s = e.i, i = #i > 0 and i or nil, k = #k > 0 and k or nil }) end
end

local function mandarPosible(e, f, h, bloqueada)
  enviarSancion({ t = "posible", s = e.i, b = bloqueada or nil, e = { f = f, n = Huddle.staff.nombre(GetPlayerName(f)), i = h.i, k = h.k, l = h.l } })
end

local function esCompartida(e, f, h)
  if e.c == 1 then return true end
  local s = estado.san
  local reg = s.equipo[e.i] or { p = {} }
  if reg.c == 1 then return true end
  local personas, cambio = Huddle.sanciones.anotarPersona(reg.p, h.i)
  if not cambio then return false end
  local compartida = Huddle.sanciones.esCompartida(personas)
  s.equipo[e.i] = compartida and { c = 1 } or { p = personas }
  SetResourceKvpNoSync(KVP_EQUIPO .. e.i, json.encode(s.equipo[e.i]))
  FlushResourceKvp()
  mandarPosible(e, f, h, true)
  if compartida then print(T("san_compartida", { id = e.i })) end
  return compartida
end

local function juzgar(f, h, ids)
  local r = Huddle.sanciones.buscar(estado.san.ix, h.i, h.k, os.time() * 1000)
  if r.identidad then
    if ids and not ids[r.identidad.i] then return nil end
    ampliarSancion(r.identidad, h)
    return "bloquea", r.identidad, nil, true
  end
  local dura, avisos = nil, {}
  for _, e in ipairs(r.equipo) do
    if not ids or ids[e.i] then
      if esCompartida(e, f, h) then avisos[#avisos + 1] = e else dura = Huddle.sanciones.masDura(dura, e) end
    end
  end
  for _, e in ipairs(r.posible) do
    if not ids or ids[e.i] then avisos[#avisos + 1] = e end
  end
  if dura then return "bloquea", dura end
  if #avisos > 0 then return "posible", nil, avisos end
  return nil
end

local function avisarPosibles(f, h, avisos)
  for _, e in ipairs(avisos or {}) do mandarPosible(e, f, h, false) end
end

local function comprobarSancion(f, usuario)
  local s = estado.san
  if not estado.staff.sanciones then return nil end
  local limite = GetGameTimer() + SAN_CARGA_MAXIMA_MS
  while not s.listo and GetGameTimer() < limite do Wait(50) end
  if s.ix.total == 0 then return nil end
  local h = huellasJugador(f, usuario)
  if not h then return nil end
  return juzgar(f, h, nil)
end

local function sancionSegura(f, usuario)
  local ok, que, e, avisos, identidad = pcall(comprobarSancion, f, usuario)
  if ok then return que, e, avisos, identidad end
  print(T("san_fallo"))
  return nil
end

local function clavesSanciones()
  return clavesKvp(KVP_SAN)
end

local function olvidarEquipo(id)
  if not estado.san.equipo[id] then return end
  estado.san.equipo[id] = nil
  DeleteResourceKvpNoSync(KVP_EQUIPO .. id)
end

local function olvidarSanciones()
  local s = estado.san
  s.trabajo = s.trabajo + 1
  s.ix = Huddle.sanciones.nueva()
  s.v = 0
  s.partes = nil
  s.revisar = nil
  s.equipo = {}
  for _, k in ipairs(clavesSanciones()) do DeleteResourceKvpNoSync(k) end
  for _, k in ipairs(clavesKvp(KVP_EQUIPO)) do DeleteResourceKvpNoSync(k) end
  vaciarCola(function(m) return m.t ~= "tx" end)
  DeleteResourceKvpNoSync(KVP_SAN_VERSION)
  FlushResourceKvp()
end

local function cargarSanciones()
  local s = estado.san
  local sal, ko = GetResourceKvpString(KVP_SAL), GetResourceKvpString(KVP_KO)
  if not estado.staff.sanciones or not Huddle.staff.esSal(sal) or type(ko) ~= "string" or #ko ~= 64 then
    s.listo = true
    return
  end
  s.sal, s.ko = sal, ko
  local trabajo = s.trabajo
  local corta = Huddle.sanciones.salCorta(sal)
  local ix = Huddle.sanciones.nueva()
  local buenas = true
  for n, k in ipairs(clavesSanciones()) do
    local ok, e = pcall(json.decode, GetResourceKvpString(k) or "")
    if ok and Huddle.sanciones.verificar(servidorId, corta, ko, e) then Huddle.sanciones.poner(ix, e) else buenas = false end
    if n % SAN_POR_TANDA == 0 then Wait(0) end
  end
  if s.trabajo == trabajo then
    for _, k in ipairs(clavesKvp(KVP_EQUIPO)) do
      local ok, d = pcall(json.decode, GetResourceKvpString(k) or "")
      local id = k:sub(#KVP_EQUIPO + 1)
      if ok and type(d) == "table" and ix.porId[id] and (d.c == 1 or type(d.p) == "table") then s.equipo[id] = d else DeleteResourceKvpNoSync(k) end
    end
    s.ix = ix
    s.v = buenas and math.tointeger(tonumber(GetResourceKvpString(KVP_SAN_VERSION) or "")) or 0
  end
  s.listo = true
end

local function pedirSanciones()
  local s = estado.san
  if not s.sal then return end
  enviarCrudo({ t = "sanciones", v = s.v, s = Huddle.sanciones.salCorta(s.sal), z = zona })
end

local function fijarSal(sal)
  local s = estado.san
  if s.sal and s.sal ~= sal then olvidarSanciones() end
  if s.sal ~= sal then estado.huellas = {} end
  s.sal = sal
end

local function fijarKo(ko)
  local s = estado.san
  if s.ko == ko then return end
  if s.ko then s.v = 0 end
  s.ko = ko
end

local function marcarRevision(ids)
  local s = estado.san
  s.revisar = s.revisar or { ids = {} }
  for _, id in ipairs(ids) do s.revisar.ids[id] = true end
  s.revisar.cola = nil
  s.revisarEn = GetGameTimer() + 1500
end

local function listaMala()
  estado.san.malaEn = GetGameTimer()
  print(T("san_lista_mala"))
end

local function aplicarSanciones(partes)
  local s = estado.san
  if not s.sal or not s.ko then return end
  s.trabajo = s.trabajo + 1
  local trabajo, sal, ko = s.trabajo, s.sal, s.ko
  local corta = Huddle.sanciones.salCorta(sal)
  CreateThread(function()
    while not s.listo do Wait(50) end
    local ix, ids, textos = Huddle.sanciones.nueva(), {}, {}
    local v = partes[1].v
    for p, m in ipairs(partes) do
      if m.v ~= v or m.p ~= p or m.de ~= #partes or not Huddle.sanciones.sobreValido(servidorId, corta, ko, "lista", m, p, #partes) then
        listaMala()
        return
      end
      for n, e in ipairs(m.e) do
        if not Huddle.sanciones.verificar(servidorId, corta, ko, e) then
          listaMala()
          return
        end
        Huddle.sanciones.poner(ix, e)
        ids[#ids + 1] = e.i
        textos[KVP_SAN .. e.i] = json.encode(e)
        if n % SAN_POR_TANDA == 0 then Wait(0) end
      end
      Wait(0)
    end
    if s.trabajo ~= trabajo or s.sal ~= sal or s.ko ~= ko then return end
    s.ix = ix
    s.v = v
    marcarRevision(ids)
    for _, k in ipairs(clavesSanciones()) do
      if not textos[k] then DeleteResourceKvpNoSync(k) end
    end
    for k, t in pairs(textos) do SetResourceKvpNoSync(k, t) end
    for id in pairs(s.equipo) do
      if not ix.porId[id] then olvidarEquipo(id) end
    end
    SetResourceKvpNoSync(KVP_SAN_VERSION, string.format("%d", v))
    SetResourceKvpNoSync(KVP_KO, ko)
    FlushResourceKvp()
  end)
end

local function recibirParte(m)
  local s = estado.san
  local p, de, v = math.tointeger(m.p), math.tointeger(m.de), math.tointeger(m.v)
  if not p or not de or not v or p < 1 or de < 1 or de > 1000 or p > de or type(m.e) ~= "table" then return end
  if p == 1 then s.partes = {} end
  if not s.partes or #s.partes ~= p - 1 then
    s.partes = nil
    return
  end
  m.p, m.de, m.v = p, de, v
  s.partes[p] = m
  if p == de then
    local partes = s.partes
    s.partes = nil
    aplicarSanciones(partes)
  end
end

local function recibirCambio(m)
  local s = estado.san
  local v, a = math.tointeger(m.v), math.tointeger(m.a)
  if not v or not a or not s.sal or not s.ko then return end
  local corta = Huddle.sanciones.salCorta(s.sal)
  if not s.listo or a ~= s.v or not Huddle.sanciones.sobreValido(servidorId, corta, s.ko, "cambio", m, a, 0) then
    if not s.malaEn or GetGameTimer() - s.malaEn >= SAN_REINTENTO_MS then
      s.v = 0
      pedirSanciones()
    end
    return
  end
  for _, e in ipairs(m.e) do
    if not Huddle.sanciones.verificar(servidorId, corta, s.ko, e) then
      listaMala()
      return
    end
  end
  local ids = {}
  for _, e in ipairs(m.e) do
    Huddle.sanciones.poner(s.ix, e)
    ids[#ids + 1] = e.i
    SetResourceKvpNoSync(KVP_SAN .. e.i, json.encode(e))
  end
  for _, id in ipairs(type(m.q) == "table" and m.q or {}) do
    Huddle.sanciones.quitar(s.ix, id)
    DeleteResourceKvpNoSync(KVP_SAN .. id)
    olvidarEquipo(id)
  end
  s.v = v
  SetResourceKvpNoSync(KVP_SAN_VERSION, string.format("%d", v))
  FlushResourceKvp()
  if #ids > 0 then marcarRevision(ids) end
end

local function revisarConectados()
  local s = estado.san
  local r = s.revisar
  if not r or not s.listo or GetGameTimer() < s.revisarEn then return end
  if not r.cola then
    r.cola, r.equipo = {}, {}
    if not estado.staff.sanciones then
      s.revisar = nil
      return
    end
    for f in pairs(estado.jugadores) do r.cola[#r.cola + 1] = f end
  end
  for _ = 1, SAN_REVISAR_POR_RONDA do
    local f = table.remove(r.cola)
    if not f then break end
    local j = estado.jugadores[f]
    local h = j and huellasJugador(f, j.usuario)
    if h then
      local que, e, avisos, identidad = juzgar(f, h, r.ids)
      if que == "bloquea" and identidad then
        DropPlayer(tostring(f), textoExpulsado(e))
      elseif que == "bloquea" then
        r.equipo[#r.equipo + 1] = f
      else
        avisarPosibles(f, h, avisos)
      end
    end
  end
  if #r.cola > 0 then return end
  s.revisar = nil
  for _, f in ipairs(r.equipo) do
    local j = estado.jugadores[f]
    local h = j and huellasJugador(f, j.usuario)
    if h then
      local que, e, avisos = juzgar(f, h, r.ids)
      if que == "bloquea" then DropPlayer(tostring(f), textoExpulsado(e)) else avisarPosibles(f, h, avisos) end
    end
  end
end

local function limpiarHuellas()
  local ahora = GetGameTimer()
  if ahora - estado.san.limpieza < 60000 then return end
  estado.san.limpieza = ahora
  for f, h in pairs(estado.huellas) do
    if not estado.jugadores[f] and ahora - h.en > HUELLAS_SUELTAS_MS then estado.huellas[f] = nil end
  end
end

local function olvidarCuenta(h)
  if type(h) ~= "string" or #h ~= 32 or not h:match("^%x+$") then return end
  for f, x in pairs(estado.huellas) do
    for _, y in ipairs(x.i) do
      if y.h == h then
        local j = estado.jugadores[f]
        if j then j.usuario = nil end
        estado.huellas[f] = nil
        break
      end
    end
  end
  vaciarCola(function(m)
    for _, y in ipairs(type(m.i) == "table" and m.i or {}) do
      if y.h == h then return true end
    end
    return false
  end)
  guardarEstado()
end

local function sancionesPorHttps(r)
  if r.apagado == true then
    estado.staff.sanciones = false
    guardarStaff()
    olvidarSanciones()
    return
  end
  if type(r.k) ~= "string" or #r.k ~= 64 or not r.k:match("^%x+$") or not Huddle.staff.esSal(r.sal) then return end
  fijarKo(r.k:lower())
  fijarSal(r.sal)
  SetResourceKvp(KVP_SAL, r.sal)
  if type(r.partes) == "table" and #r.partes > 0 then
    for _, m in ipairs(r.partes) do
      if type(m) ~= "table" or type(m.e) ~= "table" then return listaMala() end
    end
    aplicarSanciones(r.partes)
  end
end
Huddle.sancionesPorHttps = sancionesPorHttps
Huddle.olvidarSanciones = olvidarSanciones

local function encolarTodos()
  for f in pairs(estado.jugadores) do
    if not estado.staff.refs[f] then estado.staff.porEnviar[f] = true end
  end
end

local function nivelMapa()
  if GetConvarInt("huddle_mapa", 0) ~= 1 then return 0 end
  return 1 + (GetConvarInt("huddle_mapa_alertas", 0) == 1 and 2 or 0) + (Huddle.reportes.actual.anuncia() and 4 or 0)
end

local function textoAviso()
  local nivel = nivelMapa()
  return T("aviso_texto", { servidor = estado.staff.nombre or estado.comunidad, comunidad = estado.comunidad, mapa = nivel > 0 and T("aviso_mapa") or "", alertas = (nivel & 2 > 0 and T("aviso_alertas") or "") .. (nivel & 4 > 0 and T("aviso_instantanea") or "") })
end

local function claveAviso(licencia)
  return KVP_AVISO .. Huddle.sha256(licencia):sub(1, 16)
end

local function avisarMapaDentro()
  if not Huddle.mapa.activo or not Huddle.mapa.activo() then return end
  local version = nil
  local nivel = nivelMapa()
  local quedan = AVISOS_MAPA_POR_VUELTA
  for f, j in pairs(estado.jugadores) do
    if nivel & ~(j.sabeMapa or 0) ~= 0 then
      if quedan == 0 then return end
      quedan = quedan - 1
      j.sabeMapa = nivel
      version = version or Huddle.sha256(textoAviso()):sub(1, 8)
      local clave = claveAviso(j.licencia)
      if leerAviso(clave) ~= version then
        j.avisoMapa = { id = Huddle.sha256(clave .. version):sub(1, 16), clave = clave, version = version }
        TriggerClientEvent("huddle:aviso", f, j.avisoMapa.id, T("aviso_titulo"), T(nivel == 7 and "aviso_todo_dentro" or nivel & 4 > 0 and "aviso_instantanea_dentro" or nivel & 2 > 0 and "aviso_alertas_dentro" or "aviso_mapa_dentro"), T("staff_entendido"))
        aChat(f, textoAviso())
      end
    end
  end
end

local function rondaStaff()
  local s = estado.staff
  if not estado.enlace.listo or not s.panel then return end
  local ahora = GetGameTimer()
  if s.enviando and ahora - s.enviando.desde > ESPERA_RESPUESTA_MS then
    for f in pairs(s.enviando.f) do s.porEnviar[f] = true end
    s.enviando = nil
  end
  if s.sal and not s.enviando and ahora >= s.esperaHasta then
    local e = {}
    local pendientes = {}
    for f in pairs(s.porEnviar) do
      if #e >= FICHAS_POR_MENSAJE then break end
      s.porEnviar[f] = nil
      if estado.jugadores[f] then
        local entrada = Huddle.staff.entrada(s.sal, f, leerSancionable(f), tokensDe(f), GetPlayerName(f))
        if entrada then
          e[#e + 1] = entrada
          pendientes[f] = true
        end
      end
    end
    if #e > 0 then
      s.n = s.n % 2147483647 + 1
      s.enviando = { n = s.n, f = pendientes, desde = ahora }
      enviarCrudo({ t = "fichas", n = s.n, e = e })
    end
  end
  if not s.mirando then return end
  if not s.una and (s.cada <= 0 or ahora - s.ultimo < s.cada) then return end
  local completa = s.una or ahora - s.completa >= LISTA_COMPLETA_MS
  s.ultimo = ahora
  if completa then s.completa = ahora end
  local actuales = {}
  local reloj = os.time()
  for f, j in pairs(estado.jugadores) do
    j.hl = j.hl or Huddle.sha256(j.licencia):sub(1, 8)
    j.desde = j.desde or reloj
    local r = s.refs[f]
    actuales[f] = { n = Huddle.staff.nombre(GetPlayerName(f)), p = math.tointeger(GetPlayerPing(f)) or 0, s = reloj - j.desde, hl = j.hl, r = r and r.r or nil, u = j.usuario, st = j.staff == true, m = r and r.m or 0, cg = estado.congelados[f] == true }
  end
  local mensajes, enviados = Huddle.staff.paquetes(actuales, s.enviados, completa)
  s.enviados = enviados
  for i, m in ipairs(mensajes) do
    if completa and i == 1 then
      m.max = GetConvarInt("sv_maxclients", 48)
      m.rv = puedeRevivir()
      m.os = conOneSync()
    end
    enviarCrudo(m)
  end
  if s.una then
    s.una = false
    s.mirando = false
  end
end

local function poniendoVersion()
  local ahora = GetGameTimer()
  return estado.preparado ~= nil and ahora - estado.preparado.en < Huddle.relevo.cierreMs or estado.poniendo ~= nil and ahora - estado.poniendo < PREGUNTAS_SEGUIDAS_MS
end

local consola = Huddle.consola.nueva({ T = T, recurso = RECURSO, enviar = enviarCrudo, actualizando = poniendoVersion })
Huddle.consola.actual = consola

Huddle.apelaciones.actual = Huddle.apelaciones.nueva({
  T = T,
  servidor = servidorId,
  enviar = enviarCrudo,
  texto = textoSancion,
  enlazado = function() return estado.enlace.listo end,
  presente = function(f) return GetPlayerEndpoint(f) ~= nil end,
  sigue = function(id)
    local e = estado.san.ix.porId[id]
    return e ~= nil and Huddle.sanciones.vigente(e, os.time() * 1000)
  end
})

function Huddle.conDiagnostico(que, ...)
  local bien, r = pcall(function(...) return Huddle.diagnostico.actual[que](...) end, ...)
  return bien and r == true
end

function Huddle.conSonda(que, ...)
  local bien, r = pcall(function(...) return Huddle.sonda.actual[que](...) end, ...)
  return bien and r == true
end

pcall(function()
  Huddle.sonda.montar({
    T = T, recurso = RECURSO,
    enviar = function(m)
      if estado.enlace.listo then TriggerEvent("huddle:enlace:sonda", json.encode(m)) end
    end,
    libre = function() return not estado.enEnvio and #estado.san.cola == 0 and not estado.staff.enviando and GetGameTimer() >= estado.frenoHasta end,
    ahorro = function() return estado.enlace.lote > 60000 end,
    jugadores = function()
      local r = {}
      for f in pairs(estado.jugadores) do r[#r + 1] = f end
      return r
    end
  })
end)

pcall(function()
  local d = Huddle.diagnostico.nueva({
    T = T, recurso = RECURSO,
    enviar = function(m) TriggerEvent("huddle:enlace:sonda", json.encode(m)) end,
    crudo = function(texto) TriggerEvent("huddle:enlace:sonda", texto) end,
    enlazado = function() return estado.enlace.listo end,
    libre = function() return not estado.enEnvio and #estado.san.cola == 0 and not estado.staff.enviando and GetGameTimer() >= estado.frenoHasta end,
    ahorro = function() return estado.enlace.lote > 60000 end,
    viendo = function() return Huddle.sonda.actual ~= nil and Huddle.sonda.actual.viendo == true end,
    medir = function(fn) Huddle.sonda.medir(fn) end
  })
  Huddle.diagnostico.actual = d
  d.enganchar(function(fn)
    return function(...)
      local quien = GetInvokingResource()
      if quien == nil or quien == RECURSO then fn(...) end
    end
  end)
  d.arrancar()
  SetHttpHandler(function(req, res) d.servir(req, res) end)
end)

Huddle.reportes.actual = Huddle.reportes.nueva({ comandos = comandosReporte, T = T, recurso = RECURSO, servidor = servidorId, estado = estado, enviar = enviarCrudo, chat = aChat, huellas = huellasJugador, enlazado = function() return estado.enlace.listo end })

Huddle.anuncios.actual = Huddle.anuncios.nueva({ comandos = comandosAnuncio, T = T, idioma = idioma, recurso = RECURSO, servidor = servidorId, estado = estado, enviar = enviarCrudo, chat = aChat, enlazado = function() return estado.enlace.listo end })

local function recibirStaff(m)
  local s = estado.staff
  if m.t == "clave" then
    if type(m.k) == "string" and #m.k == 64 and m.k:match("^%x+$") then
      estado.enlace.ko = m.k:lower()
      fijarKo(estado.enlace.ko)
    end
  elseif m.t == "sal" then
    if not Huddle.staff.esSal(m.s) then return end
    if GetResourceKvpString(KVP_SAL) ~= m.s then
      s.refs = {}
      SetResourceKvp(KVP_SAL, m.s)
    end
    s.sal = m.s
    fijarSal(m.s)
    encolarTodos()
    if m.v ~= nil and math.tointeger(m.v) ~= nil then pedirSanciones() end
  elseif m.t == "permisos" then
    local antes, antesSan = s.panel, s.sanciones
    s.panel = m.panel == true
    s.ordenes = m.ordenes == true
    s.sanciones = m.sanciones == true
    consola.fijar(m.consola == true)
    Huddle.conSonda("fijar", m.rendimiento == true)
    Huddle.conDiagnostico("fijar", m.rendimiento == true)
    if type(m.nombre) == "string" and m.nombre ~= "" then s.nombre = Huddle.staff.nombre(m.nombre) end
    guardarStaff()
    if s.panel and not antes then encolarTodos() end
    if not s.panel then
      s.mirando = false
      s.enviados = {}
      vaciarCola(function(x) return x.t == "tx" end)
    end
    if antesSan and not s.sanciones then
      print(T("san_apagadas"))
      olvidarSanciones()
    end
  elseif m.t == "san" then
    recibirParte(m)
  elseif m.t == "sanc" then
    recibirCambio(m)
  elseif m.t == "colar" then
    quitarDeCola(type(m.q) == "table" and m.q or {})
  elseif m.t == "olvida" then
    olvidarCuenta(m.h)
  elseif m.t == "mira" then
    if not s.panel then return end
    local cada = math.tointeger(m.cada) or 0
    s.cada = cada > 0 and math.max(1000, math.min(cada, 60000)) or 0
    s.una = m.una == true or s.cada == 0
    s.mirando = true
    s.ultimo = -LISTA_COMPLETA_MS
    s.completa = -LISTA_COMPLETA_MS
    s.enviados = {}
  elseif m.t == "deja" then
    s.mirando = false
    s.una = false
    s.enviados = {}
  elseif m.t == "rf" then
    local enviando = s.enviando
    if type(enviando) ~= "table" or enviando.n ~= m.n then return end
    s.enviando = nil
    if m.e == "espera" then
      for f in pairs(enviando.f) do s.porEnviar[f] = true end
      local seg = math.tointeger(m.s) or 300
      s.esperaHasta = GetGameTimer() + math.max(60, math.min(seg, 3600)) * 1000
      return
    end
    if m.e then return end
    for _, x in ipairs(type(m.r) == "table" and m.r or {}) do
      local f = type(x) == "table" and math.tointeger(x.f)
      if f and enviando.f[f] and Huddle.staff.esRef(x.r) then s.refs[f] = { r = x.r, m = math.tointeger(x.m) or 0 } end
    end
    for _, f in ipairs(type(m.pide) == "table" and m.pide or {}) do
      f = math.tointeger(f)
      if f and enviando.f[f] then s.porEnviar[f] = true end
    end
  elseif m.t == "marca" then
    if not Huddle.staff.esRef(m.r) then return end
    for _, r in pairs(s.refs) do
      if r.r == m.r then r.m = math.tointeger(m.m) or r.m end
    end
  elseif m.t == "calibra" then
    local s = math.tointeger(m.s) or 0
    estado.calibra = s > 0 and GetGameTimer() + math.min(s, 3600) * 1000 or nil
  elseif m.t == "punto" then
    local f, n = math.tointeger(m.f), math.tointeger(m.n)
    if not f or not n or not estado.jugadores[f] then return end
    aChat(f, m.ok == true and T("punto_hecho", { n = n }) or T("punto_no"))
  elseif m.t == "codigo" then
    local f = math.tointeger(m.f)
    if not f or not estado.jugadores[f] then return end
    local texto
    if type(m.c) == "string" and #m.c == 9 and m.c:match("^[A-Z0-9]+%-[A-Z0-9]+$") then
      texto = T("priv_codigo", { codigo = m.c })
    elseif m.e == "sin_ficha" then
      texto = T("priv_sin_ficha")
    elseif m.e == "apagado" then
      texto = T("priv_apagado")
    else
      texto = T("priv_espera")
    end
    aChat(f, texto)
  end
end

local ORDENES_STAFF = { mensaje = true, avisar = true, expulsar = true, revivir = true, congelar = true, descongelar = true }

local function ejecutarStaff(o)
  if not estado.staff.ordenes then return "sin_permiso_local", "ordenes" end
  local f = math.tointeger(o.f)
  if not f or not estado.jugadores[f] then return "objetivo_cambiado", nil end
  local ok, d = pcall(json.decode, o.d)
  d = ok and type(d) == "table" and d or {}
  local texto = Huddle.staff.texto(d.texto)
  local por = Huddle.staff.nombre(d.por)
  if (o.tipo == "mensaje" or o.tipo == "avisar" or o.tipo == "expulsar") and texto == "" then return "rechazada", "texto" end
  if o.tipo == "mensaje" then
    TriggerClientEvent("huddle:mensaje", f, T("staff_mensaje"), texto)
    aChat(f, T("staff_mensaje") .. ": " .. texto)
  elseif o.tipo == "avisar" then
    local aviso = { titulo = T("staff_aviso"), texto = texto, pista = T("staff_entendido") }
    TriggerClientEvent("huddle:aviso", f, o.id, aviso.titulo, aviso.texto, aviso.pista)
    estado.abiertos[f] = estado.abiertos[f] or {}
    estado.abiertos[f][o.id] = aviso
    aChat(f, T("staff_aviso") .. ": " .. texto)
  elseif o.tipo == "expulsar" then
    DropPlayer(tostring(f), T("staff_expulsado", { motivo = texto }))
  elseif o.tipo == "revivir" then
    local a = adaptador()
    if not a.revivir or not puedeRevivir() then return "sin_permiso_local", "sin_marco" end
    if not a.revivir(f) then return "fallo", "marco" end
  else
    if not conOneSync() then return "sin_permiso_local", "sin_onesync" end
    local activo = o.tipo == "congelar"
    local ped = GetPlayerPed(tostring(f))
    if ped and ped ~= 0 then FreezeEntityPosition(ped, activo) end
    TriggerClientEvent("huddle:congelar", f, activo, T("staff_congelado"))
    estado.congelados[f] = activo or nil
  end
  print(T("staff_consola", { por = por ~= "" and por or "Huddle", orden = T("orden_" .. o.tipo), f = f, nombre = Huddle.staff.nombre(GetPlayerName(f)), motivo = texto ~= "" and (": " .. texto) or "" }))
  return "hecho", nil
end

local ORDENES_SANCION = { suspender = true, suspender_siempre = true, acortar = true, levantar = true }

local function ejecutarSancion(o)
  if not estado.staff.sanciones then return "sin_permiso_local", "sanciones" end
  local ok, d = pcall(json.decode, o.d)
  d = ok and type(d) == "table" and d or {}
  local propia = estado.staff.refs[math.tointeger(o.f) or 0]
  if o.tipo ~= "levantar" and Huddle.staff.esRef(d.r) and propia and propia.r ~= d.r then return "objetivo_cambiado", nil end
  if not Huddle.sanciones.esId(d.s) then return "rechazada", "sancion" end
  local e = estado.san.ix.porId[d.s]
  if (o.tipo == "levantar") ~= (e == nil) then return "fallo", "lista" end
  local texto, por = Huddle.staff.texto(d.texto), Huddle.staff.nombre(d.por)
  local f = math.tointeger(o.f)
  if f and estado.jugadores[f] and o.tipo ~= "acortar" and e then DropPlayer(tostring(f), textoExpulsado(e)) end
  print(T("san_consola", { por = por ~= "" and por or "Huddle", orden = T("orden_" .. o.tipo), id = d.s, nombre = Huddle.staff.nombre(d.n), motivo = texto ~= "" and (": " .. texto) or "" }))
  return "hecho", nil
end

local function atenderOrden(o)
  if type(o) ~= "table" or type(o.id) ~= "string" or #o.id ~= 16 or not o.id:match("^%x+$") then return end
  local resultado, motivo
  if estado.enlace.ko then
    resultado, motivo = Huddle.ordenes.comprobar(servidorId, estado.enlace.ko, o, os.time() * 1000, estado.ordenesVistas, function(f) return GetPlayerIdentifierByType(f, "license") end)
  else
    resultado, motivo = "rechazada", "sin_clave"
  end
  local detalle, ref = nil, nil
  local function responder(como, motivoFinal)
    TriggerEvent("huddle:enlace:enviar", json.encode({ t = "resultado", id = o.id, estado = como, detalle = motivoFinal, r = como == "hecho" and ref or nil }))
  end
  if resultado == "valida" then
    if Huddle.consola.ORDENES[o.tipo] then
      local leida, d = pcall(json.decode, o.d)
      if leida and type(d) == "table" then Huddle.conDiagnostico("pedido", d.r) end
      consola.atender(o, responder)
      return
    elseif o.tipo == "medir" then
      if not pcall(function() Huddle.diagnostico.actual.atender(o, responder) end) then responder("fallo", "interno") end
      return
    elseif o.tipo == "responder" then
      Huddle.reportes.actual.responder(o, responder)
      return
    elseif o.tipo == "anunciar" then
      resultado, detalle = Huddle.anuncios.actual.ejecutar(o)
    elseif ORDENES_STAFF[o.tipo] then
      local f = math.tointeger(o.f)
      local r = f and estado.staff.refs[f]
      ref = r and r.r or nil
      resultado, detalle = ejecutarStaff(o)
    elseif ORDENES_SANCION[o.tipo] then
      resultado, detalle = ejecutarSancion(o)
    elseif o.tipo == "ping" then
      resultado = "hecho"
      detalle = "pong"
    else
      resultado = "hecho"
      detalle = json.encode({ v = VERSION, jugadores = GetNumPlayerIndices(), verificado = not estado.sinVerificar })
    end
  else
    print(T("orden_rechazada", { tipo = type(o.tipo) == "string" and o.tipo:sub(1, 32) or "?", motivo = motivo or resultado }))
  end
  responder(resultado, detalle)
end

local function recibirEnlace(texto)
  local ok, m = pcall(json.decode, texto)
  if not ok or type(m) ~= "table" then return end
  if m.t == "r" then
    local marca = estado.enEnvio
    if type(marca) ~= "table" or marca.n ~= m.n then return end
    estado.enEnvio = nil
    if type(m.c) == "table" then
      tratarRespuesta(200, m.c, nil, marca.ids)
    else
      local s = math.tointeger(m.s)
      tratarRespuesta(CODIGOS_ENLACE[m.e] or 0, nil, s and s > 0 and { ["retry-after"] = tostring(s) } or nil, marca.ids)
    end
  elseif m.t == "espera" then
    local s = math.tointeger(m.s)
    if s and s > 0 then estado.frenoHasta = GetGameTimer() + math.min(s, 60) * 1000 end
    estado.gente.n = nil
  elseif m.t == "modo" then
    local lote, refresco = math.tointeger(m.lote), math.tointeger(m.refresco)
    if lote and lote >= 10000 and lote <= 3600000 then estado.enlace.lote = lote end
    if refresco and refresco >= 10000 and refresco <= 3600000 then estado.enlace.refresco = refresco end
  elseif m.t == "orden" then
    atenderOrden(m.o)
  elseif m.t == "actualiza" then
    TriggerEvent("huddle:actualizador:mira")
  elseif not consola.recibir(m) and not Huddle.apelaciones.actual.recibir(m) and not Huddle.conSonda("recibir", m) and not Huddle.conDiagnostico("recibir", m) and not Huddle.reportes.actual.recibir(m) and not Huddle.anuncios.actual.recibir(m) and not Huddle.mapa.recibir(m) then
    recibirStaff(m)
  end
end

local function pedirBillete()
  if not valida or not conEnlace or estado.quitado or estado.enlace.billete then return end
  if estado.claveRechazada or estado.sinVerificar then
    TriggerEvent("huddle:enlace:esperar", ENLACE_PAUSA_MS)
    return
  end
  estado.enlace.billete = true
  PerformHttpRequest(base .. RUTA_BILLETE, function(codigo, texto, cabeceras)
    estado.enlace.billete = false
    if CODIGOS_CONTACTO[codigo] then estado.contacto = true end
    if codigo == 200 then
      local ok, r = pcall(json.decode, texto or "")
      if ok and type(r) == "table" and type(r.billete) == "string" and #r.billete <= 160 and r.billete:match("^[%w_%-]+%.%d+%.[%w_%-]+%.[%w_%-]+$") and type(r.ruta) == "string" and r.ruta:match("^/api/fivem/recurso/v2/[%w]+$") then
        estado.enlace.sinRuta = 0
        TriggerEvent("huddle:enlace:abrir", base:gsub("^http", "ws") .. r.ruta, r.billete)
        return
      end
    elseif codigo == 404 then
      local n = math.min(estado.enlace.sinRuta, 4)
      estado.enlace.sinRuta = estado.enlace.sinRuta + 1
      TriggerEvent("huddle:enlace:esperar", math.min(SIN_ENLACE_MAX_MS, SIN_ENLACE_MIN_MS << n))
      return
    elseif codigo == 410 then
      if not estado.quitado then print(T("quitado")) end
      estado.quitado = true
      olvidarSanciones()
      return
    elseif codigo == 429 then
      local espera = tonumber(type(cabeceras) == "table" and (cabeceras["Retry-After"] or cabeceras["retry-after"]) or nil) or 60
      TriggerEvent("huddle:enlace:esperar", math.min(espera, 3600) * 1000)
      return
    elseif codigo == 401 or codigo == 409 then
      TriggerEvent("huddle:enlace:esperar", ENLACE_PAUSA_MS)
      return
    end
    TriggerEvent("huddle:enlace:esperar", 0)
  end, "POST", json.encode({ v = 1, version = VERSION }), { ["Content-Type"] = "application/json", ["Authorization"] = "Bearer " .. clave })
end

local function delEnlace(fn)
  return function(...)
    local quien = GetInvokingResource and GetInvokingResource() or nil
    if quien ~= nil and quien ~= RECURSO then return end
    if not conEnlace then return end
    fn(...)
  end
end

AddEventHandler("huddle:enlace:billete", delEnlace(pedirBillete))
AddEventHandler("huddle:enlace:recibido", delEnlace(function(texto)
  if type(texto) == "string" and #texto <= 131072 then recibirEnlace(texto) end
end))
AddEventHandler("huddle:enlace:estado", delEnlace(function(que)
  if que == "abierto" then
    estado.enlace.listo = true
    estado.enlace.firma = nil
    estado.latidoYa = true
    estado.san.colaEn = nil
    estado.gente.n = nil
    estado.gente.en = -GENTE_REPASO_MS
  elseif que == "cerrado" or que == "sin_ws" then
    estado.enlace.listo = false
    consola.soltar()
    Huddle.conSonda("soltar")
    Huddle.conDiagnostico("soltar")
    Huddle.reportes.actual.caido()
    Huddle.apelaciones.actual.caido()
    estado.staff.mirando = false
    estado.staff.enviados = {}
    if estado.staff.enviando then
      for f in pairs(estado.staff.enviando.f) do estado.staff.porEnviar[f] = true end
      estado.staff.enviando = nil
    end
    if que == "sin_ws" then print(T("enlace_sin_ws")) end
  end
end))

local function firmaLatido(jugadores)
  local partes = {}
  for _, par in ipairs(jugadores) do partes[#partes + 1] = tostring(par[1]) .. ":" .. tostring(par[2]) end
  table.sort(partes)
  partes[#partes + 1] = tostring(estado.reinicioEn)
  partes[#partes + 1] = tostring(cola:total())
  partes[#partes + 1] = tostring(testigo())
  return table.concat(partes, ",")
end

local function ronda()
  if not valida or estado.quitado or estado.enEnvio or GetGameTimer() < estado.frenoHasta then return end
  local ahora = GetGameTimer()
  local cuerpo = { v = 1 }
  local entradas = {}
  local ids = {}
  for f, p in pairs(estado.pendientes) do
    if not p.enviada and not p.respuesta and #entradas < ENTRADAS_POR_LOTE then
      entradas[#entradas + 1] = { f = f, licencia = p.licencia, fivem = p.fivem, codigo = p.codigo, numero = true, confirma = p.confirma, rechaza = p.rechaza, desvincula = p.desvincula }
      ids[f] = true
      p.enviada = true
    end
  end
  if #entradas > 0 then cuerpo.entradas = entradas end
  local porEnlace = estado.enlace.listo
  local jugadores = jugadoresConCuenta()
  local firma = porEnlace and firmaLatido(jugadores) or nil
  local desde = ahora - estado.ultimoLatido
  local toca
  if porEnlace then
    toca = estado.latidoYa or (firma ~= estado.enlace.firma and desde >= estado.enlace.lote) or desde >= estado.enlace.refresco
  else
    toca = estado.latidoYa or desde >= LATIDO_MS
  end
  if toca then
    estado.ultimoLatido = ahora
    estado.latidoYa = false
    estado.enlace.firma = firma
    cuerpo.latido = { reinicio = reinicioRestante(), cola = cola:total() }
    if #jugadores > 0 then cuerpo.latido.jugadores = jugadores end
    cuerpo.testigo = testigo()
    cuerpo.ayudante = GetResourceState("huddle_actualizador") == "started"
  end
  if ahora - estado.ultimaLista >= LISTA_MS then
    estado.ultimaLista = ahora
    cuerpo.lista = true
    if not porEnlace and estado.staff.sanciones and estado.san.listo then
      cuerpo.version = VERSION
      cuerpo.sanciones = { v = estado.san.v, s = estado.san.sal and Huddle.sanciones.salCorta(estado.san.sal) or "", z = zona }
    end
  end
  if not porEnlace and toca and #estado.san.cola > 0 then cuerpo.cola = tandaCola() end
  if #estado.avisos > 0 then
    local avisos = {}
    while #estado.avisos > 0 and #avisos < AVISOS_POR_LOTE do avisos[#avisos + 1] = table.remove(estado.avisos, 1) end
    cuerpo.avisos = avisos
  end
  if #estado.movimientos > 0 and ahora - estado.ultimosMovimientos >= (porEnlace and math.max(MOVIMIENTOS_MS, estado.enlace.lote) or MOVIMIENTOS_MS) then
    estado.ultimosMovimientos = ahora
    cuerpo.movimientos = estado.movimientos
    estado.movimientos = {}
  end
  if cuerpo.avisos or cuerpo.movimientos then cuerpo.idioma = idioma end
  if cuerpo.entradas or cuerpo.latido or cuerpo.lista or cuerpo.avisos or cuerpo.movimientos then
    if estado.claveRechazada and cuerpo.entradas then
      fallarPendientes(ids, "sin_huddle")
      if not cuerpo.latido then return end
    end
    enviar(cuerpo, ids)
  end
end

local function consultar(f, licencia, fivem, codigo, extra)
  local p = { licencia = licencia, fivem = fivem, codigo = codigo, desde = GetGameTimer() }
  for k, v in pairs(extra or {}) do p[k] = v end
  estado.pendientes[f] = p
  while not p.respuesta and GetGameTimer() - p.desde < ESPERA_RESPUESTA_MS * 2 do Wait(100) end
  estado.pendientes[f] = nil
  return p.respuesta or { t = "sin_huddle" }
end

local function decidirSinHuddle(licencia)
  local d = Huddle.lista.admite(estado.lista, estado.indice, licencia, os.time() * 1000)
  if d then return d end
  if siCae == "abrir" then return { t = "dentro", staff = false, prioridad = 0 } end
  return { t = "fuera", motivo = "sin_huddle" }
end

local function presente(f)
  return GetPlayerEndpoint(f) ~= nil
end

local function ocupadas()
  local n = GetNumPlayerIndices()
  local ahora = GetGameTimer()
  for f, t in pairs(estado.enCamino) do
    if ahora - t > 120000 then estado.enCamino[f] = nil else n = n + 1 end
  end
  return n
end

local function textoFuera(motivo)
  local llave = ({ no_miembro = "fuera_no_miembro", sin_rol = "fuera_sin_rol", espera = "fuera_espera" })[motivo] or "fuera_sin_huddle"
  return T(llave, { comunidad = estado.comunidad })
end

local function retirarCuenta(f, licencia, propuesta)
  CreateThread(function() consultar(f, licencia, nil, nil, { rechaza = propuesta }) end)
end

local function confirmaCuenta(f, licencia, fivem, deferrals, d, limite)
  local mostrada, aviso, eleccion = nil, nil, nil
  local intentada = false
  local fallos = 0
  while d.t == "confirmar" and type(d.propuesta) == "string" and type(d.nombre) == "string" do
    local firma = d.propuesta .. (aviso or "")
    if mostrada ~= firma then
      mostrada = firma
      eleccion = nil
      deferrals.presentCard(Huddle.tarjetas.confirmar(d.nombre, aviso, T), function(datos)
        if mostrada == firma then eleccion = type(datos) == "table" and datos.accion or nil end
      end)
    end
    local hasta = GetGameTimer() + CODIGO_REPASO_MS
    while not eleccion and GetGameTimer() < hasta do
      Wait(250)
      if not presente(f) then break end
    end
    if not presente(f) then
      retirarCuenta(f, licencia, d.propuesta)
      return nil
    end
    if GetGameTimer() > limite then
      retirarCuenta(f, licencia, d.propuesta)
      return { t = "caducada" }
    end
    local extra = eleccion == "confirmar" and { confirma = d.propuesta } or eleccion == "rechazar" and { rechaza = d.propuesta } or nil
    intentada = intentada or eleccion == "confirmar"
    local elegida = eleccion
    eleccion = nil
    local otra = consultar(f, licencia, fivem, d.codigo, extra)
    if elegida == "rechazar" and intentada and otra.t == "dentro" then
      if consultar(f, licencia, nil, nil, { desvincula = true }).t ~= "desvinculado" then return { t = "sin_huddle" } end
      otra = consultar(f, licencia, fivem, d.codigo)
    end
    if otra.t == "sin_huddle" then
      fallos = fallos + 1
      if elegida == "rechazar" or fallos >= CODIGO_FALLOS_MAXIMOS then return otra end
      if elegida == "confirmar" then aviso = T("confirmar_fallo") end
    else
      fallos = 0
      if otra.t == "codigo" and not otra.motivo and elegida ~= "rechazar" then otra.motivo = "sin_confirmar" end
      d = otra
    end
  end
  if d.t == "confirmar" then return { t = "sin_huddle" } end
  return d
end

local function cerrando()
  return estado.cerrando ~= nil and GetGameTimer() - estado.cerrando < Huddle.relevo.cierreMs
end

local function sitioGuardado(licencia)
  local r = estado.relevo
  if not r or os.time() - r.en > Huddle.relevo.sitioS then return nil end
  local n = r.sitios[licencia]
  r.sitios[licencia] = nil
  return n
end

local function atenderConexion(f, deferrals)
  Wait(0)
  if cerrando() then return deferrals.done(T("actualizando")) end
  deferrals.update(T("comprobando"))
  local licencia = GetPlayerIdentifierByType(f, "license")
  estado.conectando[f].licencia = licencia
  local fivem = GetPlayerIdentifierByType(f, "fivem")
  if not esLicencia(licencia) then
    Wait(0)
    deferrals.done(T("sin_licencia"))
    return
  end
  if type(fivem) ~= "string" or not fivem:match("^fivem:%d+$") then fivem = nil end
  if estado.quitado or estado.sinVerificar then
    Wait(0)
    deferrals.done()
    return
  end
  local function rechazar(e, identidad)
    print(T("san_bloqueado", { nombre = Huddle.staff.nombre(GetPlayerName(f)), id = e.i }))
    Huddle.apelaciones.actual.rechazar(f, e, identidad and estado.huellas[f] or nil, deferrals)
  end
  estado.huellas[f] = nil
  local que, sancion, _, identidad = sancionSegura(f, nil)
  if que == "bloquea" then return rechazar(sancion, identidad) end
  local d = valida and consultar(f, licencia, fivem, nil) or { t = "sin_huddle" }
  if d.t == "quitado" or d.t == "sin_verificar" then
    Wait(0)
    deferrals.done()
    return
  end
  local limite = GetGameTimer() + CODIGO_MAXIMO_MS
  local fallos = 0
  local motivo = nil
  while d.t == "codigo" or d.t == "confirmar" do
    if d.t == "confirmar" then
      d = confirmaCuenta(f, licencia, fivem, deferrals, d, limite)
      if not d then return end
      if d.t ~= "codigo" then break end
      motivo = d.motivo
    end
    d.motivo = d.motivo or motivo
    local eleccion = nil
    deferrals.presentCard(Huddle.tarjetas.codigo(d, T, estado.comunidad), function(datos)
      eleccion = type(datos) == "table" and datos.accion or nil
    end)
    local hasta = GetGameTimer() + CODIGO_REPASO_MS
    while not eleccion and GetGameTimer() < hasta do Wait(250) end
    if not presente(f) then return end
    if eleccion == "saltar" and d.opcional then
      d = { t = "dentro", usuario = nil, staff = false, prioridad = 0, grupos = {} }
      break
    end
    if GetGameTimer() > limite then
      Wait(0)
      deferrals.done(T("codigo_caducado"))
      return
    end
    local otra = consultar(f, licencia, fivem, d.codigo)
    if otra.t == "sin_huddle" then
      fallos = fallos + 1
      if fallos >= CODIGO_FALLOS_MAXIMOS then d = otra end
    else
      fallos = 0
      d = otra
    end
    if not presente(f) then
      if d.t == "confirmar" then retirarCuenta(f, licencia, d.propuesta) end
      return
    end
  end
  if d.t == "caducada" then
    Wait(0)
    deferrals.done(T("codigo_caducado"))
    return
  end
  if d.t == "sin_huddle" then d = decidirSinHuddle(licencia) end
  if d.t ~= "dentro" then
    Wait(0)
    deferrals.done(textoFuera(d.motivo))
    return
  end
  if type(d.usuario) == "string" then
    que, sancion, _, identidad = sancionSegura(f, d.usuario)
    if que == "bloquea" then return rechazar(sancion, identidad) end
  end
  local prioridad = cola:prioridadCon(d.usuario, math.tointeger(d.prioridad) or 0, estado.ajustes.graciaMin, os.time() * 1000)
  cola:entrar(f, prioridad, d.staff == true, sitioGuardado(licencia))
  while not cola:puedePasar(f, ocupadas(), GetConvarInt("sv_maxclients", 48), estado.ajustes.plazas) do
    if not presente(f) then
      cola:salir(f)
      return
    end
    deferrals.presentCard(Huddle.tarjetas.cola(cola:puesto(f) or 1, cola:total(), prioridad > 0 or d.staff == true, T))
    Wait(COLA_REPASO_MS)
  end
  cola:salir(f)
  local sabeMapa = 0
  if estado.staff.panel or estado.staff.sanciones then
    sabeMapa = nivelMapa()
    local clave = claveAviso(licencia)
    local texto = textoAviso()
    local version = Huddle.sha256(texto):sub(1, 8)
    local visto, dia = leerAviso(clave)
    if visto == version and dia < hoy() - AVISO_REFRESCO_DIAS then SetResourceKvp(clave, version .. ":" .. hoy()) end
    if visto ~= version then
      local listo = false
      deferrals.presentCard(Huddle.tarjetas.aviso(T("aviso_titulo"), texto, T("aviso_entendido")), function() listo = true end)
      local hasta = GetGameTimer() + AVISO_MAXIMO_MS
      while not listo and GetGameTimer() < hasta do
        Wait(250)
        if not presente(f) then return end
      end
      if listo then SetResourceKvp(clave, version .. ":" .. hoy()) end
    end
  end
  que, sancion, _, identidad = sancionSegura(f, type(d.usuario) == "string" and d.usuario or nil)
  if que == "bloquea" then return rechazar(sancion, identidad) end
  estado.enCamino[f] = GetGameTimer()
  estado.temporales[f] = { usuario = type(d.usuario) == "string" and d.usuario or nil, licencia = licencia, staff = d.staff == true, sabeMapa = sabeMapa, debil = d.debil == true or nil }
  fijarGrupos(licencia, type(d.grupos) == "table" and d.grupos or {}, nil)
  Wait(0)
  deferrals.done()
end

local function alConectar(_, _, deferrals)
  local f = source
  local c = { cerrada = false }
  local aplazo = {}
  for _, nombre in ipairs({ "update", "presentCard", "done" }) do
    aplazo[nombre] = function(...)
      if c.cerrada then return end
      if nombre == "done" then c.cerrada = true end
      return deferrals[nombre](...)
    end
  end
  c.cerrar = function() aplazo.done(T("actualizando")) end
  estado.conectando[f] = c
  deferrals.defer()
  local ok, fallo = pcall(atenderConexion, f, aplazo)
  if estado.conectando[f] == c then estado.conectando[f] = nil end
  if not ok then error(fallo, 0) end
end

AddEventHandler("playerConnecting", alConectar)

local function recortar(valor, largo)
  if type(valor) ~= "string" then return nil end
  if not utf8.len(valor) then valor = valor:gsub("[\128-\255]", "") end
  valor = valor:gsub("[%c]", " ")
  if utf8.len(valor) > largo then valor = valor:sub(1, utf8.offset(valor, largo + 1) - 1) end
  if valor == "" then return nil end
  return valor
end

local function anotarAviso(aviso)
  if not valida or not estado.ajustes.registros or #estado.avisos >= AVISOS_EN_ESPERA then return end
  estado.avisos[#estado.avisos + 1] = aviso
end

local function juzgarAlUnirse(f, usuario)
  if estado.quitado or estado.sinVerificar then return false end
  local que, e, avisos = sancionSegura(f, usuario)
  if not GetPlayerName(f) then return true end
  if que == "bloquea" then
    print(T("san_bloqueado", { nombre = Huddle.staff.nombre(GetPlayerName(f)), id = e.i }))
    DropPlayer(tostring(f), textoExpulsado(e))
    return true
  end
  local h = que == "posible" and huellasJugador(f, usuario)
  if h then avisarPosibles(f, h, avisos) end
  return false
end

local function anotarMovimiento(tipo, usuario)
  if not valida or not estado.ajustes.registros or #estado.movimientos >= MOVIMIENTOS_MAXIMOS then return end
  if #estado.movimientos == 0 and GetGameTimer() - estado.ultimosMovimientos >= MOVIMIENTOS_MS then estado.ultimosMovimientos = GetGameTimer() end
  estado.movimientos[#estado.movimientos + 1] = { t = tipo, u = type(usuario) == "string" and usuario or nil }
end

Huddle.anotarAviso = anotarAviso

AddEventHandler("playerJoining", function(viejo)
  local f = source
  Huddle.reportes.actual.entra(math.tointeger(tonumber(f)) or 0)
  local t = tonumber(viejo)
  local datos = t and estado.temporales[t]
  if datos and GetPlayerIdentifierByType(f, "license") ~= datos.licencia then return end
  if t then
    estado.temporales[t] = nil
    estado.enCamino[t] = nil
  end
  anotarMovimiento("e", datos and datos.usuario)
  if not datos then
    juzgarAlUnirse(f, nil)
    return
  end
  datos.desde = os.time()
  estado.jugadores[f] = datos
  estado.huellas[f] = estado.huellas[t]
  estado.huellas[t] = nil
  if juzgarAlUnirse(f, datos.usuario) then return end
  if estado.staff.panel then estado.staff.porEnviar[f] = true end
  guardarEstado()
  if estado.aplicados[datos.licencia] then aplicarMarco(f) end
end)

AddEventHandler("playerDropped", function()
  local f = source
  local j = estado.jugadores[f]
  Huddle.reportes.actual.salir(f)
  Huddle.anuncios.actual.salir(f)
  estado.jugadores[f] = nil
  estado.staff.refs[f] = nil
  estado.staff.porEnviar[f] = nil
  estado.staff.borrar[f] = nil
  estado.desvincular[f] = nil
  estado.puntos[f] = nil
  estado.congelados[f] = nil
  estado.abiertos[f] = nil
  if estado.relevo then estado.relevo.jugadores[f] = nil end
  estado.huellas[f] = nil
  anotarMovimiento("s", j and j.usuario)
  if not j then return end
  cola:caido(j.usuario, os.time() * 1000)
  fijarGrupos(j.licencia, {}, nil)
  guardarEstado()
end)

local eventosCarga = {}
for _, a in pairs(Huddle.adaptadores) do
  local evento = a.cargado and a.cargado.evento
  if evento and not eventosCarga[evento] then
    eventosCarga[evento] = true
    AddEventHandler(evento, function(...)
      local actual = adaptador()
      if not actual.cargado or actual.cargado.evento ~= evento then return end
      local f = math.tointeger(tonumber(actual.cargado.jugador(...) or ""))
      local j = f and estado.jugadores[f]
      if j and (j.marcoPendiente or estado.aplicados[j.licencia]) then aplicarMarco(f) end
    end)
  end
end

local function deTxAdmin(manejador)
  return function(datos)
    local s = source
    if s ~= nil and s ~= "" and (tonumber(s) or 0) > 0 then return end
    manejador(type(datos) == "table" and datos or {})
  end
end

local function copiarTx(accion, datos, ids, tokens, autor, motivo, fin)
  local s = estado.san
  if not estado.staff.panel or not s.sal then return end
  local id = datos.actionId
  if id ~= nil and (type(id) ~= "string" or #id > 40 or not id:match("^[%w_%-]+$")) then return end
  local i, k = Huddle.sanciones.huellasDe(s.sal, ids, tokens)
  if #i + #k == 0 and accion ~= "revocada" then return end
  enviarSancion({ t = "tx", a = accion, id = id, i = #i > 0 and i or nil, k = #k > 0 and k or nil, m = Huddle.staff.texto(motivo), au = Huddle.staff.nombre(autor), fin = fin })
end

local function nombreJugador(f)
  local n = tonumber(f)
  if not n or n < 1 then return nil end
  return recortar(GetPlayerName(math.tointeger(n)), LARGO_NOMBRE)
end

AddEventHandler("txAdmin:events:scheduledRestart", deTxAdmin(function(datos)
  local s = math.tointeger(datos.secondsRemaining)
  Huddle.anuncios.actual.deTxAdmin()
  if s and s >= 0 and s <= 86400 then
    local destino = os.time() + s
    estado.reinicioEn = destino
    estado.latidoYa = true
    if not estado.reinicioAvisado or math.abs(destino - estado.reinicioAvisado) > 90 then
      estado.reinicioAvisado = destino
      anotarAviso({ t = "reinicio", s = s })
    end
  end
end))

AddEventHandler("txAdmin:events:scheduledRestartSkipped", deTxAdmin(function(datos)
  estado.reinicioEn = nil
  estado.reinicioAvisado = nil
  estado.latidoYa = true
  anotarAviso({ t = "reinicio_saltado", autor = recortar(datos.author, LARGO_NOMBRE) })
end))

AddEventHandler("txAdmin:events:serverShuttingDown", deTxAdmin(function(datos)
  local ms = math.tointeger(datos.delay)
  if ms and ms >= 0 and ms <= 3600000 then
    estado.reinicioEn = os.time() + ms // 1000
    estado.latidoYa = true
    anotarAviso({ t = "apagado", s = ms // 1000, autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.message, LARGO_TEXTO) })
  end
end))

AddEventHandler("txAdmin:events:announcement", deTxAdmin(function(datos)
  Huddle.anuncios.actual.deTxAdmin()
  anotarAviso({ t = "anuncio", autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.message, LARGO_TEXTO) })
end))

AddEventHandler("txAdmin:events:playerBanned", deTxAdmin(function(datos)
  local nombre = datos.targetName
  if nombre == "identifiers" then nombre = nil end
  anotarAviso({ t = "sancion", autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.reason, LARGO_TEXTO), objetivo = recortar(nombre, LARGO_NOMBRE) or nombreJugador(datos.targetNetId) })
  local fin = math.tointeger(datos.expiration)
  copiarTx("sancion", datos, datos.targetIds, datos.targetHwids, datos.author, datos.reason, fin and fin > 0 and (fin < 100000000000 and fin * 1000 or fin) or nil)
end))

AddEventHandler("txAdmin:events:playerKicked", deTxAdmin(function(datos)
  local objetivo = tonumber(datos.target) == -1 and "*" or nombreJugador(datos.target)
  local n = math.tointeger(tonumber(datos.target))
  local h = n and n > 0 and estado.staff.panel and huellasJugador(n, estado.jugadores[n] and estado.jugadores[n].usuario)
  if h then enviarSancion({ t = "tx", a = "expulsion", i = h.i, k = #h.k > 0 and h.k or nil, m = Huddle.staff.texto(datos.reason), au = Huddle.staff.nombre(datos.author) }) end
  anotarAviso({ t = "expulsion", autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.reason, LARGO_TEXTO), objetivo = objetivo })
end))

AddEventHandler("txAdmin:events:playerWarned", deTxAdmin(function(datos)
  anotarAviso({ t = "aviso", autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.reason, LARGO_TEXTO), objetivo = recortar(datos.targetName, LARGO_NOMBRE) or nombreJugador(datos.targetNetId or datos.target) })
  copiarTx("aviso", datos, datos.targetIds, nil, datos.author, datos.reason, nil)
end))

AddEventHandler("txAdmin:events:actionRevoked", deTxAdmin(function(datos)
  if type(datos.actionId) == "string" then copiarTx("revocada", datos, datos.playerIds, datos.playerHwids, datos.revokedBy, nil, nil) end
end))

AddEventHandler("onResourceStop", function(nombre)
  if nombre ~= RECURSO then return end
  if estado.preparado and GetGameTimer() - estado.preparado.en < Huddle.relevo.cierreMs then
    SetResourceKvp(Huddle.relevo.clave, json.encode(Huddle.relevo.componer(estado, estado.preparado.cola, os.time(), GetGameTimer())))
  end
  for licencia in pairs(estado.aplicados) do fijarGrupos(licencia, {}, nil) end
end)

local function delActualizador(fn)
  return function(...)
    if GetInvokingResource and GetInvokingResource() == "huddle_actualizador" then fn(...) end
  end
end

AddEventHandler("huddle:actualizador:pregunta", delActualizador(function(n)
  local ahora = GetGameTimer()
  if estado.preguntado and ahora - estado.preguntado < PREGUNTAS_SEGUIDAS_MS then estado.poniendo = ahora end
  estado.preguntado = ahora
  local conectando = 0
  for _ in pairs(estado.conectando) do conectando = conectando + 1 end
  for _, t in pairs(estado.enCamino) do
    if ahora - t <= Huddle.relevo.cargaMs then conectando = conectando + 1 end
  end
  local mapa = Huddle.mapa.actual
  local function reciente(t) return t ~= nil and ahora - t < 10000 end
  TriggerEvent("huddle:actualizador:respuesta", json.encode({
    n = n,
    de = "lua",
    v = VERSION,
    vivo = reciente(estado.vuelta) and mapa ~= nil and reciente(mapa.vuelta),
    contacto = estado.contacto,
    conectando = conectando,
    cola = cola:total(),
    envio = consola.ocupado or estado.enEnvio ~= nil or estado.staff.enviando ~= nil or #estado.avisos > 0 or (mapa ~= nil and mapa.envio ~= nil),
    reinicio = reinicioRestante()
  }))
end))

AddEventHandler("huddle:actualizador:prepara", delActualizador(function(cerrar)
  local ahora = GetGameTimer()
  local puestos = {}
  for _, x in ipairs(cola:ordenadas()) do
    local c = estado.conectando[x.f]
    if c and c.licencia then puestos[#puestos + 1] = c.licencia end
  end
  estado.preparado = { en = ahora, cola = puestos }
  if cerrar ~= true then return end
  estado.cerrando = ahora
  for _, c in pairs(estado.conectando) do
    CreateThread(function()
      Wait(0)
      c.cerrar()
    end)
  end
end))

local function alPrivacidad(f, args)
  f = math.tointeger(tonumber(f))
  if not f or f < 1 then return end
  if not estado.staff.panel then
    aChat(f, T("priv_apagado"))
    return
  end
  local sub = type(args) == "table" and type(args[1]) == "string" and args[1]:lower() or ""
  if sub == "borrar" or sub == "delete" then
    local ahora = GetGameTimer()
    if estado.staff.borrar[f] and ahora - estado.staff.borrar[f] < BORRAR_CADA_MS then
      aChat(f, T("priv_espera"))
      return
    end
    local licencia = GetPlayerIdentifierByType(f, "license")
    if not estado.enlace.listo or not estado.staff.sal or not esLicencia(licencia) then
      aChat(f, T("priv_sin_enlace"))
      return
    end
    estado.staff.borrar[f] = ahora
    enviarCrudo({ t = "borrar", f = f, h = Huddle.staff.huella(estado.staff.sal, "license", licencia) })
    return
  end
  aChat(f, textoAviso())
  aChat(f, T("priv_mas"))
end

RegisterCommand("privacidad", function(fuente, args) alPrivacidad(fuente, args) end, false)
RegisterCommand("privacy", function(fuente, args) alPrivacidad(fuente, args) end, false)

local PUNTO_CADA_MS = 3000

local function alPunto(f, args)
  f = math.tointeger(tonumber(f))
  if not f or f < 1 then return end
  local ahora = GetGameTimer()
  if not estado.calibra or ahora >= estado.calibra or not estado.enlace.listo then
    aChat(f, T("punto_no"))
    return
  end
  local n = type(args) == "table" and type(args[1]) == "string" and args[1]:match("^[123]$")
  if not n then
    aChat(f, T("punto_ayuda"))
    return
  end
  if estado.puntos[f] and ahora - estado.puntos[f] < PUNTO_CADA_MS then
    aChat(f, T("punto_espera"))
    return
  end
  local licencia = GetPlayerIdentifierByType(f, "license")
  local ped = conOneSync() and GetPlayerPed(tostring(f)) or 0
  local lugar = ped ~= 0 and GetEntityCoords(ped) or nil
  if not esLicencia(licencia) or not lugar then
    aChat(f, T("punto_sin"))
    return
  end
  estado.puntos[f] = ahora
  local function redondo(v) return math.floor(v * 10 + 0.5) / 10 end
  enviarCrudo({ t = "punto", f = f, n = math.tointeger(tonumber(n)), h = Huddle.sha256(licencia), x = redondo(lugar.x), y = redondo(lugar.y) })
end

RegisterCommand("huddle_punto", function(fuente, args) alPunto(fuente, args) end, false)

local function alHuddle(f, args)
  f = math.tointeger(tonumber(f))
  if not f or f < 1 then return end
  local sub = type(args) == "table" and type(args[1]) == "string" and args[1]:lower() or ""
  if sub ~= "desvincular" and sub ~= "unlink" then
    aChat(f, T("des_ayuda"))
    return
  end
  local licencia = GetPlayerIdentifierByType(f, "license")
  if not valida or not esLicencia(licencia) then
    aChat(f, T("des_fallo"))
    return
  end
  local ahora = GetGameTimer()
  if estado.desvincular[f] and ahora - estado.desvincular[f] < DESVINCULAR_CADA_MS then
    aChat(f, T("des_espera"))
    return
  end
  estado.desvincular[f] = ahora
  CreateThread(function()
    local d = consultar(f, licencia, nil, nil, { desvincula = true })
    if GetPlayerIdentifierByType(f, "license") ~= licencia then return end
    if d.t ~= "desvinculado" then
      aChat(f, T("des_fallo"))
      return
    end
    if d.r ~= "hecho" then
      aChat(f, T(d.r == "otro" and "des_otro" or "des_nada"))
      return
    end
    local j = estado.jugadores[f]
    if j and j.licencia == licencia then
      j.usuario = nil
      j.staff = false
      j.debil = nil
      j.avisoPermisos = nil
      estado.huellas[f] = nil
      if estado.staff.panel then estado.staff.porEnviar[f] = true end
      fijarGrupos(licencia, {}, f)
      guardarEstado()
    end
    estado.ultimaLista = -LISTA_MS
    aChat(f, T("des_hecho"))
  end)
end

RegisterCommand("huddle", function(fuente, args) alHuddle(fuente, args) end, false)

RegisterNetEvent("huddle:aviso:entendido", function(id)
  local f = math.tointeger(tonumber(source))
  if not f or not estado.jugadores[f] or type(id) ~= "string" or #id ~= 16 or not id:match("^%x+$") then return end
  if estado.abiertos[f] then estado.abiertos[f][id] = nil end
  local visto = estado.jugadores[f].avisoMapa
  if visto and visto.id == id then
    estado.jugadores[f].avisoMapa = nil
    SetResourceKvp(visto.clave, visto.version .. ":" .. hoy())
    return
  end
  print(("[huddle] #%d: %s (%s)"):format(f, T("aviso_entendido"), id))
end)

local function reponerDe(f)
  local r = estado.relevo and estado.relevo.jugadores[f]
  local j = estado.jugadores[f]
  if not r then return end
  estado.relevo.jugadores[f] = nil
  if not j or j.licencia ~= r.l then return end
  if r.congelado and estado.congelados[f] then TriggerClientEvent("huddle:congelar", f, true, T("staff_congelado")) end
  for _, a in ipairs(r.avisos) do
    estado.abiertos[f] = estado.abiertos[f] or {}
    estado.abiertos[f][a.id] = { titulo = a.titulo, texto = a.texto, pista = a.pista }
    TriggerClientEvent("huddle:aviso", f, a.id, a.titulo, a.texto, a.pista)
  end
end

RegisterNetEvent("huddle:listo", function()
  local f = math.tointeger(tonumber(source))
  if not f then return end
  reponerDe(f)
  Huddle.reportes.actual.listo(f)
  Huddle.anuncios.actual.listo(f)
end)

local function tomarRelevo()
  local crudo = GetResourceKvpString(Huddle.relevo.clave)
  if crudo == nil then return end
  DeleteResourceKvp(Huddle.relevo.clave)
  local r = Huddle.relevo.leer(crudo, os.time())
  if not r then return end
  estado.relevo = r
  cola.orden = r.total
  estado.movimientos = r.movimientos
  for f, t in pairs(r.temporales) do
    estado.temporales[f] = t
    estado.enCamino[f] = GetGameTimer()
  end
  for f, x in pairs(r.jugadores) do
    local j = estado.jugadores[f]
    if j and j.licencia == x.l then
      j.desde = x.desde
      if x.congelado then
        estado.congelados[f] = true
        local ped = GetPlayerPed(tostring(f))
        if ped and ped ~= 0 then FreezeEntityPosition(ped, true) end
      end
    else
      r.jugadores[f] = nil
    end
  end
  CreateThread(function()
    Wait(10000)
    for f in pairs(r.jugadores) do reponerDe(f) end
  end)
end

cargarLista()
recuperarEstado()
tomarRelevo()
cargarStaff()
cargarCola()
purgarAvisos()
CreateThread(cargarSanciones)
CreateThread(function()
  Wait(REVISAR_COLAS_MS)
  avisarOtrasColas()
end)
AddEventHandler("onResourceStart", function(nombre)
  if GetGameTimer() < REVISAR_COLAS_MS or nombre == RECURSO then return end
  CreateThread(function()
    Wait(1000)
    avisarOtrasColas()
    Huddle.reportes.actual.revisar()
    Huddle.anuncios.actual.revisar()
  end)
end)

CreateThread(function()
  while true do
    ronda()
    avisarConexion()
    rondaStaff()
    avisarMapaDentro()
    revisarConectados()
    limpiarHuellas()
    mandarCola()
    mandarGente()
    consola.ronda()
    Huddle.reportes.actual.ronda()
    Huddle.anuncios.actual.ronda()
    estado.vuelta = GetGameTimer()
    Wait(1000)
  end
end)

