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
  local numero = math.type(d.numero) == "integer" and d.numero >= 10 and d.numero <= 99 and d.numero or nil
  local cuerpo = numero and {
    texto(T("numero_titulo"), { size = "Large", weight = "Bolder" }),
    texto(T("numero_pasos"), { spacing = "Medium" }),
    texto(tostring(numero), { size = "ExtraLarge", weight = "Bolder", fontType = "Monospace", horizontalAlignment = "Center", spacing = "Large" }),
    texto(T("numero_nadie"), { spacing = "Medium" }),
    texto(T("numero_codigo"), { weight = "Bolder", spacing = "Large", separator = true }),
    texto(T("codigo_pasos", { comunidad = comunidad }), { isSubtle = true, spacing = "Small" }),
    texto(d.codigo, { weight = "Bolder", fontType = "Monospace", spacing = "Small" }),
    texto(T("codigo_caduca", { min = minutos }), { isSubtle = true, spacing = "Small" })
  } or {
    texto(T("codigo_titulo"), { size = "Large", weight = "Bolder" }),
    texto(T("codigo_pasos", { comunidad = comunidad }), { spacing = "Medium" }),
    texto(d.codigo, { size = "ExtraLarge", weight = "Bolder", fontType = "Monospace", horizontalAlignment = "Center", spacing = "Large" }),
    texto(T("codigo_caduca", { min = minutos }), { isSubtle = true, spacing = "Medium" })
  }
  if d.motivo == "permisos" or d.motivo == "sin_confirmar" then table.insert(cuerpo, 2, texto(T("motivo_" .. d.motivo), { weight = "Bolder", spacing = "Medium" })) end
  local acciones = { { ["type"] = "Action.Submit", title = T("codigo_comprobar"), data = { accion = "comprobar" } } }
  if d.opcional then
    cuerpo[#cuerpo + 1] = texto(T("codigo_opcional"), { isSubtle = true })
    acciones[#acciones + 1] = { ["type"] = "Action.Submit", title = T("codigo_saltar"), data = { accion = "saltar" } }
  end
  return tarjeta(cuerpo, acciones)
end

function Huddle.tarjetas.apelar(partes, r, T)
  local cuerpo = { texto(partes[1], { size = "Medium", weight = "Bolder" }) }
  for i = 2, #partes - 1 do cuerpo[#cuerpo + 1] = texto(partes[i], { spacing = "Medium" }) end
  cuerpo[#cuerpo + 1] = texto(T("ape_tarjeta" .. Huddle.apelaciones.clase(r.p)), { spacing = "Large", separator = true })
  cuerpo[#cuerpo + 1] = texto(r.c, { size = "ExtraLarge", weight = "Bolder", fontType = "Monospace", horizontalAlignment = "Center", spacing = "Medium" })
  cuerpo[#cuerpo + 1] = texto(T("ape_tarjeta_vale", { min = r.m }), { isSubtle = true, spacing = "Medium" })
  if r.a then cuerpo[#cuerpo + 1] = texto(T("ape_otra"), { spacing = "Medium" }) end
  return tarjeta(cuerpo, { { ["type"] = "Action.Submit", title = T("ape_cerrar"), data = { accion = "cerrar" } } })
end

function Huddle.tarjetas.confirmar(nombre, aviso, T)
  local cuerpo = {
    texto(T("confirmar_titulo"), { size = "Large", weight = "Bolder" }),
    texto(T("confirmar_nombre", { nombre = nombre }), { size = "Medium", weight = "Bolder", spacing = "Medium" }),
    texto(T("confirmar_regla"), { spacing = "Medium" })
  }
  if aviso then cuerpo[#cuerpo + 1] = texto(aviso, { weight = "Bolder", spacing = "Medium" }) end
  return tarjeta(cuerpo, {
    { ["type"] = "Action.Submit", title = T("confirmar_si"), data = { accion = "confirmar" } },
    { ["type"] = "Action.Submit", title = T("confirmar_no"), data = { accion = "rechazar" } }
  })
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
