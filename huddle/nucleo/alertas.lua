Huddle = Huddle or {}
Huddle.alertas = {}

local ZONAS = 40
local REGLAS = 16
local JUGADORES = 10
local ESPERA_MS = 60000
local HONDO = -60
local AIRE_KMH = 10
local DIA_MIN = 1440
local POR_DENTRO = 3
local TIPOS = { gente = true, entra = true, vel = true, aire = true }

Huddle.alertas.CADA_MS = 2000
Huddle.alertas.TRABAJO = 2000

local function entero(v, minimo, maximo)
  local n = type(v) == "number" and math.tointeger(v) or nil
  return n and n >= minimo and n <= maximo and n or nil
end

local function misma(q, r)
  return q.t == r.t and q.n == r.n and q.de == r.de and q.a == r.a
end

local function parecido(y, z)
  if y.x0 ~= z.x0 or y.y0 ~= z.y0 or y.x1 ~= z.x1 or y.y1 ~= z.y1 then return nil end
  local n = 0
  for _, r in ipairs(z.reglas) do
    for _, q in ipairs(y.reglas) do
      if misma(q, r) then n = n + 1 end
    end
  end
  return n
end

local function heredar(a, previa)
  if not previa then return end
  for i, z in pairs(a.zonas) do
    local mejor, puntos = nil, -1
    for j, y in pairs(previa.zonas) do
      local n = parecido(y, z)
      if n and (n > puntos or (n == puntos and j == i)) then mejor, puntos = y, n end
    end
    if mejor then
      z.dentro, z.ultima = mejor.dentro, mejor.ultima
      for _, r in ipairs(z.reglas) do
        for _, q in ipairs(mejor.reglas) do
          if misma(q, r) then r.antes, r.espera = q.antes, q.espera end
        end
      end
    end
  end
end

