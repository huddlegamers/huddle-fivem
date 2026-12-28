Huddle = Huddle or {}
Huddle.apelaciones = {}

local ESPERA_MS = 4000
local TARJETA_MS = 600000
local PASO_MS = 250
local ERRORES = { pendiente = true, ya = true, pronto = true, espera = true, equipo = true }

local function esCodigo(valor)
  return type(valor) == "string" and #valor == 9 and valor:match("^[A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9]%-[A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9]$") ~= nil
end

local function esFecha(valor)
  return type(valor) == "string" and #valor == 10 and valor:match("^%d%d%-%d%d%-%d%d%d%d$") ~= nil
end

function Huddle.apelaciones.clase(p)
  return p == 2 and "_cambiada" or p == 1 and "_ajena" or ""
end

function Huddle.apelaciones.nueva(d)
  local T = d.T
  local esperas, n = {}, 0
  local o = {}

  local function pedir(e, h)
    if not d.enlazado() then return { e = "sin_enlace" } end
    n = n + 1
    local q = Huddle.sha256(table.concat({ d.servidor, e.i, GetGameTimer(), n, math.random(1, 2147483647) }, ":")):sub(1, 16)
    esperas[q] = {}
    d.enviar({ t = "apela", q = q, s = e.i, i = h.i })
    local limite = GetGameTimer() + ESPERA_MS
    while esperas[q] and not esperas[q].r and GetGameTimer() < limite do Wait(50) end
    local r = esperas[q] and esperas[q].r or { e = "sin_enlace" }
    esperas[q] = nil
    return r
  end

  function o.recibir(m)
    if m.t ~= "apelo" then return false end
    local x = type(m.q) == "string" and esperas[m.q]
    if not x then return true end
    local minutos = math.tointeger(m.m)
    if esCodigo(m.c) and minutos and minutos >= 1 and minutos <= 30 then
      x.r = { c = m.c, m = minutos, p = (m.p == 1 or m.p == 2) and m.p or nil, a = m.a == 1 or nil }
    else
      x.r = { e = ERRORES[m.e] and m.e or "sin_enlace", d = esFecha(m.d) and m.d or nil }
    end
    return true
  end

  function o.caido()
    for _, x in pairs(esperas) do x.r = x.r or { e = "sin_enlace" } end
  end

  function o.partes(e, r)
    local p = { d.texto(e) }
    if esFecha(e.a) then p[#p + 1] = T("ape_mantenida", { fecha = e.a }) end
    if r.c then
      p[#p + 1] = T("ape_codigo" .. Huddle.apelaciones.clase(r.p), { codigo = r.c, min = r.m })
    elseif r.e == "pronto" and r.d then
      p[#p + 1] = T("ape_pronto", { fecha = r.d })
    elseif r.e ~= "ya" and r.e ~= "pronto" then
      p[#p + 1] = T("ape_" .. (r.e or "sin_enlace"))
    end
    return p
  end

  function o.rechazar(f, e, h, deferrals)
    local r = h and pedir(e, h) or { e = "equipo" }
    if not d.presente(f) then return end
    local partes = o.partes(e, r)
    local cierre = table.concat(partes, " ") .. (r.a and " " .. T("ape_otra") or "")
    if r.c then
      local cerrada = false
      Wait(0)
      deferrals.presentCard(Huddle.tarjetas.apelar(partes, r, T), function() cerrada = true end)
      local limite = GetGameTimer() + TARJETA_MS
      while not cerrada and GetGameTimer() < limite do
        Wait(PASO_MS)
        if not d.presente(f) then return end
        if not d.sigue(e.i) then
          cierre = T("ape_levantada")
          break
        end
      end
    end
    Wait(0)
    deferrals.done(cierre)
  end

  return o
end
