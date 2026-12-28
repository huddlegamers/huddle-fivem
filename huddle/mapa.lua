local RECURSO = GetCurrentResourceName()
local POR_TICK = 250
local MUESTRA_MS = 5000
local LENTO_MS = 100
local MUY_LENTO_MS = 250
local LENTOS_SEGUIDOS = 3
local LENTOS_VENTANA_MS = 10000
local FRENO_S = 30
local SIGUE_MAXIMO = 5
local ENTIDADES_TICK = 500
local ENTIDADES_MUESTRA = 4000
local PREVIA_MS = 600000

local m = { permiso = false, n = 0, cada = 0, una = false, sc = 0, sigue = {}, ultimo = -60000, ultimoSeguido = -60000, muestra = -MUESTRA_MS, lectura = nil, tick = nil, lentos = {}, frenoHasta = 0, dicho = nil, horas = 0, trafico = Huddle.mapa.traficoNuevo(), desde = nil, recorrido = nil, turno = 0, envio = nil, plano = 0, alertas = nil, previa = nil, previaHasta = 0, vigilado = -Huddle.alertas.CADA_MS, grabado = -Huddle.reportes.CADA_MS, evaluar = nil }
Huddle.mapa.actual = m

local function enlazado()
  return Huddle.estado.enlace.listo == true
end

local function enviar(tabla)
  if enlazado() then TriggerEvent("huddle:enlace:enviar", json.encode(tabla)) end
end

local function conOneSync()
  return GetConvar("onesync", "off") ~= "off"
end

local function encendido()
  return GetConvarInt("huddle_mapa", 0) == 1
end

local function conAlertas()
  return GetConvarInt("huddle_mapa_alertas", 0) == 1
end

local function olvidarTrafico()
  m.trafico = Huddle.mapa.traficoNuevo()
  m.desde, m.recorrido, m.envio = nil, nil, nil
end

local function parar()
  m.cada, m.una, m.sc, m.sigue, m.lectura, m.tick = 0, false, 0, {}, nil, nil
  m.horas, m.recorrido, m.envio = 0, nil, nil
  if m.alertas then m.previa, m.previaHasta = m.alertas, GetGameTimer() + PREVIA_MS end
  m.alertas, m.evaluar = nil, nil
end

local function contarEstado()
  if not m.permiso or not enlazado() then return end
  local c, os, al = encendido(), conOneSync(), conAlertas()
  local firma = tostring(c) .. tostring(os) .. tostring(al)
  if firma == m.dicho then return end
  m.dicho = firma
  if not al then m.alertas, m.evaluar, m.previa = nil, nil, nil end
  if not c then
    parar()
    m.previa = nil
    olvidarTrafico()
  end
  enviar({ t = "mapae", c = c, os = os, al = al })
end

local function leerCrudo(f)
  local s = tostring(f)
  local ped = GetPlayerPed(s)
  if not ped or ped == 0 then return nil end
  local c = GetEntityCoords(ped)
  local v = GetVehiclePedIsIn(ped, false)
  local en = v and v ~= 0 and v or nil
  local de = en or ped
  return { x = c.x, y = c.y, z = c.z, rumbo = GetEntityHeading(de), vel = GetEntitySpeed(de), vehiculo = en and (GetVehicleType(en) or "automobile") or nil, inst = GetPlayerRoutingBucket(s), coche = en }
end

local function leer(f, j)
  local ok, crudo = pcall(leerCrudo, f)
  return Huddle.mapa.punto(f, ok and crudo or nil, j.staff == true), ok and crudo and crudo.coche or nil
end

local function vehiculoDe(f)
  local ped = GetPlayerPed(tostring(f))
  local v = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false)
  return v and v ~= 0 and v or nil
end

