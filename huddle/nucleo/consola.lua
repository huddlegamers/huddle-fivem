Huddle = Huddle or {}
Huddle.consola = {}

local ORDENES = { recursos = true, arrancar = true, parar = true, reiniciar = true, buscar_recursos = true }
local ACES = { arrancar = "ensure", parar = "stop", reiniciar = "restart", buscar_recursos = "refresh" }
local LISTA_ACES = { "ensure", "stop", "restart", "refresh" }
local SIEMPRE = { huddle = true, huddle_actualizador = true, monitor = true, spawnmanager = true, mapmanager = true, baseevents = true, chat = true, sessionmanager = true }
local INTERNO = "_cfx_internal"
local ESTADOS = { stopped = 0, started = 1, starting = 2, stopping = 3 }
local PROTEGIDO = { siempre = 1, cfg = 2, dependiente = 3, nombre = 4 }
local MAXIMO = 2000
local POR_MENSAJE = 100
local TRABAJO_POR_TICK = 40000
local COSTE_LISTAR = 800
local COSTE_MANIFIESTO = 200
local REPASO_MS = 5000
local LISTA_VALE_MS = 600000
local ARRANQUE_MS = 8000
local ASIENTO_MS = 1000
local CAIDA_MS = 250
local LARGO_NOMBRE = 64
local LARGO_DEPENDIENTES = 160
local LARGO_MEDIA_LISTA = 90

Huddle.consola.ORDENES = ORDENES
Huddle.consola.PROTEGIDO = PROTEGIDO

function Huddle.consola.esNombre(valor)
  return type(valor) == "string" and #valor >= 1 and #valor <= LARGO_NOMBRE and valor:match("^[%w_%.%-]+$") ~= nil
end

function Huddle.consola.protegidos(texto)
  local r = {}
  for nombre in (type(texto) == "string" and texto or ""):gmatch("[^,;%s\"']+") do r[nombre:lower()] = true end
  return r
end

function Huddle.consola.juntar(nombres, largo)
  local r, puestos = "", 0
  for _, n in ipairs(nombres) do
    local limpio = n:gsub("[^%w_%.%-]", "_")
    local otro = r == "" and limpio or r .. "," .. limpio
    if #otro > (largo or LARGO_DEPENDIENTES) then break end
    r, puestos = otro, puestos + 1
  end
  return r, #nombres - puestos
end

local function reparto()
  local gastado = 0
  return function(coste)
    gastado = gastado + coste
    if gastado >= TRABAJO_POR_TICK then
      gastado = 0
      Wait(0)
    end
  end
end

