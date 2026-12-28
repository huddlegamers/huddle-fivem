Huddle = Huddle or {}
Huddle.relevo = { clave = "huddle:relevo", vidaS = 300, sitioS = 180, cierreMs = 15000, cargaMs = 120000 }

local COLA_MAXIMA = 512
local GENTE_MAXIMA = 2048

local function entero(v, minimo, maximo)
  local n = math.tointeger(tonumber(v))
  return n and n >= minimo and n <= maximo and n or nil
end

local function licencia(v)
  return type(v) == "string" and #v == 48 and v:match("^license:%x+$") and v:lower() == v and v or nil
end

local function texto(v, maximo)
  return type(v) == "string" and #v <= maximo and v or nil
end

local function lista(v)
  return type(v) == "table" and v or {}
end

function Huddle.relevo.componer(estado, enCola, ahoraS, ahoraMs)
  local r = { v = 1, en = ahoraS, c = enCola, z = {}, a = {}, s = {}, t = {}, m = estado.movimientos }
  for f, j in pairs(estado.jugadores) do
    if j.desde then r.s[#r.s + 1] = { f = f, l = j.licencia, d = j.desde } end
    if estado.congelados[f] then r.z[#r.z + 1] = { f = f, l = j.licencia } end
    for id, a in pairs(estado.abiertos[f] or {}) do
      r.a[#r.a + 1] = { f = f, l = j.licencia, i = id, x = a }
    end
  end
  for f, j in pairs(estado.temporales) do
    local desde = estado.enCamino[f]
    if desde and ahoraMs - desde <= Huddle.relevo.cargaMs then
      r.t[#r.t + 1] = { f = f, l = j.licencia, u = j.usuario, s = j.staff == true, k = (j.sabeMapa or 0) > 0, ka = (j.sabeMapa or 0) & 2 > 0 or nil, ki = (j.sabeMapa or 0) & 4 > 0 or nil, d = j.debil == true }
    end
  end
  return r
end

function Huddle.relevo.leer(crudo, ahoraS)
  if type(crudo) ~= "string" or crudo == "" then return nil end
  local ok, d = pcall(json.decode, crudo)
  if not ok or type(d) ~= "table" or d.v ~= 1 then return nil end
  local en = entero(d.en, 0, 1 << 40)
  if not en or ahoraS < en or ahoraS - en > Huddle.relevo.vidaS then return nil end
  local r = { en = en, sitios = {}, total = 0, jugadores = {}, temporales = {}, movimientos = {} }
  for i, x in ipairs(lista(d.c)) do
    if i > COLA_MAXIMA then break end
    if licencia(x) and not r.sitios[x] then
      r.total = r.total + 1
      r.sitios[x] = r.total
    end
  end
  local function de(x)
    local f = type(x) == "table" and entero(x.f, 1, 1 << 31)
    local l = f and licencia(x.l)
    if not l then return nil end
    r.jugadores[f] = r.jugadores[f] or { l = l, avisos = {} }
    return r.jugadores[f].l == l and r.jugadores[f] or nil
  end
  for i, x in ipairs(lista(d.s)) do
    if i > GENTE_MAXIMA then break end
    local j = de(x)
    if j then j.desde = entero(x.d, 0, ahoraS) end
  end
  for i, x in ipairs(lista(d.z)) do
    if i > GENTE_MAXIMA then break end
    local j = de(x)
    if j then j.congelado = true end
  end
  for i, x in ipairs(lista(d.a)) do
    if i > GENTE_MAXIMA then break end
    local j = de(x)
    local a = j and lista(x.x)
    if a and texto(x.i, 16) and x.i:match("^%x+$") and texto(a.titulo, 200) and texto(a.texto, 2000) and texto(a.pista, 200) and #j.avisos < 4 then
      j.avisos[#j.avisos + 1] = { id = x.i, titulo = a.titulo, texto = a.texto, pista = a.pista }
    end
  end
  for i, x in ipairs(lista(d.t)) do
    if i > GENTE_MAXIMA then break end
    local f = type(x) == "table" and entero(x.f, 1, 1 << 31)
    if f and licencia(x.l) then
      r.temporales[f] = { usuario = texto(x.u, 64), licencia = x.l, staff = x.s == true, sabeMapa = (x.k == true and 1 or 0) + (x.ka == true and 2 or 0) + (x.ki == true and 4 or 0), debil = x.d == true or nil }
    end
  end
  for i, x in ipairs(lista(d.m)) do
    if i > 128 then break end
    if type(x) == "table" and (x.t == "e" or x.t == "s") then r.movimientos[#r.movimientos + 1] = { t = x.t, u = texto(x.u, 64) } end
  end
  return r
end
