Huddle = Huddle or {}
Huddle.adaptadores = Huddle.adaptadores or {}

local QBCore = nil

Huddle.adaptadores.qbcore = {
  recurso = "qb-core",
  cargado = {
    evento = "QBCore:Server:PlayerLoaded",
    jugador = function(jugador) return type(jugador) == "table" and type(jugador.PlayerData) == "table" and jugador.PlayerData.source or nil end
  },
  alCambiarGrupos = function(f)
    if not QBCore then
      local ok, objeto = pcall(function() return exports["qb-core"]:GetCoreObject() end)
      if ok then QBCore = objeto end
    end
    if not QBCore then return true end
    if QBCore.Functions and QBCore.Functions.GetPlayer and not QBCore.Functions.GetPlayer(f) then return false end
    if QBCore.Commands and QBCore.Commands.Refresh then pcall(QBCore.Commands.Refresh, f) end
    return true
  end
}
