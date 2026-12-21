Huddle = Huddle or {}
Huddle.adaptadores = Huddle.adaptadores or {}

local function iniciado(nombre)
  return GetResourceState(nombre) == "started"
end

local REVIVIR = {
  esx = function(f)
    if not iniciado("esx_ambulancejob") then return false end
    TriggerClientEvent("esx_ambulancejob:revive", f)
    return true
  end,
  qbcore = function(f)
    if not iniciado("qb-ambulancejob") then return false end
    TriggerClientEvent("hospital:client:Revive", f)
    return true
  end,
  qbox = function(f)
    if not iniciado("qbx_medical") then return false end
    local ok = pcall(function() exports.qbx_medical:Revive(f) end)
    return ok
  end
}

for nombre, fn in pairs(REVIVIR) do
  local a = Huddle.adaptadores[nombre]
  if a then
    a.revivir = fn
    a.puedeRevivir = function()
      return iniciado(({ esx = "esx_ambulancejob", qbcore = "qb-ambulancejob", qbox = "qbx_medical" })[nombre])
    end
  end
end
