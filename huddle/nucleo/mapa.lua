Huddle = Huddle or {}
Huddle.mapa = {}

local ALFABETO = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local LETRA = {}
for i = 1, 64 do LETRA[i - 1] = ALFABETO:sub(i, i) end

local TIPOS = { automobile = 1, trailer = 1, train = 1, bike = 2, heli = 3, plane = 3, boat = 4, submarine = 4 }
local STAFF = 8
local SIN_POSICION = 16
local CELDA = 25
local LIMITE_CELDA = 640
local HONDO = -60
local PERSONAS_CELDA = 3
local PERSONAS_HORA = 10
local CELDAS_HORA = 20000
local CELDAS_MENSAJE = 8000

Huddle.mapa.PERSONAS_HORA = PERSONAS_HORA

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

function Huddle.mapa.pasoNuevo()
  return { personas = {}, cuantas = 0, celdas = {}, total = 0 }
end

function Huddle.mapa.pisar(paso, persona, p)
  if type(persona) ~= "string" then return end
  if not paso.personas[persona] then
    paso.cuantas = paso.cuantas + 1
    paso.personas[persona] = paso.cuantas
  end
  if p.sin or p.inst ~= 0 or p.tipo == 3 or p.tipo == 4 or p.z < HONDO then return end
  local cx, cy = p.x // CELDA, p.y // CELDA
  if math.abs(cx) > LIMITE_CELDA or math.abs(cy) > LIMITE_CELDA then return end
  local k = (cx + 1024) * 4096 + cy + 1024
  local c = paso.celdas[k]
  if c == true then return end
  local quien = paso.personas[persona]
  if not c then
    if paso.total >= CELDAS_HORA then return end
    paso.total = paso.total + 1
    paso.celdas[k] = { quien }
    return
  end
  for _, otro in ipairs(c) do
    if otro == quien then return end
  end
  if #c + 1 >= PERSONAS_CELDA then paso.celdas[k] = true else c[#c + 1] = quien end
end

function Huddle.mapa.cerrarPaso(paso)
  local mensajes = {}
  if paso.cuantas < PERSONAS_HORA then return mensajes end
  local claves = {}
  for k, c in pairs(paso.celdas) do
    if c == true then claves[#claves + 1] = k end
  end
  table.sort(claves)
  for i = 1, #claves, CELDAS_MENSAJE do
    local r = {}
    for j = i, math.min(i + CELDAS_MENSAJE - 1, #claves) do r[#r + 1] = string.pack("<i2i2", claves[j] // 4096 - 1024, claves[j] % 4096 - 1024) end
    mensajes[#mensajes + 1] = Huddle.mapa.base64(table.concat(r))
  end
  return mensajes
end
