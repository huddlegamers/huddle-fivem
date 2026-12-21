Huddle = Huddle or {}
Huddle.tarjetas = {}

local function tarjeta(cuerpo, acciones)
  local t = {
    ["type"] = "AdaptiveCard",
    ["$schema"] = "http://adaptivecards.io/schemas/adaptive-card.json",
    version = "1.3",
    body = cuerpo
  }
  if acciones and #acciones > 0 then t.actions = acciones end
  return t
end

local function texto(valor, extra)
  local t = { ["type"] = "TextBlock", text = valor, wrap = true }
  if extra then
    for k, v in pairs(extra) do t[k] = v end
  end
  return t
end

function Huddle.tarjetas.codigo(d, T, comunidad)
  local minutos = math.max(1, math.ceil((d.caducaMs or 600000) / 60000))
  local cuerpo = {
    texto(T("codigo_titulo"), { size = "Large", weight = "Bolder" }),
    texto(T("codigo_pasos", { comunidad = comunidad }), { spacing = "Medium" }),
    texto(d.codigo, { size = "ExtraLarge", weight = "Bolder", fontType = "Monospace", horizontalAlignment = "Center", spacing = "Large" }),
    texto(T("codigo_caduca", { min = minutos }), { isSubtle = true, spacing = "Medium" })
  }
  local acciones = { { ["type"] = "Action.Submit", title = T("codigo_comprobar"), data = { accion = "comprobar" } } }
  if d.opcional then
    cuerpo[#cuerpo + 1] = texto(T("codigo_opcional"), { isSubtle = true })
    acciones[#acciones + 1] = { ["type"] = "Action.Submit", title = T("codigo_saltar"), data = { accion = "saltar" } }
  end
  return tarjeta(cuerpo, acciones)
end

function Huddle.tarjetas.cola(puesto, total, prioridad, T)
  local cuerpo = {
    texto(T("cola_titulo"), { size = "Large", weight = "Bolder" }),
    texto(T("cola_puesto", { puesto = puesto, total = total }), { size = "ExtraLarge", weight = "Bolder", horizontalAlignment = "Center", spacing = "Large" }),
    texto(T("cola_espera"), { spacing = "Medium" })
  }
  if prioridad then cuerpo[#cuerpo + 1] = texto(T("cola_prioridad"), { isSubtle = true }) end
  return tarjeta(cuerpo)
end

function Huddle.tarjetas.aviso(titulo, cuerpo, boton)
  return tarjeta({ texto(titulo, { size = "Large", weight = "Bolder" }), texto(cuerpo, { spacing = "Medium" }) }, { { ["type"] = "Action.Submit", title = boton, data = { accion = "entendido" } } })
end
