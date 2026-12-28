Huddle = Huddle or {}
Huddle.staff = {}

local TIPOS = { "license", "license2", "discord", "fivem", "steam", "huddle" }
local TOKENS_MAXIMOS = 6
local SEMANA = 604800
local DIA = 86400
local PARTE = 400
local UMBRAL_PING = 30
local LARGO_NOMBRE = 48
local LARGO_TEXTO = 200

Huddle.staff.TIPOS = TIPOS
Huddle.staff.TIPOS_JUEGO = { license = true, license2 = true, discord = true, fivem = true, steam = true }

function Huddle.staff.semana(segundos)
  return ((segundos - 4 * DIA) // SEMANA) * SEMANA + 4 * DIA
end

function Huddle.staff.huella(sal, tipo, valor)
  return Huddle.sha256(sal .. tipo .. ":" .. valor):sub(1, 32)
end

local function sinCodigos(valor)
  if not valor:find("[%^~]") then return valor end
  local r, n = {}, 0
  for i = 1, #valor do
    local c = valor:sub(i, i)
    if c:find("%d") and r[n] == "^" then
      n = n - 1
    elseif c == "~" and n > 1 and r[n - 1] == "~" and r[n]:find("%a") then
      n = n - 2
    else
      n = n + 1
      r[n] = c
    end
  end
  return table.concat(r, "", 1, n)
end

function Huddle.staff.limpiar(valor, largo)
  if type(valor) ~= "string" then return "" end
  if not utf8.len(valor) then valor = valor:gsub("[\128-\255]", "") end
  valor = sinCodigos(valor):gsub("[%c]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  if utf8.len(valor) > largo then valor = valor:sub(1, utf8.offset(valor, largo + 1) - 1) end
  return valor
end

function Huddle.staff.nombre(valor)
  return Huddle.staff.limpiar(valor, LARGO_NOMBRE)
end

function Huddle.staff.texto(valor)
  return Huddle.staff.limpiar(valor, LARGO_TEXTO)
end

function Huddle.staff.esSal(valor)
  return type(valor) == "string" and #valor >= 40 and #valor <= 64 and valor:match("^[%w_%-]+$") ~= nil
end

function Huddle.staff.esRef(valor)
  return type(valor) == "string" and #valor == 8 and valor:match("^J%-[A-Z0-9]+$") ~= nil
end

function Huddle.staff.entrada(sal, f, leer, tokens, nombre)
  local i = {}
  local licencia = nil
  for _, tipo in ipairs(TIPOS) do
    local valor = leer(tipo)
    if type(valor) == "string" and valor ~= "" and #valor <= 128 then
      local h = Huddle.staff.huella(sal, tipo, valor)
      i[#i + 1] = { t = tipo, h = h }
      if tipo == "license" then licencia = h end
    end
  end
  local k = {}
  local vistos = {}
  for _, valor in ipairs(tokens) do
    if #k >= TOKENS_MAXIMOS then break end
    if type(valor) == "string" and valor ~= "" and #valor <= 256 then
      local h = Huddle.staff.huella(sal, "token", valor)
      if not vistos[h] then
        vistos[h] = true
        k[#k + 1] = h
      end
    end
  end
  if not licencia then return nil end
  local claro = leer("license")
  return { f = f, n = Huddle.staff.nombre(nombre), i = i, k = k, l = Huddle.sha256(claro):sub(1, 8) }, licencia
end

function Huddle.staff.cache(texto)
  if type(texto) ~= "string" then return nil end
  local r, s, n = texto:match("^(J%-[A-Z0-9]+)|(%d+)|(.*)$")
  if not r or not Huddle.staff.esRef(r) then return nil end
  return { r = r, s = tonumber(s), n = n }
end

function Huddle.staff.textoCache(r, semana, nombre)
  return r .. "|" .. tostring(semana) .. "|" .. (nombre or "")
end

function Huddle.staff.fila(f, j)
  return { f, j.n, j.p, j.s, j.hl, j.r or false, j.u or false, j.st == true, j.m or 0, j.cg == true }
end

local function cambia(a, b)
  if not a then return true end
  return a.n ~= b.n or a.r ~= b.r or a.u ~= b.u or a.st ~= b.st or a.m ~= b.m or a.cg ~= b.cg or math.abs((a.p or 0) - (b.p or 0)) > UMBRAL_PING
end

function Huddle.staff.paquetes(actuales, enviados, completa)
  local mensajes = {}
  local orden = {}
  for f in pairs(actuales) do orden[#orden + 1] = f end
  table.sort(orden)
  if completa then
    local partes = {}
    for _, f in ipairs(orden) do partes[#partes + 1] = Huddle.staff.fila(f, actuales[f]) end
    if #partes == 0 then mensajes[1] = { t = "paquete", c = true } end
    for i = 1, #partes, PARTE do
      local trozo = {}
      for k = i, math.min(i + PARTE - 1, #partes) do trozo[#trozo + 1] = partes[k] end
      mensajes[#mensajes + 1] = { t = "paquete", c = i == 1, j = trozo }
    end
    local nuevos = {}
    for f, j in pairs(actuales) do nuevos[f] = j end
    return mensajes, nuevos
  end
  local cambios = {}
  local salidas = {}
  for _, f in ipairs(orden) do
    if cambia(enviados[f], actuales[f]) then cambios[#cambios + 1] = Huddle.staff.fila(f, actuales[f]) end
  end
  for f in pairs(enviados) do
    if not actuales[f] then salidas[#salidas + 1] = f end
  end
  table.sort(salidas)
  local nuevos = {}
  for f, j in pairs(enviados) do
    if actuales[f] then nuevos[f] = j end
  end
  for _, fila in ipairs(cambios) do nuevos[fila[1]] = actuales[fila[1]] end
  if #cambios == 0 and #salidas == 0 then return mensajes, nuevos end
  for i = 1, math.max(#cambios, 1), PARTE do
    local trozo = {}
    for k = i, math.min(i + PARTE - 1, #cambios) do trozo[#trozo + 1] = cambios[k] end
    local m = { t = "paquete", c = false }
    if #trozo > 0 then m.j = trozo end
    if i == 1 and #salidas > 0 then m.x = salidas end
    mensajes[#mensajes + 1] = m
  end
  return mensajes, nuevos
end