local function responderSeguidos()
  local lista = {}
  for f, hl in pairs(m.sigue) do
    local j = Huddle.estado.jugadores[f]
    if j then
      j.hl = j.hl or Huddle.sha256(j.licencia):sub(1, 8)
      if j.hl == hl then
        local r = Huddle.estado.staff.refs[f]
        lista[#lista + 1] = { f, hl, Huddle.staff.nombre(GetPlayerName(f)), r and r.r or false }
      end
    end
  end
  local vivos = {}
  for _, x in ipairs(lista) do vivos[x[1]] = x[2] end
  m.sigue = vivos
  enviar({ t = "seguidos", n = m.n, j = #lista > 0 and lista or nil })
end

function Huddle.mapa.recibir(t)
  if t.t == "permisos" then
    local antes = m.permiso
    m.permiso = t.mapa == true
    if not m.permiso then
      parar()
      m.previa = nil
      olvidarTrafico()
      m.dicho = nil
    elseif not antes then
      contarEstado()
    end
    return false
  end
  if t.t == "alertas" then
    m.alertas, m.evaluar = m.permiso and Huddle.alertas.nueva(t, m.alertas or m.previa) or nil, nil
    m.previa = nil
    return true
  end
  if t.t ~= "mapa" then return false end
  if not m.permiso or not encendido() or not conOneSync() then return true end
  local cada = math.tointeger(t.cada) or 0
  local antes = m.cada
  m.cada = cada > 0 and math.max(2000, math.min(cada, 60000)) or 0
  if t.una == true or (m.cada > 0 and antes == 0) then m.una = true end
  if m.cada == 0 and not m.una and m.lectura then m.lectura.ve = false end
  m.sc = math.tointeger(t.sc) == 1000 and 1000 or 0
  m.n = math.tointeger(t.n) or 0
  m.horas = math.max(0, math.min(24, math.tointeger(t.tr) or 0))
  local plano = math.tointeger(t.pl) or 0
  if plano ~= m.plano then
    olvidarTrafico()
    m.plano = plano
  end
  local habia = next(m.sigue) ~= nil
  m.sigue = {}
  local cuantos = 0
  for _, x in ipairs(type(t.sigue) == "table" and t.sigue or {}) do
    local f = type(x) == "table" and math.tointeger(x[1])
    if f and type(x[2]) == "string" and #x[2] == 8 and cuantos < SIGUE_MAXIMO then
      m.sigue[f] = x[2]
      cuantos = cuantos + 1
    end
  end
  if cuantos > 0 or habia then responderSeguidos() end
  return true
end

local function frenar(ahora)
  m.lectura, m.recorrido, m.tick, m.lentos, m.evaluar = nil, nil, nil, {}, nil
  m.frenoHasta = ahora + FRENO_S * 1000
  if m.cada > 0 then enviar({ t = "mapap", s = FRENO_S }) end
end

local function vaMal(ahora)
  local d = m.tick and ahora - m.tick or 0
  if d > MUY_LENTO_MS then return true end
  if d > LENTO_MS then m.lentos[#m.lentos + 1] = ahora end
  while m.lentos[1] and ahora - m.lentos[1] > LENTOS_VENTANA_MS do table.remove(m.lentos, 1) end
  return #m.lentos >= LENTOS_SEGUIDOS
end

local function cerrarTrafico()
  local hora = os.time() // 3600
  m.desde = m.desde or hora
  if m.horas == 0 or m.envio or hora == m.desde or (hora - m.desde < m.horas and hora % m.horas ~= 0) then return end
  if #m.trafico.claves > 0 then m.envio = { de = m.trafico, i = 1, trozos = {} } end
  m.trafico = Huddle.mapa.traficoNuevo()
  m.recorrido = nil
  m.desde = hora
end

local function enviarTrafico()
  local e = m.envio
  if e.i <= #e.de.claves then
    e.trozos[#e.trozos + 1], e.i = Huddle.mapa.trozoTrafico(e.de, e.i, m.plano)
    return
  end
  m.envio = nil
  TriggerEvent("huddle:enlace:trafico", table.concat(e.trozos))
end

local function recorrer()
  local r = m.recorrido
  if not r.vehiculos then
    r.vehiculos, r.peatones = GetAllVehicles() or {}, GetAllPeds() or {}
    r.total = #r.vehiculos + #r.peatones
    r.quedan = math.min(r.total, ENTIDADES_MUESTRA)
    r.i = r.total > ENTIDADES_MUESTRA and m.turno % r.total or 0
    m.turno = r.i + r.quedan
    return
  end
  for _ = 1, math.min(ENTIDADES_TICK, r.quedan) do
    local i = r.i % r.total + 1
    r.i, r.quedan = r.i + 1, r.quedan - 1
    local coche = i <= #r.vehiculos
    local ok, c = pcall(coche and Huddle.mapa.mirarVehiculo or Huddle.mapa.mirarPeaton, coche and r.vehiculos[i] or r.peatones[i - #r.vehiculos], r.ocupados)
    if ok and c then Huddle.mapa.sumarTrafico(m.trafico, c.x, c.y, c.z, coche) end
  end
  if r.quedan <= 0 then m.recorrido = nil end
end

local function empezar(ahora, cuantos)
  local cada = Huddle.mapa.cadencia(m.cada, cuantos)
  local ve = m.una or (m.cada > 0 and ahora - m.ultimo >= cada)
  local pisa = m.horas > 0 and ahora - m.muestra >= MUESTRA_MS
  local vigila = m.alertas ~= nil and conAlertas() and (ve or ahora - m.vigilado >= Huddle.mapa.cadencia(Huddle.alertas.CADA_MS, cuantos))
  local graba = Huddle.reportes.actual.graba() and ahora - m.grabado >= Huddle.mapa.cadencia(Huddle.reportes.CADA_MS, cuantos)
  if not ve and not pisa and not vigila and not graba then return false end
  local lista = {}
  for f in pairs(Huddle.estado.jugadores) do lista[#lista + 1] = f end
  if ve then
    m.ultimo = ahora
    m.una = false
  end
  if pisa then m.muestra = ahora end
  if vigila then m.vigilado = ahora end
  if graba then m.grabado = ahora end
  m.lectura = { ve = ve, pisa = pisa, vigila = vigila, graba = graba, cada = m.cada > 0 and cada or 0, lista = lista, i = 1, puntos = {}, ocupados = {} }
  return true
end

local function avanzar()
  local l = m.lectura
  local fin = math.min(l.i + POR_TICK - 1, #l.lista)
  for k = l.i, fin do
    local f = l.lista[k]
    local j = Huddle.estado.jugadores[f]
    if j then
      local ok, p, coche
      if l.ve or l.vigila or l.graba then
        p, coche = leer(f, j)
        if #l.puntos < 2048 then l.puntos[#l.puntos + 1] = p end
      else
        ok, coche = pcall(vehiculoDe, f)
        coche = ok and coche or nil
      end
      if coche then l.ocupados[coche] = true end
    end
  end
  l.i = fin + 1
  if l.i <= #l.lista then return end
  m.lectura, m.tick = nil, nil
  if l.graba then Huddle.reportes.actual.muestra(l.puntos) end
  if l.pisa and m.horas > 0 and not m.recorrido then m.recorrido = { ocupados = l.ocupados } end
  if l.vigila and m.alertas then m.evaluar = Huddle.alertas.empezar(m.alertas, l.puntos, GetGameTimer(), os.time() // 60) end
  if l.ve and enlazado() then TriggerEvent("huddle:enlace:binario", Huddle.mapa.trama(l.puntos, l.cada, false)) end
end

local function evaluar()
  local x, hecho = Huddle.alertas.seguir(m.evaluar, Huddle.alertas.TRABAJO)
  if hecho then m.evaluar = nil end
  if not x then return end
  local quienes = {}
  for _, f in ipairs(x.j) do quienes[#quienes + 1] = { f, Huddle.staff.nombre(GetPlayerName(f)) } end
  enviar({ t = "alerta", v = x.v, r = x.r, n = x.n, j = quienes })
end

local function seguidos(ahora)
  if m.sc == 0 or m.cada == 0 or next(m.sigue) == nil or ahora - m.ultimoSeguido < m.sc then return end
  m.ultimoSeguido = ahora
  local puntos = {}
  for f in pairs(m.sigue) do
    local j = Huddle.estado.jugadores[f]
    if j then puntos[#puntos + 1] = (leer(f, j)) end
  end
  if #puntos > 0 then TriggerEvent("huddle:enlace:binario", Huddle.mapa.trama(puntos, m.sc, true)) end
end

function Huddle.mapa.activo()
  return m.permiso and enlazado() and encendido() and conOneSync()
end

local function vuelta()
  if m.previa and GetGameTimer() > m.previaHasta then m.previa = nil end
  contarEstado()
  if not Huddle.mapa.activo() then return 1000 end
  local ahora = GetGameTimer()
  cerrarTrafico()
  if (m.lectura or m.recorrido or m.envio or m.evaluar) and vaMal(ahora) then
    frenar(ahora)
    return 1000
  end
  if ahora < m.frenoHasta then return 1000 end
  if m.evaluar then
    evaluar()
    seguidos(ahora)
    m.tick = m.evaluar and ahora or nil
    return m.evaluar and 0 or 200
  end
  if not m.lectura then
    local n = 0
    for _ in pairs(Huddle.estado.jugadores) do n = n + 1 end
    seguidos(ahora)
    if not empezar(ahora, n) then
      if not m.recorrido and not m.envio then
        m.tick = nil
        return m.cada > 0 and 200 or 1000
      end
      m.tick = ahora
      if m.recorrido then recorrer() else enviarTrafico() end
      return 0
    end
  end
  m.tick = ahora
  avanzar()
  if m.evaluar then m.tick = ahora end
  return (m.lectura or m.recorrido or m.envio or m.evaluar) and 0 or 200
end

AddEventHandler("huddle:enlace:estado", function(que)
  local quien = GetInvokingResource and GetInvokingResource() or nil
  if quien ~= nil and quien ~= RECURSO then return end
  if que == "abierto" then return end
  m.permiso = false
  m.dicho = nil
  parar()
end)

AddEventHandler("playerDropped", function()
  local f = math.tointeger(tonumber(source))
  if not f or not m.sigue[f] then return end
  m.sigue[f] = nil
  responderSeguidos()
end)

CreateThread(function()
  while true do
    local espera = vuelta()
    m.vuelta = GetGameTimer()
    Wait(espera)
  end
end)
