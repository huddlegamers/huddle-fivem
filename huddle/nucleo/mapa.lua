Huddle = Huddle or {}
Huddle.mapa = {}

local ALFABETO = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local LETRA = {}
for i = 1, 64 do LETRA[i - 1] = ALFABETO:sub(i, i) end

local TIPOS = { automobile = 1, trailer = 1, train = 1, bike = 2, heli = 3, plane = 3, boat = 4, submarine = 4 }
local STAFF = 8
local SIN_POSICION = 16

function Huddle.mapa.base64(datos)
  local r = {}
  local n = #datos
  for i = 1, n - 2, 3 do
    local a, b, c = datos:byte(i, i + 2)
    local v = a << 16 | b << 8 | c
    r[#r + 1] = LETRA[v >> 18] .. LETRA[v >> 12 & 63] .. LETRA[v >> 6 & 63] .. LETRA[v & 63]
  end
  local resto = n % 3
  if resto == 1 then
    local v = datos:byte(n) << 16
    r[#r + 1] = LETRA[v >> 18] .. LETRA[v >> 12 & 63] .. "=="
  elseif resto == 2 then
    local a, b = datos:byte(n - 1, n)
    local v = a << 16 | b << 8
    r[#r + 1] = LETRA[v >> 18] .. LETRA[v >> 12 & 63] .. LETRA[v >> 6 & 63] .. "="
  end
  return table.concat(r)
end

local function redondo(v)
  if type(v) ~= "number" or v ~= v then return nil end
  return math.floor(v + 0.5)
end

local function corto(v)
  return math.max(-32768, math.min(32767, v))
end

function Huddle.mapa.punto(f, crudo, staff)
  local x, y, z = redondo(crudo and crudo.x), redondo(crudo and crudo.y), redondo(crudo and crudo.z)
  local bits = staff and STAFF or 0
  if not x or not y or not z or (x == 0 and y == 0 and z == 0) then
    return { f = f, x = 0, y = 0, z = 0, rumbo = 0, vel = 0, estado = bits | SIN_POSICION, inst = 0, sin = true }
  end
  local rumbo = (360 - (redondo(crudo.rumbo) or 0)) % 360
  local vel = math.max(0, math.min(255, redondo((crudo.vel or 0) * 3.6 / 2) or 0))
  local tipo = crudo.vehiculo and (TIPOS[crudo.vehiculo] or 1) or 0
  return { f = f, x = corto(x), y = corto(y), z = corto(z), rumbo = redondo(rumbo / 2) % 180, vel = vel, estado = bits | tipo, inst = math.max(0, math.min(255, math.tointeger(crudo.inst) or 0)), tipo = tipo }
end

function Huddle.mapa.trama(puntos, cada, parcial)
  local r = { string.pack("<BBI2I2I2", 1, parcial and 1 or 0, #puntos, cada // 100, 0) }
  for _, p in ipairs(puntos) do r[#r + 1] = string.pack("<I2i2i2i2BBBB", p.f, p.x, p.y, p.z, p.rumbo, p.vel, p.estado, p.inst) end
  return Huddle.mapa.base64(table.concat(r))
end

function Huddle.mapa.cadencia(pedida, jugadores)
  local propia = jugadores > 1000 and 5000 or jugadores > 500 and 3000 or 2000
  return math.max(pedida, propia)
end

local CELDA_TRAFICO = 10
local LIMITE_TRAFICO = 1600
local ALTURA_TRAFICO = 2500
local SEPARACION = 6
local REGISTROS_TRAFICO = 20000
local REGISTROS_TROZO = 1500
local CIRCULA = { [1] = true, [3] = true, [4] = true, [5] = true }
local RUEDAS = { automobile = true, bike = true }
local VELOCIDAD_COCHE = 1.0
local VELOCIDAD_PEATON = 0.5

Huddle.mapa.REGISTROS_TRAFICO = REGISTROS_TRAFICO

function Huddle.mapa.traficoNuevo()
  return { n = {}, z = {}, coches = {}, peatones = {}, claves = {} }
end

function Huddle.mapa.sumarTrafico(trafico, x, y, z, coche)
  local cx, cy = redondo(x // CELDA_TRAFICO), redondo(y // CELDA_TRAFICO)
  if not cx or not cy or type(z) ~= "number" or z ~= z then return false end
  if math.abs(cx) > LIMITE_TRAFICO or math.abs(cy) > LIMITE_TRAFICO or math.abs(z) > ALTURA_TRAFICO then return false end
  if x == 0 and y == 0 and z == 0 then return false end
  local base = ((cx + 2048) * 4096 + cy + 2048) * 2
  for k = base, base + 1 do
    local n = trafico.n[k]
    if not n then
      if #trafico.claves >= REGISTROS_TRAFICO then return false end
      trafico.claves[#trafico.claves + 1] = k
      trafico.n[k], trafico.z[k], trafico.coches[k], trafico.peatones[k] = 1, z, coche and 1 or 0, coche and 0 or 1
      return true
    end
    if math.abs(trafico.z[k] / n - z) <= SEPARACION then
      trafico.n[k], trafico.z[k] = n + 1, trafico.z[k] + z
      local cuenta = coche and trafico.coches or trafico.peatones
      cuenta[k] = math.min(255, cuenta[k] + 1)
      return true
    end
  end
  return false
end

local function registro(trafico, k)
  local celda = k // 2
  return string.pack("<i2i2i2BB", celda // 4096 - 2048, celda % 4096 - 2048, redondo(trafico.z[k] / trafico.n[k]), trafico.coches[k], trafico.peatones[k])
end

function Huddle.mapa.trozoTrafico(trafico, desde, plano)
  local r = {}
  local hasta = desde + REGISTROS_TROZO - 1
  if desde == 1 then
    r[1] = string.pack("<BBI2I4", 2, 0, #trafico.claves, plano or 0)
    hasta = 2
  end
  hasta = math.min(hasta, #trafico.claves)
  for i = desde, hasta do r[#r + 1] = registro(trafico, trafico.claves[i]) end
  return Huddle.mapa.base64(table.concat(r)), hasta + 1
end

function Huddle.mapa.mirarVehiculo(e, ocupados)
  if ocupados[e] or not CIRCULA[GetEntityPopulationType(e)] then return nil end
  if GetEntitySpeed(e) < VELOCIDAD_COCHE or not RUEDAS[GetVehicleType(e)] then return nil end
  local conductor = GetPedInVehicleSeat(e, -1)
  if not conductor or conductor == 0 or IsPedAPlayer(conductor) or GetEntityRoutingBucket(e) ~= 0 then return nil end
  return GetEntityCoords(e)
end

function Huddle.mapa.mirarPeaton(e)
  if IsPedAPlayer(e) or not CIRCULA[GetEntityPopulationType(e)] or GetEntitySpeed(e) < VELOCIDAD_PEATON then return nil end
  local dentro = GetVehiclePedIsIn(e, false)
  if (dentro and dentro ~= 0) or GetEntityRoutingBucket(e) ~= 0 then return nil end
  return GetEntityCoords(e)
end
