Huddle = Huddle or {}
Huddle.ordenes = {}

local TIPOS = { ping = true, estado = true, mensaje = true, avisar = true, expulsar = true, revivir = true, congelar = true, descongelar = true, suspender = true, suspender_siempre = true, acortar = true, levantar = true, recursos = true, arrancar = true, parar = true, reiniciar = true, buscar_recursos = true, responder = true, anunciar = true, medir = true }
local CADUCA_MS = 30000
local VISTA_MS = 120000
local DATOS_MAXIMOS = 4096

Huddle.ordenes.TIPOS = TIPOS

local function numero(valor)
  if type(valor) ~= "number" or valor ~= valor or valor < 0 or valor > 1e15 then return nil end
  return string.format("%.0f", valor)
end

local function presente(valor)
  return valor ~= nil and type(valor) ~= "userdata"
end

function Huddle.ordenes.texto(servidor, o)
  if type(o) ~= "table" or type(o.id) ~= "string" or #o.id ~= 16 or not o.id:match("^%x+$") then return nil end
  if type(o.tipo) ~= "string" or #o.tipo > 32 or not o.tipo:match("^[a-z_]+$") then return nil end
  local e, c = numero(o.e), numero(o.c)
  if not e or not c or type(o.d) ~= "string" or #o.d > DATOS_MAXIMOS then return nil end
  local f, hl = "", ""
  if presente(o.f) then
    local n = math.tointeger(o.f)
    if not n or n < 1 or n > 65535 then return nil end
    f = tostring(n)
  end
  if presente(o.hl) then
    if type(o.hl) ~= "string" or #o.hl ~= 8 or not o.hl:match("^%x+$") then return nil end
    hl = o.hl
  end
  if (f == "") ~= (hl == "") then return nil end
  return table.concat({ "hgfx-orden-1", servidor, o.id, o.tipo, f, hl, e, c, o.d }, "\n")
end

function Huddle.ordenes.comprobar(servidor, huellaClave, o, ahoraMs, vistas, licenciaDe)
  for id, hasta in pairs(vistas) do
    if hasta < ahoraMs then vistas[id] = nil end
  end
  local texto = Huddle.ordenes.texto(servidor, o)
  if not texto or type(o.firma) ~= "string" or not Huddle.igualesSeguro(Huddle.hmac(huellaClave, texto), o.firma) then return "rechazada", "firma" end
  if vistas[o.id] then return "rechazada", "repetida" end
  vistas[o.id] = ahoraMs + VISTA_MS
  if not TIPOS[o.tipo] then return "rechazada", "tipo" end
  if o.c - o.e > CADUCA_MS or ahoraMs > o.c or o.e > ahoraMs + CADUCA_MS then return "caducada", nil end
  if presente(o.f) then
    local licencia = licenciaDe(math.tointeger(o.f))
    if type(licencia) ~= "string" or Huddle.sha256(licencia):sub(1, 8) ~= o.hl then return "objetivo_cambiado", nil end
  end
  return "valida", nil
end
