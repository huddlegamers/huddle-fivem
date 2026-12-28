Huddle = Huddle or {}
Huddle.sanciones = {}

local HUELLAS_MAXIMAS = 64
local TOKENS_BLOQUEAN = 2
local PERSONAS_EQUIPO = 3
local HUELLAS_PERSONA = 24

local function entero(valor)
  if type(valor) ~= "number" or valor ~= valor or valor < 0 or valor > 1e15 then return nil end
  return string.format("%.0f", valor)
end

function Huddle.sanciones.esId(valor)
  return type(valor) == "string" and #valor == 8 and valor:match("^S%-[A-Z0-9]+$") ~= nil
end

function Huddle.sanciones.salCorta(sal)
  return Huddle.sha256(sal):sub(1, 16)
end

function Huddle.sanciones.texto(servidor, sal, e)
  if type(e) ~= "table" or not Huddle.sanciones.esId(e.i) or type(e.z) ~= "string" or #e.z > 32 or type(e.m) ~= "string" or #e.m > 1300 or type(e.h) ~= "table" then return nil end
  local fin = entero(e.f)
  if not fin or #e.h > HUELLAS_MAXIMAS then return nil end
  for _, h in ipairs(e.h) do
    if type(h) ~= "string" or #h ~= 33 or not h:match("^[ik]%x+$") then return nil end
  end
  local partes = { "hgfx-sancion-1", servidor, sal, e.i, fin, e.z, e.m, table.concat(e.h, ",") }
  if e.c == 1 then partes[#partes + 1] = "compartida" elseif e.c ~= nil then return nil end
  if type(e.a) == "string" and #e.a <= 32 then partes[#partes + 1] = "mantenida " .. e.a elseif e.a ~= nil then return nil end
  return table.concat(partes, "\n")
end

function Huddle.sanciones.verificar(servidor, sal, ko, e)
  local texto = Huddle.sanciones.texto(servidor, sal, e)
  return texto ~= nil and type(e.x) == "string" and Huddle.igualesSeguro(Huddle.hmac(ko, texto), e.x)
end

local function firmasDe(entradas)
  local r = {}
  for i, e in ipairs(entradas) do
    if type(e) ~= "table" or type(e.x) ~= "string" then return nil end
    r[i] = e.x
  end
  return table.concat(r, ",")
end

function Huddle.sanciones.sobreValido(servidor, sal, ko, tipo, m, a, b)
  if type(m.e) ~= "table" or type(m.firma) ~= "string" then return false end
  local v, x, y, firmas = entero(m.v), entero(a), entero(b), firmasDe(m.e)
  if not v or not x or not y or not firmas then return false end
  local quitadas = {}
  for i, id in ipairs(type(m.q) == "table" and m.q or {}) do
    if not Huddle.sanciones.esId(id) then return false end
    quitadas[i] = id
  end
  local texto = table.concat({ "hgfx-sanciones-1", servidor, sal, tipo, v, x, y, table.concat(quitadas, ","), firmas }, "\n")
  return Huddle.igualesSeguro(Huddle.hmac(ko, texto), m.firma)
end

function Huddle.sanciones.nueva()
  return { porId = {}, ids = {}, tok = {}, total = 0 }
end

local function tablaDe(ix, h)
  return h:sub(1, 1) == "k" and ix.tok or ix.ids
end

function Huddle.sanciones.quitar(ix, id)
  local e = ix.porId[id]
  if not e then return end
  for _, h in ipairs(e.h) do
    local t, clave = tablaDe(ix, h), h:sub(2)
    if t[clave] then
      t[clave][id] = nil
      if next(t[clave]) == nil then t[clave] = nil end
    end
  end
  ix.porId[id] = nil
  ix.total = ix.total - 1
end

function Huddle.sanciones.poner(ix, e)
  Huddle.sanciones.quitar(ix, e.i)
  for _, h in ipairs(e.h) do
    local t, clave = tablaDe(ix, h), h:sub(2)
    t[clave] = t[clave] or {}
    t[clave][e.i] = true
  end
  ix.porId[e.i] = e
  ix.total = ix.total + 1
end

function Huddle.sanciones.vigente(e, ahoraMs)
  return e.f == 0 or e.f > ahoraMs
end

function Huddle.sanciones.masDura(a, b)
  if not a then return b end
  if a.f == 0 then return a end
  if b.f == 0 or b.f > a.f then return b end
  return a
end

function Huddle.sanciones.buscar(ix, i, k, ahoraMs)
  local r = { identidad = nil, equipo = {}, posible = {} }
  for _, x in ipairs(i) do
    for id in pairs(ix.ids[x.h] or {}) do
      local e = ix.porId[id]
      if e and Huddle.sanciones.vigente(e, ahoraMs) then r.identidad = Huddle.sanciones.masDura(r.identidad, e) end
    end
  end
  if r.identidad then return r end
  local cuenta, orden = {}, {}
  for _, h in ipairs(k) do
    for id in pairs(ix.tok[h] or {}) do
      local e = ix.porId[id]
      if e and Huddle.sanciones.vigente(e, ahoraMs) then
        if not cuenta[id] then orden[#orden + 1] = id end
        cuenta[id] = (cuenta[id] or 0) + 1
      end
    end
  end
  table.sort(orden)
  for _, id in ipairs(orden) do
    local lista = cuenta[id] >= TOKENS_BLOQUEAN and r.equipo or r.posible
    lista[#lista + 1] = ix.porId[id]
  end
  return r
end

function Huddle.sanciones.anotarPersona(personas, i)
  local suyas, hay = {}, false
  for _, x in ipairs(i) do
    if x.t ~= "huddle" then
      suyas[x.h] = true
      hay = true
    end
  end
  if not hay then return personas, false end
  local otras, junta, tiene, grupos, previas = {}, {}, {}, 0, 0
  for _, p in ipairs(personas) do
    local coincide = false
    for _, h in ipairs(p) do coincide = coincide or suyas[h] == true end
    if coincide then
      grupos = grupos + 1
      previas = #p
      for _, h in ipairs(p) do
        if not tiene[h] then
          tiene[h] = true
          junta[#junta + 1] = h
        end
      end
    else
      otras[#otras + 1] = p
    end
  end
  for _, x in ipairs(i) do
    if x.t ~= "huddle" and not tiene[x.h] and #junta < HUELLAS_PERSONA then
      tiene[x.h] = true
      junta[#junta + 1] = x.h
    end
  end
  otras[#otras + 1] = junta
  return otras, grupos ~= 1 or #junta ~= previas
end

function Huddle.sanciones.esCompartida(personas)
  return #personas > PERSONAS_EQUIPO
end

function Huddle.sanciones.nuevas(e, i, k)
  local tiene = {}
  for _, h in ipairs(e.h) do tiene[h] = true end
  local hueco = HUELLAS_MAXIMAS - #e.h
  local ni, nk, comunes = {}, {}, {}
  for _, x in ipairs(i) do
    if tiene["i" .. x.h] then comunes[#comunes + 1] = x elseif hueco > 0 then
      ni[#ni + 1] = x
      hueco = hueco - 1
    end
  end
  local comunesK = {}
  for _, h in ipairs(k) do
    if tiene["k" .. h] then comunesK[#comunesK + 1] = h elseif hueco > 0 then
      nk[#nk + 1] = h
      hueco = hueco - 1
    end
  end
  if #ni + #nk == 0 then return nil end
  for _, x in ipairs(comunes) do ni[#ni + 1] = x end
  for _, h in ipairs(comunesK) do nk[#nk + 1] = h end
  return ni, nk
end

function Huddle.sanciones.huellasDe(sal, ids, tokens)
  local i, k, vistos = {}, {}, {}
  for _, valor in ipairs(type(ids) == "table" and ids or {}) do
    local tipo = type(valor) == "string" and #valor <= 128 and valor:match("^(%w+):.+$")
    if tipo and Huddle.staff.TIPOS_JUEGO[tipo] and #i < 24 then i[#i + 1] = { t = tipo, h = Huddle.staff.huella(sal, tipo, valor) } end
  end
  for _, valor in ipairs(type(tokens) == "table" and tokens or {}) do
    if type(valor) == "string" and valor ~= "" and #valor <= 256 and #k < 24 then
      local h = Huddle.staff.huella(sal, "token", valor)
      if not vistos[h] then
        vistos[h] = true
        k[#k + 1] = h
      end
    end
  end
  return i, k
end
