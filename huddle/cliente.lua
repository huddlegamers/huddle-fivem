local TECLA_ENTENDIDO = 38
local congelado = false
local avisos = {}

local function avisoEnPantalla(titulo, texto)
  BeginTextCommandThefeedPost("STRING")
  AddTextComponentSubstringPlayerName(titulo .. "\n" .. texto)
  EndTextCommandThefeedPostTicker(true, true)
end

local function dibujar(texto, y, escala)
  if type(texto) ~= "string" or texto == "" then return end
  SetTextFont(4)
  SetTextScale(escala, escala)
  SetTextColour(255, 255, 255, 255)
  SetTextOutline()
  SetTextCentre(true)
  SetTextWrap(0.2, 0.8)
  BeginTextCommandDisplayText("STRING")
  AddTextComponentSubstringPlayerName(texto)
  EndTextCommandDisplayText(0.5, y)
end

RegisterNetEvent("huddle:mensaje", function(titulo, texto)
  if type(titulo) ~= "string" or type(texto) ~= "string" then return end
  avisoEnPantalla(titulo, texto)
end)

RegisterNetEvent("huddle:aviso", function(id, titulo, texto, pista)
  if type(id) ~= "string" or type(texto) ~= "string" or #avisos >= 4 then return end
  avisos[#avisos + 1] = { id = id, titulo = type(titulo) == "string" and titulo or "", texto = texto, pista = type(pista) == "string" and pista or "" }
  if #avisos > 1 then return end
  CreateThread(function()
    while #avisos > 0 do
      local a = avisos[1]
      DrawRect(0.5, 0.5, 0.62, 0.3, 0, 0, 0, 200)
      dibujar(a.titulo, 0.39, 0.6)
      dibujar(a.texto, 0.45, 0.42)
      dibujar(a.pista, 0.6, 0.38)
      if IsControlJustPressed(0, TECLA_ENTENDIDO) then
        TriggerServerEvent("huddle:aviso:entendido", a.id)
        table.remove(avisos, 1)
      end
      Wait(0)
    end
  end)
end)

local LINEA = 56
local MOSTRAR_MS = { aviso = 8000, urgente = 12000 }
local ESPERAR_MS = 300000
local COLA_BANDA = ESPERAR_MS // 60000 + 1
local anuncios = {}

local function partir(texto)
  local lineas, actual, largo = {}, "", 0
  local function cerrar()
    if largo > 0 then lineas[#lineas + 1] = actual end
    actual, largo = "", 0
  end
  for trozo in texto:gmatch("%S+") do
    local palabra = trozo
    while utf8.len(palabra) > LINEA do
      cerrar()
      local corte = utf8.offset(palabra, LINEA + 1)
      lineas[#lineas + 1] = palabra:sub(1, corte - 1)
      palabra = palabra:sub(corte)
    end
    local n = utf8.len(palabra)
    if largo > 0 and largo + 1 + n > LINEA then cerrar() end
    actual = largo > 0 and actual .. " " .. palabra or palabra
    largo = largo > 0 and largo + 1 + n or n
  end
  cerrar()
  return lineas
end

local function escribirLinea(texto, y, escala, color)
  SetTextFont(4)
  SetTextScale(escala, escala)
  SetTextColour(color[1], color[2], color[3], 255)
  SetTextCentre(true)
  SetTextWrap(0.0, 1.0)
  BeginTextCommandDisplayText("CELL_EMAIL_BCON")
  local desde = 1
  while desde <= #texto do
    local hasta = math.min(#texto, desde + 95)
    while hasta < #texto and texto:byte(hasta + 1) >= 128 and texto:byte(hasta + 1) < 192 do hasta = hasta - 1 end
    AddTextComponentSubstringPlayerName(texto:sub(desde, hasta))
    desde = hasta + 1
  end
  EndTextCommandDisplayText(0.5, y)
end

local function dibujarAnuncio(a)
  local urgente = a.tipo == "urgente"
  local arriba = (1.0 - GetSafeZoneSize()) / 2 + 0.1
  local alto = 0.05 + #a.lineas * 0.03
  if urgente then DrawRect(0.5, arriba + alto / 2, 0.56, alto, 58, 13, 10, 235) else DrawRect(0.5, arriba + alto / 2, 0.56, alto, 16, 20, 24, 225) end
  if urgente then DrawRect(0.5, arriba, 0.56, 0.006, 255, 90, 77, 255) else DrawRect(0.5, arriba, 0.56, 0.006, 127, 208, 255, 255) end
  escribirLinea(a.titulo, arriba + 0.008, 0.36, urgente and { 255, 217, 213 } or { 213, 221, 228 })
  for i, linea in ipairs(a.lineas) do escribirLinea(linea, arriba + 0.008 + i * 0.03, 0.44, { 255, 255, 255 }) end
end

local function seVe()
  return not GetIsLoadingScreenActive() and IsScreenFadedIn() and not IsPauseMenuActive()
end

RegisterNetEvent("huddle:anuncio", function(tipo, titulo, texto, espera)
  if not MOSTRAR_MS[tipo] or type(titulo) ~= "string" or type(texto) ~= "string" or #anuncios >= COLA_BANDA then return end
  if not utf8.len(titulo) or not utf8.len(texto) then return end
  local ahora = GetGameTimer()
  anuncios[#anuncios + 1] = { tipo = tipo, titulo = titulo, lineas = partir(texto), desde = ahora + (math.tointeger(espera) or 0), limite = ahora + ESPERAR_MS, visto = 0 }
  if #anuncios > 1 then return end
  CreateThread(function()
    local antes = GetGameTimer()
    while #anuncios > 0 do
      local a, t = anuncios[1], GetGameTimer()
      if t >= a.desde and seVe() then
        if a.visto == 0 and a.tipo == "urgente" then PlaySoundFrontend(-1, "CONFIRM_BEEP", "HUD_MINI_GAME_SOUNDSET", true) end
        a.visto = a.visto + math.max(1, t - antes)
        dibujarAnuncio(a)
      end
      if a.visto >= MOSTRAR_MS[a.tipo] or t >= a.limite then table.remove(anuncios, 1) end
      antes = t
      Wait(0)
    end
  end)
end)

RegisterNetEvent("huddle:congelar", function(activo, texto)
  congelado = activo == true
  FreezeEntityPosition(PlayerPedId(), congelado)
  if congelado and type(texto) == "string" then avisoEnPantalla("Huddle", texto) end
  if not congelado then return end
  CreateThread(function()
    while congelado do
      local ped = PlayerPedId()
      FreezeEntityPosition(ped, true)
      DisableControlAction(0, 21, true)
      DisableControlAction(0, 22, true)
      DisableControlAction(0, 24, true)
      DisableControlAction(0, 25, true)
      Wait(0)
    end
    FreezeEntityPosition(PlayerPedId(), false)
  end)
end)

AddEventHandler("onResourceStop", function(nombre)
  if nombre ~= GetCurrentResourceName() or not congelado then return end
  congelado = false
  FreezeEntityPosition(PlayerPedId(), false)
end)

TriggerServerEvent("huddle:listo")
