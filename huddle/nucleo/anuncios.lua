Huddle = Huddle or {}
Huddle.anuncios = {}

local M = Huddle.anuncios
local DE_SERIE = { "anuncio", "announce" }
local TEXTO_LARGO = 180
local COMANDOS_MAXIMOS = 3
local REGISTRO_MS = 20000
local CONFIRMA_MS = 10000
local LLEGA_MS = 120000
local RECIENTES = 5
local TXADMIN_MS = 10000
local KVP = "huddle:anuncios"
local ACE = "huddle.anuncio"
local TIPOS = { aviso = true, urgente = true }

M.TEXTO_LARGO = TEXTO_LARGO

function M.limpiar(valor)
  if type(valor) ~= "string" then return "" end
  if not utf8.len(valor) then valor = valor:gsub("[\128-\255]", "") end
  return (valor:gsub("[%c]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function largo(texto)
  local n = 0
  for _, c in utf8.codes(texto) do
    if c < 0x300 or c > 0x36F then n = n + 1 end
  end
  return n
end

function M.enChat(texto)
  return (texto:gsub("[%^~]", "%0\226\128\139"))
end

local function sinLetra(c)
  return c == 0x200D or c == 0x20E3 or c >= 0x2600 and c <= 0x27BF or c >= 0x2B00 and c <= 0x2BFF or c >= 0xFE00 and c <= 0xFE0F or c >= 0x10000
end

function M.enPantalla(texto)
  local r = {}
  for _, c in utf8.codes(texto) do
    if c == 126 then
      r[#r + 1] = "-"
    elseif c == 60 then
      r[#r + 1] = "«"
    elseif c == 62 then
      r[#r + 1] = "»"
    elseif not sinLetra(c) then
      r[#r + 1] = utf8.char(c)
    end
  end
  return (table.concat(r):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

function M.nueva(dep)
  local T, estado = dep.T, dep.estado
  local guardado = GetResourceKvpString(KVP)
  guardado = type(guardado) == "string" and guardado:match("^1:([a-z0-9_%-]*)$") or nil
  local r = { on = guardado ~= nil, grupo = guardado ~= nil and guardado ~= "" and guardado or nil, listos = {}, recientes = {}, enviados = {}, nombres = {}, choques = {}, registrado = false, registrando = false, libre = 0, n = 0 }

  local function titulo(tipo)
    local de = M.limpiar(estado.comunidad)
    return tipo == "urgente" and T("anu_urgente", { comunidad = de }) or de
  end

  local function ensenar(x, f, espera)
    TriggerClientEvent("huddle:anuncio", f, x.tipo, M.enPantalla(titulo(x.tipo)), M.enPantalla(x.texto), espera)
    TriggerClientEvent("chat:addMessage", f, { multiline = true, args = { M.enChat(titulo(x.tipo)), M.enChat(x.texto) } })
  end

  local function podar(ahora)
    while r.recientes[1] and (#r.recientes > RECIENTES or ahora - r.recientes[1].en > LLEGA_MS) do table.remove(r.recientes, 1) end
  end

  function r.ejecutar(o)
    if not estado.staff.ordenes then return "sin_permiso_local", "ordenes" end
    local ok, d = pcall(json.decode, o.d)
    d = ok and type(d) == "table" and d or {}
    local texto = M.limpiar(d.texto)
    if texto == "" or largo(texto) > TEXTO_LARGO or not TIPOS[d.tipo] then return "rechazada", "anuncio" end
    local ahora = GetGameTimer()
    local x = { en = ahora, tipo = d.tipo, texto = texto }
    r.recientes[#r.recientes + 1] = x
    podar(ahora)
    local n = 0
    for f in pairs(r.listos) do
      if GetPlayerName(f) then
        ensenar(x, f, math.max(0, r.libre - ahora))
        n = n + 1
      end
    end
    local por = Huddle.staff.nombre(d.por)
    print(T(d.tipo == "urgente" and "anu_consola_urgente" or "anu_consola", { por = por ~= "" and por or "Huddle", n = n, texto = Huddle.staff.texto(texto) }))
    return "hecho", tostring(n)
  end

  function r.puede(f)
    local j = estado.jugadores[f]
    local grupos = j and r.grupo and estado.aplicados[j.licencia]
    return grupos ~= nil and grupos ~= false and grupos[r.grupo] == true or IsPlayerAceAllowed(tostring(f), ACE) == true
  end

  local function sugerir(f)
    if not r.on or not r.puede(f) then return end
    for _, n in ipairs(r.nombres) do
      TriggerClientEvent("chat:addSuggestion", f, "/" .. n, T("anu_sugerencia"), { { name = T("anu_sugerencia_campo"), help = T("anu_sugerencia_ayuda", { n = TEXTO_LARGO }) } })
    end
  end

  local function comando(f, args, crudo)
    f = math.tointeger(tonumber(f))
    if not f or f < 1 then return end
    if not r.on then return dep.chat(f, T("anu_apagado")) end
    if not r.puede(f) then return dep.chat(f, T("anu_sin_permiso")) end
    local texto = type(crudo) == "string" and crudo:match("^%S+%s+(.*)$") or nil
    texto = M.limpiar(texto or table.concat(type(args) == "table" and args or {}, " "))
    if texto == "" then return dep.chat(f, T("anu_ayuda", { comando = r.nombres[1] or DE_SERIE[1] })) end
    if largo(texto) > TEXTO_LARGO then return dep.chat(f, T("anu_largo", { n = TEXTO_LARGO })) end
    if r.enviados[f] then return dep.chat(f, T("anu_enviando")) end
    if not dep.enlazado() then return dep.chat(f, T("anu_sin_enlace")) end
    r.n = r.n + 1
    local q = Huddle.sha256(table.concat({ dep.servidor, f, os.time(), GetGameTimer(), r.n, math.random(1, 2147483647) }, ":")):sub(1, 16)
    r.enviados[f] = { q = q, en = GetGameTimer(), texto = texto, nombre = Huddle.staff.nombre(GetPlayerName(f)) }
    dep.enviar({ t = "anuncio", q = q, f = f, n = r.enviados[f].nombre, x = texto, i = dep.idioma })
  end

  local function registrar()
    if r.registrado or r.registrando then return end
    r.registrando = true
    CreateThread(function()
      while GetGameTimer() < REGISTRO_MS do Wait(500) end
      local pedidos, bien = Huddle.reportes.nombres(dep.comandos, DE_SERIE)
      if not bien then print(T("anu_nombre_malo")) end
      for _, n in ipairs(pedidos) do
        local otro = Huddle.reportes.deOtro(n, dep.recurso)
        if otro then
          r.choques[#r.choques + 1] = n
          print(T("anu_choque", { comando = n, nombre = otro }))
        else
          r.nombres[#r.nombres + 1] = n
          RegisterCommand(n, comando, false)
        end
      end
      if #r.nombres == 0 then print(T("anu_sin_comando")) end
      r.registrado = true
      for f in pairs(r.listos) do sugerir(f) end
    end)
  end

  function r.recibir(m)
    if m.t == "anuncios" then
      r.on = m.on == true
      r.grupo = type(m.g) == "string" and #m.g <= 32 and m.g:match("^[a-z0-9_%-]+$") or nil
      if r.on then
        SetResourceKvp(KVP, "1:" .. (r.grupo or ""))
        if r.registrado then
          for f in pairs(r.listos) do sugerir(f) end
        else
          registrar()
        end
      else
        DeleteResourceKvp(KVP)
      end
      return true
    end
    if m.t ~= "anunciado" then return false end
    for f, x in pairs(r.enviados) do
      if x.q == m.q then
        r.enviados[f] = nil
        if m.ok == true then
          dep.chat(f, T("anu_hecho"))
          print(T("anu_consola_juego", { f = f, nombre = x.nombre, texto = Huddle.staff.texto(x.texto) }))
        elseif m.e == "largo" then
          dep.chat(f, T("anu_largo", { n = TEXTO_LARGO }))
        elseif m.e == "espera" then
          dep.chat(f, T("anu_espera", { min = math.max(1, math.ceil((math.tointeger(m.s) or 3600) / 60)) }))
        else
          dep.chat(f, T(m.e == "apagado" and "anu_apagado" or (m.e == "sin_canal" or m.e == "sin_ayudante") and "anu_sin_canal" or "anu_fallo"))
        end
        break
      end
    end
    return true
  end

  function r.listo(f)
    if r.listos[f] or not GetPlayerName(f) then return end
    r.listos[f] = true
    sugerir(f)
    local ahora = GetGameTimer()
    podar(ahora)
    for _, x in ipairs(r.recientes) do ensenar(x, f, 0) end
  end

  function r.salir(f)
    r.listos[f] = nil
    r.enviados[f] = nil
  end

  function r.deTxAdmin()
    r.libre = GetGameTimer() + TXADMIN_MS
  end

  function r.ronda()
    if r.on and not r.registrado then registrar() end
    local ahora = GetGameTimer()
    for f, x in pairs(r.enviados) do
      if ahora - x.en >= CONFIRMA_MS then
        r.enviados[f] = nil
        dep.chat(f, T("anu_sin_confirmar"))
      end
    end
  end

  function r.revisar()
    if not r.registrado then return end
    for _, n in ipairs(r.nombres) do
      local otro, ya = Huddle.reportes.deOtro(n, dep.recurso), false
      for _, c in ipairs(r.choques) do ya = ya or c == n end
      if otro and not ya and #r.choques < COMANDOS_MAXIMOS then
        r.choques[#r.choques + 1] = n
        print(T("anu_choque_tarde", { comando = n, nombre = otro }))
      end
    end
  end

  return r
end
