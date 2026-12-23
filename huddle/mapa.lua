local RECURSO = GetCurrentResourceName()
local POR_TICK = 250
local MUESTRA_MS = 5000
local LENTO_MS = 100
local MUY_LENTO_MS = 250
local LENTOS_SEGUIDOS = 3
local LENTOS_VENTANA_MS = 10000
local FRENO_S = 30
local SIGUE_MAXIMO = 5

local m = { permiso = false, n = 0, cada = 0, una = false, sc = 0, sigue = {}, ultimo = -60000, ultimoSeguido = -60000, muestra = -MUESTRA_MS, hora = nil, paso = Huddle.mapa.pasoNuevo(), lectura = nil, tick = nil, lentos = {}, frenoHasta = 0, dicho = nil }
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

local function olvidarPaso()
  m.paso = Huddle.mapa.pasoNuevo()
  m.hora = nil
end

local function parar()
  m.cada, m.una, m.sc, m.sigue, m.lectura, m.tick = 0, false, 0, {}, nil, nil
end

local function contarEstado()
  if not m.permiso or not enlazado() then return end
  local c, os = encendido(), conOneSync()
  local firma = tostring(c) .. tostring(os)
  if firma == m.dicho then return end
  m.dicho = firma
  if not c then
    parar()
    olvidarPaso()
  end
  enviar({ t = "mapae", c = c, os = os })
end

local function leerCrudo(f)
  local s = tostring(f)
  local ped = GetPlayerPed(s)
  if not ped or ped == 0 then return nil end
  local c = GetEntityCoords(ped)
  local v = GetVehiclePedIsIn(ped, false)
  local en = v and v ~= 0 and v or nil
  local de = en or ped
  return { x = c.x, y = c.y, z = c.z, rumbo = GetEntityHeading(de), vel = GetEntitySpeed(de), vehiculo = en and (GetVehicleType(en) or "automobile") or nil, inst = GetPlayerRoutingBucket(s) }
end

local function leer(f, j)
  local ok, crudo = pcall(leerCrudo, f)
  return Huddle.mapa.punto(f, ok and crudo or nil, j.staff == true)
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
      olvidarPaso()
      m.dicho = nil
    elseif not antes then
      contarEstado()
    end
    return false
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
  m.lectura, m.tick, m.lentos = nil, nil, {}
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

local function cerrarHora(ahora)
  local hora = os.time() // 3600
  if m.hora == hora then return end
  if m.hora then
    for _, c in ipairs(Huddle.mapa.cerrarPaso(m.paso)) do enviar({ t = "paso", c = c }) end
  end
  olvidarPaso()
  m.hora = hora
end

local function empezar(ahora, cuantos)
  local cada = Huddle.mapa.cadencia(m.cada, cuantos)
  local ve = m.una or (m.cada > 0 and ahora - m.ultimo >= cada)
  local pisa = ahora - m.muestra >= MUESTRA_MS
  if not ve and not pisa then return false end
  local lista = {}
  for f in pairs(Huddle.estado.jugadores) do lista[#lista + 1] = f end
  if ve then
    m.ultimo = ahora
    m.una = false
  end
  if pisa then m.muestra = ahora end
  m.lectura = { ve = ve, pisa = pisa, cada = m.cada > 0 and cada or 0, lista = lista, i = 1, puntos = {} }
  return true
end

local function avanzar()
  local l = m.lectura
  local fin = math.min(l.i + POR_TICK - 1, #l.lista)
  for k = l.i, fin do
    local f = l.lista[k]
    local j = Huddle.estado.jugadores[f]
    if j then
      local p = leer(f, j)
      if #l.puntos < 2048 then l.puntos[#l.puntos + 1] = p end
      if l.pisa then Huddle.mapa.pisar(m.paso, j.licencia, p) end
    end
  end
  l.i = fin + 1
  if l.i <= #l.lista then return end
  m.lectura, m.tick = nil, nil
  if l.ve and enlazado() then TriggerEvent("huddle:enlace:binario", Huddle.mapa.trama(l.puntos, l.cada, false)) end
end

local function seguidos(ahora)
  if m.sc == 0 or m.cada == 0 or next(m.sigue) == nil or ahora - m.ultimoSeguido < m.sc then return end
  m.ultimoSeguido = ahora
  local puntos = {}
  for f in pairs(m.sigue) do
    local j = Huddle.estado.jugadores[f]
    if j then puntos[#puntos + 1] = leer(f, j) end
  end
  if #puntos > 0 then TriggerEvent("huddle:enlace:binario", Huddle.mapa.trama(puntos, m.sc, true)) end
end

function Huddle.mapa.activo()
  return m.permiso and enlazado() and encendido() and conOneSync()
end

local function vuelta()
  contarEstado()
  if not Huddle.mapa.activo() then
    if m.hora and m.hora ~= os.time() // 3600 then olvidarPaso() end
    return 1000
  end
  local ahora = GetGameTimer()
  cerrarHora(ahora)
  if m.lectura and vaMal(ahora) then
    frenar(ahora)
    return 1000
  end
  if ahora < m.frenoHasta then return 1000 end
  if not m.lectura then
    local n = 0
    for _ in pairs(Huddle.estado.jugadores) do n = n + 1 end
    seguidos(ahora)
    if not empezar(ahora, n) then return m.cada > 0 and 200 or 1000 end
  end
  m.tick = ahora
  avanzar()
  return m.lectura and 0 or 200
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
    Wait(vuelta())
  end
end)
