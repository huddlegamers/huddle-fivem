Huddle = Huddle or {}

local RECURSO = GetCurrentResourceName()
local FICHERO_LISTA = "cache-lista.json"
local KVP_ESTADO = "huddle:estado"
local RUTA_LOTE = "/api/fivem/recurso/v1/lote"
local RUTA_BILLETE = "/api/fivem/recurso/v2/billete"
local VERSION = "1.3.0"
local ENLACE_PAUSA_MS = 300000
local SIN_ENLACE_MIN_MS = 300000
local SIN_ENLACE_MAX_MS = 3600000
local ESPERA_RESPUESTA_MS = 8000
local LATIDO_MS = 10000
local LISTA_MS = 600000
local CODIGO_REPASO_MS = 5000
local CODIGO_MAXIMO_MS = 600000
local CODIGO_FALLOS_MAXIMOS = 2
local COLA_REPASO_MS = 2000
local ENTRADAS_POR_LOTE = 32
local AVISOS_POR_LOTE = 8
local AVISOS_EN_ESPERA = 16
local MOVIMIENTOS_MS = 120000
local MOVIMIENTOS_MAXIMOS = 128
local LARGO_TEXTO = 300
local LARGO_NOMBRE = 48

local idioma = GetConvar("huddle_idioma", "es") == "en" and "en" or "es"
local T = Huddle.textos(idioma)
local clave = GetConvar("huddle_clave", "")
local base = GetConvar("huddle_url", "https://huddlegamers.com"):gsub("/+$", "")
local siCae = GetConvar("huddle_si_cae", "cerrar")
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
  enlace = { listo = false, n = 0, lote = 60000, refresco = 120000, firma = nil, billete = false, sinRuta = 0 },
  ordenesVistas = {}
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
  SaveResourceFile(RECURSO, FICHERO_LISTA, json.encode(l), -1)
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
  for f, j in pairs(estado.jugadores) do jugadores[#jugadores + 1] = { f = f, u = j.usuario, l = j.licencia, s = j.staff == true } end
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
  SetResourceKvp(KVP_ESTADO, json.encode({ j = jugadores, a = aplicados }))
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
        estado.jugadores[f] = { usuario = type(j.u) == "string" and j.u or nil, licencia = j.l, staff = j.s == true, marcoPendiente = true }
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

local function aplicarRespuesta(r, ids)
  if type(r) ~= "table" then return end
  if r.verificacion == "pendiente" or r.verificacion == "sin_verificar" then
    if not estado.avisoVerificar then print(T(r.verificacion == "pendiente" and "verificar_pendiente" or "verificar_perdida")) end
    estado.avisoVerificar = true
    estado.sinVerificar = true
    fallarPendientes(ids, "sin_verificar")
    return
  elseif r.verificacion == "verificado" then
    estado.sinVerificar = false
    estado.avisoVerificar = false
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
      if type(g) == "table" then
        j.staff = g.s == true
        fijarGrupos(j.licencia, type(g.g) == "table" and g.g or {}, f)
      end
    end
  end
  if type(r.lista) == "table" then guardarLista(r.lista) end
end

local function tratarRespuesta(codigo, r, cabeceras, ids)
  if codigo == 200 and type(r) == "table" then
    estado.claveRechazada = false
    aplicarRespuesta(r, ids)
    return
  elseif codigo == 410 then
    if not estado.quitado then print(T("quitado")) end
    estado.quitado = true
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
    local r = nil
    if codigo == 200 then
      local ok, d = pcall(json.decode, texto or "")
      if ok then r = d else codigo = 0 end
    end
    tratarRespuesta(codigo, r, cabeceras, ids)
  end, "POST", json.encode(cuerpo), { ["Content-Type"] = "application/json", ["Authorization"] = "Bearer " .. clave })
  CreateThread(function()
    Wait(ESPERA_RESPUESTA_MS)
    if estado.enEnvio == marca and GetGameTimer() - enviado >= ESPERA_RESPUESTA_MS then
      estado.enEnvio = nil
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

local CODIGOS_ENLACE = { quitado = 410, credencial = 401, espera = 429 }

local function atenderOrden(o)
  if type(o) ~= "table" or type(o.id) ~= "string" or #o.id ~= 16 or not o.id:match("^%x+$") then return end
  local resultado, motivo = Huddle.ordenes.comprobar(servidorId, huellaClave, o, os.time() * 1000, estado.ordenesVistas, function(f) return GetPlayerIdentifierByType(f, "license") end)
  local detalle = nil
  if resultado == "valida" then
    resultado = "hecho"
    if o.tipo == "ping" then
      detalle = "pong"
    else
      detalle = json.encode({ v = VERSION, jugadores = GetNumPlayerIndices(), verificado = not estado.sinVerificar })
    end
  else
    print(T("orden_rechazada", { tipo = type(o.tipo) == "string" and o.tipo:sub(1, 32) or "?", motivo = motivo or resultado }))
  end
  TriggerEvent("huddle:enlace:enviar", json.encode({ t = "resultado", id = o.id, estado = resultado, detalle = detalle }))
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
  elseif m.t == "modo" then
    local lote, refresco = math.tointeger(m.lote), math.tointeger(m.refresco)
    if lote and lote >= 10000 and lote <= 3600000 then estado.enlace.lote = lote end
    if refresco and refresco >= 10000 and refresco <= 3600000 then estado.enlace.refresco = refresco end
  elseif m.t == "orden" then
    atenderOrden(m.o)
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
  elseif que == "cerrado" or que == "sin_ws" then
    estado.enlace.listo = false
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
      entradas[#entradas + 1] = { f = f, licencia = p.licencia, fivem = p.fivem, codigo = p.codigo }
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
  end
  if ahora - estado.ultimaLista >= LISTA_MS then
    estado.ultimaLista = ahora
    cuerpo.lista = true
  end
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

local function consultar(f, licencia, fivem, codigo)
  estado.pendientes[f] = { licencia = licencia, fivem = fivem, codigo = codigo, desde = GetGameTimer() }
  local p = estado.pendientes[f]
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

local function alConectar(_, _, deferrals)
  local f = source
  deferrals.defer()
  Wait(0)
  deferrals.update(T("comprobando"))
  local licencia = GetPlayerIdentifierByType(f, "license")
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
  local d = valida and consultar(f, licencia, fivem, nil) or { t = "sin_huddle" }
  if d.t == "quitado" or d.t == "sin_verificar" then
    Wait(0)
    deferrals.done()
    return
  end
  local limite = GetGameTimer() + CODIGO_MAXIMO_MS
  local fallos = 0
  while d.t == "codigo" do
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
  end
  if d.t == "sin_huddle" then d = decidirSinHuddle(licencia) end
  if d.t ~= "dentro" then
    Wait(0)
    deferrals.done(textoFuera(d.motivo))
    return
  end
  local prioridad = cola:prioridadCon(d.usuario, math.tointeger(d.prioridad) or 0, estado.ajustes.graciaMin, os.time() * 1000)
  cola:entrar(f, prioridad, d.staff == true)
  while not cola:puedePasar(f, ocupadas(), GetConvarInt("sv_maxclients", 48), estado.ajustes.plazas) do
    if not presente(f) then
      cola:salir(f)
      return
    end
    deferrals.presentCard(Huddle.tarjetas.cola(cola:puesto(f) or 1, cola:total(), prioridad > 0 or d.staff == true, T))
    Wait(COLA_REPASO_MS)
  end
  cola:salir(f)
  estado.enCamino[f] = GetGameTimer()
  estado.temporales[f] = { usuario = type(d.usuario) == "string" and d.usuario or nil, licencia = licencia, staff = d.staff == true }
  fijarGrupos(licencia, type(d.grupos) == "table" and d.grupos or {}, nil)
  Wait(0)
  deferrals.done()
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

local function anotarMovimiento(tipo, usuario)
  if not valida or not estado.ajustes.registros or #estado.movimientos >= MOVIMIENTOS_MAXIMOS then return end
  if #estado.movimientos == 0 and GetGameTimer() - estado.ultimosMovimientos >= MOVIMIENTOS_MS then estado.ultimosMovimientos = GetGameTimer() end
  estado.movimientos[#estado.movimientos + 1] = { t = tipo, u = type(usuario) == "string" and usuario or nil }
end

Huddle.anotarAviso = anotarAviso

AddEventHandler("playerJoining", function(viejo)
  local f = source
  local t = tonumber(viejo)
  local datos = t and estado.temporales[t]
  if datos and GetPlayerIdentifierByType(f, "license") ~= datos.licencia then return end
  if t then
    estado.temporales[t] = nil
    estado.enCamino[t] = nil
  end
  anotarMovimiento("e", datos and datos.usuario)
  if not datos then return end
  estado.jugadores[f] = datos
  guardarEstado()
  if estado.aplicados[datos.licencia] then aplicarMarco(f) end
end)

AddEventHandler("playerDropped", function()
  local f = source
  local j = estado.jugadores[f]
  estado.jugadores[f] = nil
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

local function nombreJugador(f)
  local n = tonumber(f)
  if not n or n < 1 then return nil end
  return recortar(GetPlayerName(math.tointeger(n)), LARGO_NOMBRE)
end

AddEventHandler("txAdmin:events:scheduledRestart", deTxAdmin(function(datos)
  local s = math.tointeger(datos.secondsRemaining)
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
  anotarAviso({ t = "anuncio", autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.message, LARGO_TEXTO) })
end))

AddEventHandler("txAdmin:events:playerBanned", deTxAdmin(function(datos)
  local nombre = datos.targetName
  if nombre == "identifiers" then nombre = nil end
  anotarAviso({ t = "sancion", autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.reason, LARGO_TEXTO), objetivo = recortar(nombre, LARGO_NOMBRE) or nombreJugador(datos.targetNetId) })
end))

AddEventHandler("txAdmin:events:playerKicked", deTxAdmin(function(datos)
  local objetivo = tonumber(datos.target) == -1 and "*" or nombreJugador(datos.target)
  anotarAviso({ t = "expulsion", autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.reason, LARGO_TEXTO), objetivo = objetivo })
end))

AddEventHandler("txAdmin:events:playerWarned", deTxAdmin(function(datos)
  anotarAviso({ t = "aviso", autor = recortar(datos.author, LARGO_NOMBRE), texto = recortar(datos.reason, LARGO_TEXTO), objetivo = recortar(datos.targetName, LARGO_NOMBRE) or nombreJugador(datos.targetNetId or datos.target) })
end))

AddEventHandler("onResourceStop", function(nombre)
  if nombre ~= RECURSO then return end
  for licencia in pairs(estado.aplicados) do fijarGrupos(licencia, {}, nil) end
end)

cargarLista()
recuperarEstado()

CreateThread(function()
  while true do
    ronda()
    Wait(1000)
  end
end)