function Huddle.alertas.nueva(t, previa)
  if type(t.z) ~= "table" or type(t.r) ~= "table" then return nil end
  local a = { v = entero(t.v, 0, math.maxinteger), o = entero(t.o, -DIA_MIN, DIA_MIN) or 0, zonas = {} }
  if not a.v then return nil end
  local cuantas = 0
  for i = 1, math.min(#t.r, REGLAS) do
    local r = t.r[i]
    local de = type(r) == "table" and TIPOS[r.t] and entero(r.z, 1, ZONAS)
    local z = de and t.z[de]
    local x, y, w, h = nil, nil, nil, nil
    if type(z) == "table" then x, y, w, h = tonumber(z[1]), tonumber(z[2]), tonumber(z[3]), tonumber(z[4]) end
    local n = de and entero(r.n, 1, 2000)
    if x and y and w and h and (n or (r.t ~= "gente" and r.t ~= "vel")) then
      if not a.zonas[de] then a.zonas[de] = { x0 = x, y0 = y, x1 = x + w, y1 = y + h, dentro = nil, ultima = nil, turno = 0, reglas = {} } end
      local reglas = a.zonas[de].reglas
      reglas[#reglas + 1] = { i = i, t = r.t, n = n, de = entero(r.de, 0, DIA_MIN - 1), a = entero(r.a, 0, DIA_MIN - 1), antes = {}, espera = {} }
      cuantas = cuantas + 1
    end
  end
  if cuantas == 0 then return nil end
  heredar(a, previa)
  return a
end

function Huddle.alertas.enHora(de, a, minuto)
  if not de or not a then return true end
  if de < a then return minuto >= de and minuto < a end
  return minuto >= de or minuto < a
end

local function cumple(r, p)
  if r.t == "gente" then return true end
  if r.t == "vel" then return p.tipo ~= 0 and p.vel * 2 > r.n end
  return p.tipo == 3 and p.vel * 2 >= AIRE_KMH
end

local function empezarRegla(e, z, r)
  local modo = "nada"
  if r.t ~= "entra" then
    modo = "juntar"
  elseif z.dentro and Huddle.alertas.enHora(r.de, r.a, e.minuto) then
    modo = "entran"
  end
  e.paso = { modo = modo, f = nil, si = {}, n = 0, espera = {} }
end

local function acabarRegla(r, p)
  if p.modo == "nada" then return end
  if p.modo == "entran" then
    for f in pairs(p.espera) do r.espera[f] = true end
    return
  end
  if r.t == "gente" then
    if p.n <= r.n then
      r.antes, r.espera = {}, {}
      return
    end
    if next(r.antes) == nil or next(r.espera) ~= nil then r.espera = p.si end
    r.antes = p.si
    return
  end
  r.antes, r.espera = p.si, p.espera
end

local function mirarRegla(e, z, r, quedan)
  local p = e.paso
  if p.modo == "nada" then return 1, true end
  local gasto = 0
  local f, x = p.f, nil
  while gasto < quedan do
    f, x = next(e.dentro, f)
    if f == nil then return gasto, true end
    gasto = gasto + POR_DENTRO
    if p.modo == "entran" then
      if not z.dentro[f] then p.espera[f] = true end
    elseif cumple(r, x) then
      p.si[f] = true
      p.n = p.n + 1
      if r.t ~= "gente" and (r.espera[f] or not r.antes[f]) then p.espera[f] = true end
    end
  end
  p.f = f
  return gasto, false
end

local function salir(a, r)
  local quienes, n = {}, 0
  for f in pairs(r.espera) do
    n = n + 1
    local k = math.min(#quienes, JUGADORES)
    if k < JUGADORES or f < quienes[k] then
      if k == JUGADORES then quienes[k] = nil else k = k + 1 end
      while k > 1 and quienes[k - 1] > f do
        quienes[k] = quienes[k - 1]
        k = k - 1
      end
      quienes[k] = f
    end
  end
  r.espera = {}
  return { v = a.v, r = r.i, n = n, j = quienes }
end

local function cerrarZona(e, z)
  z.dentro = e.dentro
  if z.ultima and e.ahora - z.ultima < ESPERA_MS then return nil end
  for k = 1, #z.reglas do
    local i = (z.turno + k - 1) % #z.reglas + 1
    if next(z.reglas[i].espera) ~= nil then
      z.turno, z.ultima = i, e.ahora
      return salir(e.a, z.reglas[i])
    end
  end
  return nil
end

function Huddle.alertas.empezar(a, puntos, ahora, minutoUtc)
  return { a = a, puntos = puntos, ahora = ahora, minuto = (minutoUtc + a.o) % DIA_MIN, zona = 1, i = 1, regla = 0, dentro = {}, paso = nil }
end

function Huddle.alertas.seguir(e, trabajo)
  while e.zona <= ZONAS do
    local z = e.a.zonas[e.zona]
    if not z then
      e.zona = e.zona + 1
    elseif e.regla == 0 then
      local puntos, total = e.puntos, #e.puntos
      while e.i <= total and trabajo > 0 do
        local p = puntos[e.i]
        e.i, trabajo = e.i + 1, trabajo - 1
        if p.x >= z.x0 and p.x <= z.x1 and p.y >= z.y0 and p.y <= z.y1 and not p.sin and p.inst == 0 and p.z >= HONDO then
          e.dentro[p.f] = p
          trabajo = trabajo - POR_DENTRO
        end
      end
      if e.i <= total then return nil, false end
      e.regla = 1
      empezarRegla(e, z, z.reglas[1])
    else
      if trabajo <= 0 then return nil, false end
      local r = z.reglas[e.regla]
      local gasto, hecha = mirarRegla(e, z, r, trabajo)
      trabajo = trabajo - gasto
      if hecha then
        acabarRegla(r, e.paso)
        e.regla = e.regla + 1
        if e.regla <= #z.reglas then
          empezarRegla(e, z, z.reglas[e.regla])
        else
          local alerta = cerrarZona(e, z)
          e.zona, e.i, e.regla, e.dentro, e.paso = e.zona + 1, 1, 0, {}, nil
          if alerta then return alerta, e.zona > ZONAS end
        end
      end
    end
  end
  return nil, true
end

function Huddle.alertas.evaluar(a, puntos, ahora, minutoUtc)
  local e, r, hecho = Huddle.alertas.empezar(a, puntos, ahora, minutoUtc), {}, false
  while not hecho do
    local alerta
    alerta, hecho = Huddle.alertas.seguir(e, Huddle.alertas.TRABAJO)
    if alerta then r[#r + 1] = alerta end
  end
  return r
end
