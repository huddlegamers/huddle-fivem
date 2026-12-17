Huddle = Huddle or {}
Huddle.adaptadores = Huddle.adaptadores or {}

local ESX = nil

local function nucleo()
  if not ESX then
    local ok, objeto = pcall(function() return exports["es_extended"]:getSharedObject() end)
    if ok then ESX = objeto end
  end
  return ESX
end

local function gestionados()
  local r = {}
  for g in GetConvar("huddle_esx_grupos", "admin"):gmatch("[a-z0-9_-]+") do r[#r + 1] = g end
  return r
end

Huddle.adaptadores.esx = {
  recurso = "es_extended",
  cargado = {
    evento = "esx:playerLoaded",
    jugador = function(id) return id end
  },
  alCambiarGrupos = function(f, grupos)
    local esx = nucleo()
    if not esx then return true end
    local jugador = esx.GetPlayerFromId(f)
    if not jugador then return false end
    local lista = gestionados()
    local tiene = {}
    for _, g in ipairs(grupos) do tiene[g] = true end
    local actual = jugador.getGroup()
    local propio = actual == "user"
    for _, g in ipairs(lista) do
      if g == actual then propio = true end
    end
    if not propio then return true end
    local nuevo = "user"
    for _, g in ipairs(lista) do
      if tiene[g] then
        nuevo = g
        break
      end
    end
    if nuevo ~= actual then jugador.setGroup(nuevo) end
    return true
  end
}