function Huddle.consola.dependientes(grafo, nombre, andando, vistos, ceder)
  local r, i, de = {}, 0, nombre
  vistos[nombre] = nombre
  while de do
    local suyos = grafo[de]
    if suyos then
      for j = 1, #suyos do
        local n = suyos[j]
        if vistos[n] ~= nombre and andando[n] then
          vistos[n] = nombre
          r[#r + 1] = n
        end
      end
      if ceder then ceder(#suyos) end
    end
    i = i + 1
    de = r[i]
  end
  return r
end

function Huddle.consola.fijos(nombres, delServidor, ofrece, propio)
  local r = {}
  for _, n in ipairs(nombres) do
    local bajo = n:lower()
    local suyo = delServidor[bajo]
    for _, alias in ipairs(ofrece[n] or {}) do suyo = suyo or delServidor[alias] end
    if SIEMPRE[bajo] or n == propio or n == INTERNO then r[n] = PROTEGIDO.siempre elseif suyo then r[n] = PROTEGIDO.cfg end
  end
  return r
end

function Huddle.consola.motivo(nombre, dependientes, fijos)
  if fijos[nombre] then return fijos[nombre], "" end
  if not Huddle.consola.esNombre(nombre) then return PROTEGIDO.nombre, "" end
  for _, n in ipairs(dependientes) do
    if fijos[n] then return PROTEGIDO.dependiente, n end
  end
  return 0, ""
end

local function estadoDe(nombre)
  return ESTADOS[GetResourceState(nombre)]
end

local function enMarcha(nombre)
  local e = estadoDe(nombre)
  return e == ESTADOS.started or e == ESTADOS.starting
end

local function nombrar()
  local r = {}
  for i = 0, GetNumResources() - 1 do
    local n = GetResourceByFindIndex(i)
    if type(n) == "string" and n ~= "" and #n <= LARGO_NOMBRE * 2 and utf8.len(n) and n ~= INTERNO then r[#r + 1] = n end
  end
  table.sort(r)
  return r
end

local function valores(nombre, clave)
  local r = {}
  for i = 0, (GetNumResourceMetadata(nombre, clave) or 0) - 1 do
    local v = GetResourceMetadata(nombre, clave, i)
    if type(v) == "string" and v ~= "" then r[#r + 1] = v end
  end
  return r
end

local function relacionar(nombres, ceder)
  local real, grafo, ofrece = {}, {}, {}
  for _, n in ipairs(nombres) do
    for _, alias in ipairs(valores(n, "provide")) do
      real[alias] = real[alias] or n
      ofrece[n] = ofrece[n] or {}
      table.insert(ofrece[n], alias:lower())
    end
    ceder(COSTE_MANIFIESTO)
  end
  for _, n in ipairs(nombres) do real[n] = n end
  for _, n in ipairs(nombres) do
    for _, clave in ipairs({ "dependency", "dependencie" }) do
      for _, de in ipairs(valores(n, clave)) do
        local otro = real[de]
        if otro and otro ~= n then
          grafo[otro] = grafo[otro] or {}
          table.insert(grafo[otro], n)
        end
      end
    end
    ceder(COSTE_MANIFIESTO)
  end
  return grafo, ofrece
end

local function fotografiar(nombres)
  local r = {}
  for _, n in ipairs(nombres) do r[n] = GetResourceState(n) end
  return r
end

local function igualFoto(a, b)
  for n, estado in pairs(a) do
    if b[n] ~= estado then return false end
  end
  for n in pairs(b) do
    if a[n] == nil then return false end
  end
  return true
end

local function conRespuesta(fn, nombre)
  local ok, r = pcall(fn, nombre)
  return ok and r and true or false
end

function Huddle.consola.nueva(e)
  local c = { permiso = false, viendo = false, ocupado = false, dicho = nil, ultimo = -REPASO_MS, todos = {}, nombres = {}, grafo = {}, ofrece = {}, foto = nil, turno = nil, listada = nil }

  local function encendida()
    return GetConvarInt("huddle_consola", 0) == 1
  end

  local function permitida(ace)
    return IsPrincipalAceAllowed("resource." .. e.recurso, "command." .. ace) and true or false
  end

  local function delServidor()
    return GetConvar("huddle_consola_protegidos", "")
  end

  local function guardar(todos, ceder)
    local grafo, ofrece = relacionar(todos, ceder)
    c.todos, c.grafo, c.ofrece, c.foto = todos, grafo, ofrece, nil
  end

  local function vigilar(texto)
    return Huddle.consola.fijos(c.todos, Huddle.consola.protegidos(texto), c.ofrece, e.recurso)
  end

  local function contar()
    local faltan = {}
    for _, ace in ipairs(LISTA_ACES) do
      if not permitida(ace) then faltan[#faltan + 1] = ace end
    end
    local m = { t = "consola", on = encendida(), act = e.actualizando() and true or false, f = #faltan > 0 and faltan or nil }
    local firma = tostring(m.on) .. tostring(m.act) .. table.concat(faltan, ",")
    if firma == c.dicho then return end
    c.dicho = firma
    e.enviar(m)
  end

  local function medir(foto, texto, ceder)
    local grafo, fijos, andando, vistos = c.grafo, vigilar(texto), {}, {}
    for n, estado in pairs(foto) do andando[n] = estado == "started" or estado == "starting" end
    return function(n)
      local caen = andando[n] and Huddle.consola.dependientes(grafo, n, andando, vistos, ceder) or {}
      local p, quien = Huddle.consola.motivo(n, caen, fijos)
      return { n, ESTADOS[foto[n]] or 4, p, quien, (Huddle.consola.juntar(caen)), #caen }
    end
  end

  local function mirar()
    c.ultimo = GetGameTimer()
    contar()
    if not c.listada then return nil end
    local texto, foto = delServidor(), fotografiar(c.todos)
    if c.foto and c.texto == texto and igualFoto(foto, c.foto) then return nil end
    return foto, texto
  end

  local function recalcular(turno, foto, texto)
    local ceder = reparto()
    local situacion = medir(foto, texto, ceder)
    local cambian, faltan, firmas = {}, {}, {}
    for n in pairs(c.nombres) do
      if foto[n] == nil then faltan[#faltan + 1] = n end
    end
    for _, n in ipairs(c.todos) do
      if c.nombres[n] then
        if foto[n] == "missing" then
          faltan[#faltan + 1] = n
        else
          local s = situacion(n)
          firmas[n] = table.concat(s, "|", 2)
          if firmas[n] ~= c.nombres[n] then cambian[#cambian + 1] = s end
          ceder(1)
        end
        if c.turno ~= turno then return end
      end
    end
    local ultimo = math.max(#cambian, #faltan)
    for i = 1, ultimo, POR_MENSAJE do
      local r, x = {}, {}
      for j = i, math.min(ultimo, i + POR_MENSAJE - 1) do
        local s, n = cambian[j], faltan[j]
        if s then
          r[#r + 1] = s
          c.nombres[s[1]] = firmas[s[1]]
        end
        if n then
          x[#x + 1] = n
          c.nombres[n] = nil
        end
      end
      e.enviar({ t = "recd", r = #r > 0 and r or nil, x = #x > 0 and x or nil })
      if i + POR_MENSAJE <= ultimo then Wait(0) end
      if c.turno ~= turno then return end
    end
    c.foto, c.texto = foto, texto
  end

  local function repasar(aparte)
    local foto, texto = mirar()
    if not foto then return end
    local turno = {}
    c.turno = turno
    local function hacer()
      local bien, fallo = pcall(recalcular, turno, foto, texto)
      if c.turno == turno then c.turno = nil end
      if not bien then print(e.T("con_fallo", { nombre = e.T("orden_recursos"), motivo = tostring(fallo):sub(1, 160) })) end
    end
    if aparte then CreateThread(hacer) else hacer() end
  end

  local function listar(id)
    local ceder = reparto()
    local todos = nombrar()
    local n = math.min(#todos, MAXIMO)
    guardar(todos, ceder)
    c.nombres = {}
    local texto, foto = delServidor(), fotografiar(todos)
    local situacion = medir(foto, texto, ceder)
    local partes = math.max(1, math.ceil(n / POR_MENSAJE))
    for p = 1, partes do
      local r = {}
      for i = (p - 1) * POR_MENSAJE + 1, math.min(p * POR_MENSAJE, n) do
        local nombre = todos[i]
        local s = situacion(nombre)
        c.nombres[nombre] = table.concat(s, "|", 2)
        r[#r + 1] = {
          s[1], s[2], s[3], s[4], s[5], s[6],
          Huddle.staff.limpiar(GetResourceMetadata(nombre, "version", 0), 24),
          Huddle.staff.limpiar(GetResourceMetadata(nombre, "author", 0), 48),
          Huddle.staff.limpiar(GetResourceMetadata(nombre, "description", 0), 120)
        }
        ceder(COSTE_LISTAR)
      end
      e.enviar({ t = "recs", id = id, p = p, de = partes, tot = #todos, r = #r > 0 and r or nil })
    end
    c.foto, c.texto = foto, texto
    c.listada = GetGameTimer()
    return todos
  end

  local function asentar(nombre)
    local hasta = GetGameTimer() + ARRANQUE_MS
    while estadoDe(nombre) == ESTADOS.starting and GetGameTimer() < hasta do Wait(250) end
    if estadoDe(nombre) == ESTADOS.started then Wait(ASIENTO_MS) end
    return estadoDe(nombre)
  end

  local function conLista(codigo, avisados, otros)
    local conOtros = #(otros or {}) > 0
    if not conOtros and #avisados == 0 then return codigo end
    local largo = conOtros and LARGO_MEDIA_LISTA or nil
    local a, faltanA = Huddle.consola.juntar(avisados, largo)
    local o, faltanO = Huddle.consola.juntar(otros or {}, largo)
    local r = codigo .. ":" .. a .. (conOtros and ";" .. o or "")
    if faltanA + faltanO == 0 then return r end
    return r .. (conOtros and "" or ";") .. ";" .. faltanA .. ";" .. faltanO
  end

  local function enPie(menos)
    local r = {}
    for _, n in ipairs(c.todos) do
      if n ~= menos and enMarcha(n) then r[#r + 1] = n end
    end
    return r
  end

  local function caidos(antes, caen)
    local avisado, avisados, otros = {}, {}, {}
    for _, n in ipairs(caen) do
      avisado[n] = true
      if not enMarcha(n) then avisados[#avisados + 1] = n end
    end
    for _, n in ipairs(antes) do
      if not avisado[n] and not enMarcha(n) then otros[#otros + 1] = n end
    end
    return avisados, otros
  end

  local function arrancar(nombre)
    if enMarcha(nombre) then return "rechazada", "ya_marcha" end
    conRespuesta(StartResource, nombre)
    local s = asentar(nombre)
    if s == ESTADOS.started then return "hecho", "marcha" end
    if s == ESTADOS.starting then return "hecho", "arrancando" end
    return "fallo", "no_arranca"
  end

  local function parar(nombre, caen)
    if not enMarcha(nombre) then return "rechazada", "ya_parado" end
    local antes = enPie(nombre)
    conRespuesta(StopResource, nombre)
    if estadoDe(nombre) ~= ESTADOS.stopped then return "fallo", "no_para" end
    Wait(CAIDA_MS)
    if enMarcha(nombre) then return "fallo", "no_para" end
    return "hecho", conLista("parado", caidos(antes, caen))
  end

  local function reiniciar(nombre, caen, confirmado)
    if not enMarcha(nombre) then return "rechazada", "ya_parado" end
    if not confirmado and GetNumPlayerIndices() > 0 then return "rechazada", "gente" end
    local antes = enPie(nombre)
    conRespuesta(StopResource, nombre)
    if estadoDe(nombre) ~= ESTADOS.stopped then return "fallo", "no_para" end
    local avisados, otros = caidos(antes, caen)
    conRespuesta(StartResource, nombre)
    for _, grupo in ipairs({ avisados, otros }) do
      for _, n in ipairs(grupo) do
        if not enMarcha(n) then conRespuesta(StartResource, n) end
      end
    end
    local s = asentar(nombre)
    local fuera, contado = {}, {}
    for _, grupo in ipairs({ caen, otros }) do
      for _, n in ipairs(grupo) do
        if not contado[n] and not enMarcha(n) then
          contado[n] = true
          fuera[#fuera + 1] = n
        end
      end
    end
    if s ~= ESTADOS.started and s ~= ESTADOS.starting then return "fallo", conLista("no_vuelve", fuera) end
    if #fuera > 0 then return "fallo", conLista("sin_dependientes", fuera) end
    return "hecho", conLista(s == ESTADOS.starting and "arrancando" or "marcha", avisados, otros)
  end

  local function buscar(o)
    local antes, nuevos = {}, 0
    for _, n in ipairs(nombrar()) do antes[n] = true end
    ExecuteCommand("refresh")
    for _, n in ipairs(listar(o.id)) do
      if not antes[n] then nuevos = nuevos + 1 end
    end
    return "hecho", "nuevos:" .. nuevos
  end

  local function decir(o, d, nombre)
    local por = Huddle.staff.nombre(d.por)
    print(e.T("con_linea", { por = por ~= "" and por or "Huddle", orden = e.T("orden_" .. o.tipo), nombre = nombre ~= "" and " · " .. nombre or "" }))
  end

  local function ejecutar(o)
    if not c.permiso then return "sin_permiso_local", "funcion" end
    if not encendida() then return "sin_permiso_local", "consola" end
    if e.actualizando() then return "rechazada", "actualizando" end
    local ace = ACES[o.tipo]
    if ace and not permitida(ace) then return "sin_permiso_local", "ace:" .. ace end
    if o.tipo == "recursos" then
      listar(o.id)
      return "hecho", nil
    end
    local ok, d = pcall(json.decode, o.d)
    d = ok and type(d) == "table" and d or {}
    if o.tipo == "buscar_recursos" then
      decir(o, d, "")
      return buscar(o)
    end
    local nombre = d.r
    if not Huddle.consola.esNombre(nombre) then return "rechazada", "nombre" end
    if not c.nombres[nombre] or not c.listada or not c.viendo and GetGameTimer() - c.listada > LISTA_VALE_MS then return "rechazada", "lista" end
    guardar(nombrar(), reparto())
    if not c.permiso then return "sin_permiso_local", "funcion" end
    if e.actualizando() then return "rechazada", "actualizando" end
    if GetResourceState(nombre) == "missing" then return "rechazada", "lista" end
    local vivos = {}
    for _, n in ipairs(enPie()) do vivos[n] = true end
    local caen = vivos[nombre] and Huddle.consola.dependientes(c.grafo, nombre, vivos, {}) or {}
    local p, quien = Huddle.consola.motivo(nombre, caen, vigilar(delServidor()))
    if p ~= 0 then return "rechazada", p == PROTEGIDO.dependiente and "protegido:" .. quien or "protegido" end
    decir(o, d, nombre)
    if o.tipo == "arrancar" then return arrancar(nombre) end
    if o.tipo == "parar" then return parar(nombre, caen) end
    return reiniciar(nombre, caen, d.conf == true)
  end

  function c.atender(o, responder)
    if c.ocupado then
      responder("rechazada", "ocupado")
      return
    end
    c.ocupado = true
    c.turno = nil
    CreateThread(function()
      Wait(0)
      local bien, estado, detalle = pcall(ejecutar, o)
      if not bien then
        print(e.T("con_fallo", { nombre = o.tipo, motivo = tostring(estado):sub(1, 160) }))
        estado, detalle = "fallo", "interno"
      elseif estado ~= "hecho" and (estado ~= "rechazada" or detalle ~= "gente") then
        print(e.T("con_fallo", { nombre = e.T("orden_" .. o.tipo), motivo = detalle or estado }))
      end
      if c.viendo then pcall(repasar) end
      c.ocupado = false
      responder(estado, detalle)
    end)
  end

  function c.recibir(m)
    if m.t == "recmira" then
      if not c.permiso then return true end
      c.viendo = true
      c.dicho = nil
      contar()
      c.ultimo = GetGameTimer()
      return true
    elseif m.t == "recdeja" then
      c.soltar()
      return true
    end
    return false
  end

  function c.fijar(permiso)
    c.permiso = permiso
    if not permiso then c.soltar() end
  end

  function c.soltar()
    c.viendo = false
    c.dicho = nil
    c.turno = nil
  end

  function c.ronda()
    if not c.viendo or c.ocupado or c.turno or GetGameTimer() - c.ultimo < REPASO_MS then return end
    repasar(true)
  end

  return c
end
