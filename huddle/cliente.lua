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
