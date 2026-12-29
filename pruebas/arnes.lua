local Arnes = {}

local function codificar(v, pila)
  local t = type(v)
  if v == nil or v == Arnes.nulo then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if math.type(v) == "integer" then return tostring(v) end
    if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%.0f", v) end
    return string.format("%.14g", v)
  end
  if t == "string" then
    return '"' .. v:gsub('[%c"\\]', function(c)
      local m = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
      return m[c] or string.format("\\u%04x", string.byte(c))
    end) .. '"'
  end
  if t == "table" then
    pila = pila or {}
    if pila[v] then error("ciclo") end
    pila[v] = true
    local partes = {}
    if #v > 0 or next(v) == nil and getmetatable(v) == Arnes.lista then
      for _, x in ipairs(v) do partes[#partes + 1] = codificar(x, pila) end
      pila[v] = nil
      return "[" .. table.concat(partes, ",") .. "]"
    end
    local claves = {}
    for k in pairs(v) do claves[#claves + 1] = tostring(k) end
    table.sort(claves)
    for _, k in ipairs(claves) do
      local x = v[k]
      if x == nil then x = v[tonumber(k)] end
      partes[#partes + 1] = codificar(k, pila) .. ":" .. codificar(x, pila)
    end
    pila[v] = nil
    return "{" .. table.concat(partes, ",") .. "}"
  end
  error("tipo " .. t)
end

local function decodificar(texto)
  local i = 1
  local valor
  local function espacio()
    i = texto:find("[^ \t\r\n]", i) or #texto + 1
  end
  local function cadena()
    local r = {}
    i = i + 1
    while true do
      local c = texto:sub(i, i)
      if c == "" then error("cadena sin cerrar") end
      if c == '"' then
        i = i + 1
        return table.concat(r)
      end
      if c == "\\" then
        local e = texto:sub(i + 1, i + 1)
        local m = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
        if e == "u" then
          local cp = tonumber(texto:sub(i + 2, i + 5), 16)
          r[#r + 1] = utf8.char(cp)
          i = i + 6
        else
          r[#r + 1] = m[e]
          i = i + 2
        end
      else
        r[#r + 1] = c
        i = i + 1
      end
    end
  end
  function valor()
    espacio()
    local c = texto:sub(i, i)
    if c == "{" then
      local r = {}
      i = i + 1
      espacio()
      if texto:sub(i, i) == "}" then
        i = i + 1
        return r
      end
      while true do
        espacio()
        local k = cadena()
        espacio()
        i = i + 1
        r[k] = valor()
        espacio()
        local s = texto:sub(i, i)
        i = i + 1
        if s == "}" then return r end
      end
    elseif c == "[" then
      local r = {}
      i = i + 1
      espacio()
      if texto:sub(i, i) == "]" then
        i = i + 1
        return r
      end
      while true do
        r[#r + 1] = valor()
        espacio()
        local s = texto:sub(i, i)
        i = i + 1
        if s == "]" then return r end
      end
    elseif c == '"' then
      return cadena()
    elseif texto:sub(i, i + 3) == "true" then
      i = i + 4
      return true
    elseif texto:sub(i, i + 4) == "false" then
      i = i + 5
      return false
    elseif texto:sub(i, i + 3) == "null" then
      i = i + 4
      return nil
    end
    local n = texto:match("^-?%d+%.?%d*[eE]?[-+]?%d*", i)
    if not n or n == "" then error("json malo en " .. i) end
    i = i + #n
    return math.tointeger(tonumber(n)) or tonumber(n)
  end
  local r = valor()
  return r
end

Arnes.nulo = setmetatable({}, { __name = "nulo" })
Arnes.lista = {}
Arnes.json = { encode = codificar, decode = decodificar }

function Arnes.nuevo(opciones)
  opciones = opciones or {}
  local a = {
    reloj = 0,
    epoca = opciones.epoca or 1765900000,
    hilos = {},
    manejadores = {},
    convars = opciones.convars or {},
    jugadores = {},
    dentro = {},
    ficheros = {},
    kvp = {},
    exports = opciones.exports or {},
    estados = opciones.estados or {},
    ordenes = {},
    peticiones = {},
    impresos = {},
    eventos = {},
    invocador = nil,
    sinAce = false,
    congelados = {},
    expulsados = {},
    cliente = {},
    comandos = {},
    servidor = opciones.servidor,
    real = opciones.real
  }
  Arnes.actual = a
  return a
end

local function nuevoHilo(a, fn, fuente, ...)
  local args = table.pack(...)
  local co = coroutine.create(function() fn(table.unpack(args, 1, args.n)) end)
  a.hilos[#a.hilos + 1] = { co = co, despierta = a.reloj, fuente = fuente }
end

function Arnes.instalar(a)
  _G.json = Arnes.json
  _G.source = nil
  _G.exports = setmetatable({}, { __index = function(_, nombre) return a.exports[nombre] or error("sin export") end })
  _G.Wait = function(ms) coroutine.yield(ms or 0) end
  _G.Citizen = { Wait = _G.Wait }
  _G.CreateThread = function(fn) nuevoHilo(a, fn, nil) end
  _G.GetGameTimer = function() return a.reloj end
  _G.GetCurrentResourceName = function() return "huddle" end
  _G.GetConvar = function(k, d) return a.convars[k] or d end
  _G.GetConvarInt = function(k, d) return math.tointeger(tonumber(a.convars[k])) or d end
  _G.GetResourceState = function(nombre)
    if a.recursos and a.recursos[nombre] then return a.recursos[nombre].estado end
    return a.estados[nombre] or "missing"
  end
  local vistosPorIndice = {}
  _G.GetNumResources = function()
    vistosPorIndice = {}
    for n in pairs(a.recursos or {}) do vistosPorIndice[#vistosPorIndice + 1] = n end
    return #vistosPorIndice
  end
  _G.GetResourceByFindIndex = function(i) return vistosPorIndice[i + 1] end
  local function meta(nombre, clave)
    local r = a.recursos and a.recursos[nombre]
    local v = r and r[clave]
    return type(v) == "table" and v or v ~= nil and { v } or {}
  end
  _G.GetNumResourceMetadata = function(nombre, clave) return #meta(nombre, clave) end
  _G.GetResourceMetadata = function(nombre, clave, i) return meta(nombre, clave)[i + 1] end
  local function detener(nombre)
    local r = a.recursos[nombre]
    if r.estado == "stopped" then return true end
    if r.noPara then return false end
    r.estado = "stopped"
    a.movidos[#a.movidos + 1] = "para " .. nombre
    for otro, x in pairs(a.recursos) do
      for _, de in ipairs(meta(otro, "dependency")) do
        if de == nombre and x.estado ~= "stopped" then detener(otro) end
      end
    end
    return true
  end
  local function poner(nombre)
    local r = a.recursos[nombre]
    if r.estado == "started" or r.estado == "starting" then return true end
    for _, de in ipairs(meta(nombre, "dependency")) do
      if not a.recursos[de] or not poner(de) then return false end
    end
    if r.noArranca or r.noVuelve and r.vueltas then return false end
    r.vueltas = true
    r.estado = r.construye and "starting" or "started"
    a.movidos[#a.movidos + 1] = "arranca " .. nombre
    return true
  end
  a.movidos = {}
  local fijos = { spawnmanager = true, mapmanager = true, baseevents = true, chat = true, sessionmanager = true, monitor = true, huddle = true }
  _G.StopResource = function(nombre)
    if fijos[nombre] or not a.recursos[nombre] then return false end
    return detener(nombre)
  end
  _G.StartResource = function(nombre) return a.recursos[nombre] ~= nil and poner(nombre) end
  _G.SetResourceKvp = function(k, v) a.kvp[k] = v end
  _G.SetConvar = function(k, v) a.convars[k] = v end
  _G.GetPlayers = function()
    local r = {}
    for f in pairs(a.jugadores) do if f < 65536 then r[#r + 1] = tostring(f) end end
    return r
  end
  _G.GetResourceKvpString = function(k) return a.kvp[k] end
  _G.DeleteResourceKvp = function(k) a.kvp[k] = nil end
  _G.SetResourceKvpNoSync = _G.SetResourceKvp
  _G.DeleteResourceKvpNoSync = _G.DeleteResourceKvp
  _G.FlushResourceKvp = function() end
  _G.StartFindKvp = function(prefijo)
    local claves = {}
    for k in pairs(a.kvp) do if k:sub(1, #prefijo) == prefijo then claves[#claves + 1] = k end end
    table.sort(claves)
    a.busquedas = a.busquedas or {}
    a.busquedas[#a.busquedas + 1] = { claves = claves, i = 0 }
    return #a.busquedas
  end
  _G.FindKvp = function(h)
    local b = a.busquedas[h]
    b.i = b.i + 1
    return b.claves[b.i]
  end
  _G.EndFindKvp = function(h) a.busquedas[h] = nil end
  _G.GetInvokingResource = function() return a.invocador end
  _G.TriggerEvent = function(nombre, ...)
    a.eventos[#a.eventos + 1] = { nombre = nombre, args = table.pack(...) }
    for _, fn in ipairs(a.manejadores[nombre] or {}) do fn(...) end
  end
  _G.AddEventHandler = function(nombre, fn)
    a.manejadores[nombre] = a.manejadores[nombre] or {}
    table.insert(a.manejadores[nombre], fn)
  end
  _G.GetPlayerIdentifierByType = function(f, tipo)
    local j = a.jugadores[f]
    return j and j.ids[tipo] or nil
  end
  _G.GetPlayerName = function(f)
    local j = a.jugadores[f]
    return j and j.nombre or nil
  end
  _G.GetPlayerPing = function(f)
    local j = a.jugadores[f]
    return j and (j.ping or 40) or 0
  end
  _G.GetNumPlayerTokens = function(f)
    local j = a.jugadores[f]
    return j and j.tokens and #j.tokens or 0
  end
  _G.GetPlayerToken = function(f, i)
    local j = a.jugadores[f]
    return j and j.tokens and j.tokens[i + 1] or nil
  end
  _G.GetPlayerPed = function(f)
    local j = a.jugadores[tonumber(f)]
    return j and 1000 + tonumber(f) or 0
  end
  a.entidades = a.entidades or {}
  local function todas(clase)
    a.listados = (a.listados or 0) + 1
    local r = {}
    for e, x in pairs(a.entidades) do if x.clase == clase then r[#r + 1] = e end end
    for f, j in pairs(a.jugadores) do
      if j.pos and clase == "ped" then r[#r + 1] = 1000 + f end
      if j.pos and j.pos.veh and clase == "vehiculo" then r[#r + 1] = 100000 + f end
    end
    table.sort(r)
    return r
  end
  _G.GetAllVehicles = function() return todas("vehiculo") end
  _G.GetAllPeds = function() return todas("ped") end
  _G.GetEntityPopulationType = function(e)
    a.miradas = (a.miradas or 0) + 1
    a.miradasTick = a.miradasTick or {}
    a.miradasTick[a.reloj] = (a.miradasTick[a.reloj] or 0) + 1
    if a.entidades[e] then return a.entidades[e].pop or 5 end
    return a.jugadores[e - (e >= 100000 and 100000 or 1000)].pop or 0
  end
  _G.IsPedAPlayer = function(e) return e >= 1000 and e < 100000 end
  _G.GetPedInVehicleSeat = function(e, asiento)
    local x = a.entidades[e]
    if not x then return asiento == -1 and e - 99000 or 0 end
    if asiento ~= -1 then return 0 end
    return x.conductor or 900000
  end
  _G.GetEntityRoutingBucket = function(e)
    local x = a.entidades[e]
    return x and x.inst or 0
  end
  local function deEntidad(e)
    if a.entidades[e] then return a.entidades[e], a.entidades[e].clase == "vehiculo" end
    local coche = e >= 100000
    local j = a.jugadores[e - (coche and 100000 or 1000)]
    if not j or not j.pos then error("Tried to access invalid entity: " .. e) end
    return j.pos, coche
  end
  _G.GetEntityCoords = function(e)
    a.lecturas = (a.lecturas or 0) + 1
    if not a.entidades[e] then a.lecturasJugador = (a.lecturasJugador or 0) + 1 end
    local p = deEntidad(e)
    return { x = p.x + 0.0, y = p.y + 0.0, z = (p.z or 30) + 0.0 }
  end
  _G.GetEntityHeading = function(e) return deEntidad(e).rumbo or 0.0 end
  _G.GetEntitySpeed = function(e) return deEntidad(e).vel or 0.0 end
  _G.GetVehiclePedIsIn = function(e)
    if a.entidades[e] then return a.entidades[e].dentro or 0 end
    local p = deEntidad(e)
    if p.pasajero then return p.pasajero end
    return p.veh and e - 1000 + 100000 or 0
  end
  _G.GetVehicleType = function(e) return deEntidad(e).veh end
  _G.GetPlayerRoutingBucket = function(f)
    local j = a.jugadores[tonumber(f)]
    return j and j.pos and j.pos.inst or 0
  end
  _G.FreezeEntityPosition = function(ped, activo) a.congelados[#a.congelados + 1] = { ped = ped, activo = activo } end
  _G.DropPlayer = function(f, motivo) a.expulsados[#a.expulsados + 1] = { f = tonumber(f), motivo = motivo } end
  _G.TriggerClientEvent = function(nombre, f, ...) a.cliente[#a.cliente + 1] = { nombre = nombre, f = f, args = table.pack(...) } end
  _G.RegisterCommand = function(nombre, fn) a.comandos[nombre] = fn end
  _G.GetRegisteredCommands = function()
    local r = {}
    for n in pairs(a.comandos) do r[#r + 1] = { name = n, resource = "huddle", arity = -1 } end
    for n, de in pairs(a.ajenos or {}) do r[#r + 1] = { name = n, resource = de, arity = -1 } end
    return r
  end
  _G.RegisterNetEvent = function(nombre, fn) if fn then _G.AddEventHandler(nombre, fn) end end
  _G.GetPlayerEndpoint = function(f)
    local j = a.jugadores[f]
    return j and j.vivo and "203.0.113.7" or nil
  end
  _G.GetNumPlayerIndices = function()
    local n = 0
    for _ in pairs(a.dentro) do n = n + 1 end
    return n
  end
  _G.LoadResourceFile = function(_, nombre) return a.ficheros[nombre] end
  _G.SaveResourceFile = function(_, nombre, datos) a.ficheros[nombre] = datos return true end
  _G.IsPlayerAceAllowed = function(f, ace) return a.aceJugador ~= nil and a.aceJugador[tostring(f)] == ace end
  _G.IsPrincipalAceAllowed = function(_, ace) return not a.sinAce and not (a.faltanAces and a.faltanAces[ace]) end
  _G.ExecuteCommand = function(orden)
    a.ordenes[#a.ordenes + 1] = orden
    if orden == "refresh" and a.alRefrescar then a.alRefrescar() end
  end
  _G.print = function(...)
    local partes = {}
    for i = 1, select("#", ...) do partes[#partes + 1] = tostring(select(i, ...)) end
    a.impresos[#a.impresos + 1] = table.concat(partes, " ")
  end
  _G.PerformHttpRequest = function(url, cb, metodo, datos, cabeceras, opciones)
    local p = { opciones = opciones, url = url, metodo = metodo, cuerpo = datos and Arnes.json.decode(datos) or nil, cabeceras = cabeceras }
    a.peticiones[#a.peticiones + 1] = p
    local codigo, texto, extra, latencia
    if a.real then
      codigo, texto, extra = a.real(url, metodo, datos, cabeceras)
      latencia = 0
    else
      codigo, texto, extra, latencia = a.servidor(p)
    end
    if codigo == nil then return end
    nuevoHilo(a, function()
      Wait(latencia or 50)
      cb(codigo, texto, extra or {})
    end, nil)
  end
  local os_time = os.time
  _G.os = setmetatable({ time = function(t) if t then return os_time(t) end return a.epoca + a.reloj // 1000 end }, { __index = os })
end

function Arnes.comando(a, nombre, f, args, crudo)
  _G.source = f
  a.comandos[nombre](f, args or {}, crudo or "")
end

function Arnes.resolver(raiz)
  local manifiesto = io.open(raiz .. "/fxmanifest.lua"):read("a")
  local bloque = manifiesto:match("server_scripts%s*{(.-)}")
  local r = {}
  for patron in bloque:gmatch('"([^"]+)"') do
    local carpeta, resto = patron:match("^(.*)/%*(%.%w+)$")
    if carpeta then
      local hallados = {}
      local p = io.popen(("LC_ALL=C ls -1 %q"):format(raiz .. "/" .. carpeta))
      for nombre in p:lines() do
        if nombre:sub(-#resto) == resto then hallados[#hallados + 1] = carpeta .. "/" .. nombre end
      end
      p:close()
      table.sort(hallados)
      for _, x in ipairs(hallados) do r[#r + 1] = x end
    else
      r[#r + 1] = patron
    end
  end
  return r
end

function Arnes.cargar(a, raiz, orden)
  for _, fichero in ipairs(orden or Arnes.resolver(raiz)) do
    if fichero:match("%.lua$") then dofile(raiz .. "/" .. fichero) end
  end
end

function Arnes.reiniciar(a, raiz, caido)
  if not caido then
    for _, fn in ipairs(a.manejadores["onResourceStop"] or {}) do fn("huddle") end
  end
  a.manejadores = {}
  a.hilos = {}
  Huddle = nil
  Arnes.cargar(a, raiz)
end

function Arnes.apagar(a, raiz)
  a.convars.huddle_arranque = nil
  a.jugadores = {}
  a.reloj = 0
  Arnes.reiniciar(a, raiz, true)
end

function Arnes.paso(a, ms)
  a.reloj = a.reloj + ms
  local i = 1
  while i <= #a.hilos do
    local h = a.hilos[i]
    if h.despierta <= a.reloj then
      _G.source = h.fuente
      local ok, espera = coroutine.resume(h.co)
      if not ok then error(espera) end
      if coroutine.status(h.co) == "dead" then
        table.remove(a.hilos, i)
      else
        h.despierta = a.reloj + math.max(espera or 0, 1)
        i = i + 1
      end
    else
      i = i + 1
    end
  end
end

function Arnes.avanzar(a, ms, real)
  local hecho = 0
  while hecho < ms do
    Arnes.paso(a, 50)
    hecho = hecho + 50
    if real then os.execute("sleep 0.05") end
  end
end

function Arnes.disparar(a, nombre, fuente, ...)
  for _, fn in ipairs(a.manejadores[nombre] or {}) do nuevoHilo(a, fn, fuente, ...) end
  Arnes.paso(a, 0)
end

function Arnes.conectar(a, f, ids, tokens)
  a.jugadores[f] = { ids = ids, vivo = true, nombre = "Jugador" .. f, tokens = tokens }
  local aplazo = { tarjetas = {}, avisos = {}, hecho = false }
  aplazo.objeto = {
    defer = function() aplazo.aplazado = true end,
    update = function(m) aplazo.avisos[#aplazo.avisos + 1] = m end,
    presentCard = function(t, cb)
      aplazo.tarjetas[#aplazo.tarjetas + 1] = t
      aplazo.responder = cb
    end,
    done = function(motivo)
      aplazo.hecho = true
      aplazo.motivo = motivo
    end
  }
  Arnes.disparar(a, "playerConnecting", f, "Jugador" .. f, function() end, aplazo.objeto)
  return aplazo
end

function Arnes.unir(a, temporal, definitivo)
  a.jugadores[definitivo] = a.jugadores[definitivo] or a.jugadores[temporal]
  a.dentro[definitivo] = true
  Arnes.disparar(a, "playerJoining", definitivo, tostring(temporal))
end

function Arnes.irse(a, f)
  a.dentro[f] = nil
  if a.jugadores[f] then a.jugadores[f].vivo = false end
  Arnes.disparar(a, "playerDropped", f, "Exiting")
end

function Arnes.curl(url, metodo, datos, cabeceras)
  local dir = os.getenv("TMPDIR") or "/tmp"
  local base = dir .. "/huddle-arnes-" .. tostring(os.time()) .. "-" .. tostring(math.random(1, 1e9))
  local fc = io.open(base .. ".cab", "w")
  for k, v in pairs(cabeceras or {}) do fc:write(k .. ": " .. v .. "\n") end
  fc:close()
  local fd = io.open(base .. ".dat", "w")
  fd:write(datos or "")
  fd:close()
  local orden = string.format("curl -s -m 15 -o %q -w '%%{http_code}' -X %s -H @%q --data-binary @%q %q", base .. ".res", metodo, base .. ".cab", base .. ".dat", url)
  local p = io.popen(orden)
  local codigo = tonumber(p:read("a"))
  p:close()
  local fr = io.open(base .. ".res")
  local texto = fr and fr:read("a") or ""
  if fr then fr:close() end
  os.remove(base .. ".cab")
  os.remove(base .. ".dat")
  os.remove(base .. ".res")
  if not codigo or codigo == 0 then return 0, "", {} end
  return codigo, texto, {}
end

return Arnes
