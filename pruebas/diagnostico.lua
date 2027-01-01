local aqui = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = aqui .. "/?.lua;" .. package.path
local Arnes = require("arnes")
local RAIZ = arg[1] or aqui .. "/../huddle"

local fallos, total = 0, 0
local function prueba(nombre, fn)
  total = total + 1
  local ok, e = pcall(fn)
  if not ok then fallos = fallos + 1 end
  io.write(ok and "ok    " or "FALLO ", nombre, ok and "" or "\n      " .. tostring(e), "\n")
end
local function igual(a, b, que)
  if a ~= b then error((que or "") .. ": esperaba " .. tostring(b) .. ", llegó " .. tostring(a), 2) end
end
local function verdad(v, que)
  if not v then error(que or "esperaba verdad", 2) end
end

local CLAVE = "hgfx.01JABCDEFGHJKM.AbCdEfGhIjKl." .. string.rep("x", 43)
local KO = string.rep("ab", 32)
local EPOCA = 1765900800
local BORDES = { "0.001", "0.002", "0.004", "0.006", "0.008", "0.01", "0.015", "0.02", "0.03", "0.05", "0.07", "0.1", "0.15", "0.25" }

local function perf(n)
  local r = {}
  for _, nombre in ipairs({ "svNetwork", "svSync", "svMain" }) do
    r[#r + 1] = ('tickTime_count{name="%s"} %d'):format(nombre, n)
    for i, le in ipairs(BORDES) do r[#r + 1] = ('tickTime_bucket{name="%s",le="%s"} %d'):format(nombre, le, i >= 9 and n or i == 8 and n * 9 // 10 or 0) end
  end
  return table.concat(r, "\n") .. "\n"
end

local function cargar(a, o)
  Huddle = nil
  Arnes.cargar(a, RAIZ)
  a.sondas = {}
  AddEventHandler("huddle:enlace:sonda", function(x)
    if a.caido then return end
    local m = Arnes.json.decode(x)
    a.sondas[#a.sondas + 1] = m
    if m.t == "sonhist" and not a.sinAcuse then
      CreateThread(function()
        Wait(50)
        TriggerEvent("huddle:enlace:recibido", Arnes.json.encode({ t = "sonok", id = m.id }))
      end)
    end
  end)
  AddEventHandler("huddle:enlace:enviar", function(x)
    local m = Arnes.json.decode(x)
    a.enviados[#a.enviados + 1] = m
    if m.t == "lote" then TriggerEvent("huddle:enlace:recibido", Arnes.json.encode({ t = "r", n = m.n, c = { v = 1, verificacion = "verificado", ajustes = { exigir = false }, entradas = {} } })) end
  end)
  AddEventHandler("huddle:sonda:mide", function() TriggerEvent("huddle:sonda:medida", a.memoria * 2 ^ 20, 16 * 2 ^ 30, 8 * 2 ^ 30, a.reloj // 1000 - (a.nacio or 0)) end)
  if o and o.tras then o.tras(a) end
end

local function abrir(o)
  o = o or {}
  local convars = { huddle_clave = CLAVE, huddle_url = "https://huddlegamers.com", sv_maxclients = "64", huddle_sonda = "1", netPort = "30120", onesync = "on", mysql_connection_string = "mysql://root:secreta@localhost/bahia" }
  for k, v in pairs(o.convars or {}) do convars[k] = v or nil end
  local a = Arnes.nuevo({ epoca = EPOCA, convars = convars, servidor = function(p)
    if p.url:find("/perf/", 1, true) then return 200, perf(Arnes.actual.reloj // 50 + 1000) end
    return 200, "{}"
  end })
  a.memoria, a.enviados, a.leidas = 4000, {}, {}
  Arnes.instalar(a)
  getmetatable(os).__index.microtime = nil
  local leer = GetConvar
  GetConvar = function(k, d) a.leidas[k] = true return leer(k, d) end
  GetAllObjects = function() return { 1, 2, 3 } end
  GetResourcePath = function() return a.ruta or "/srv/fx/resources/huddle" end
  a.grabando = false
  SetHttpHandler = function(fn) a.http = fn end
  ProfilerIsRecording = function() return a.grabando end
  a.recursos = { huddle = { estado = "started", version = "1.17.0" }, cobalto_tiendas = { estado = "started", version = "1.4.0" }, chat = { estado = "started" } }
  cargar(a, o)
  a.recibir = function(m) Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode(m)) end
  a.conectar = function(h, permiso)
    a.caido = false
    Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
    a.recibir({ t = "clave", k = KO })
    a.recibir({ t = "permisos", panel = true, ordenes = true, rendimiento = permiso ~= false, nombre = "Bahía Cobalto" })
    if h ~= nil then a.recibir({ t = "sonfija", h = h }) end
  end
  if o.conecta ~= false then a.conectar(o.historial ~= false) end
  Arnes.avanzar(a, 1000)
  return a
end

local function correr(a, ms)
  local hasta = a.reloj + ms
  while a.reloj < hasta do Arnes.paso(a, 50) end
end

local function de(a, t)
  local r = {}
  for _, m in ipairs(a.sondas) do if m.t == t then r[#r + 1] = m end end
  return r
end

local function tirar(a, ms)
  Arnes.paso(a, ms)
  Arnes.paso(a, 50)
end

prueba("PS-45: con el historial encendido sale 1 mensaje por hora con 4 puntos y sin nombres", function()
  local a = abrir()
  correr(a, 2 * 3600 * 1000 + 300 * 1000)
  local m = de(a, "sonhist")
  igual(#m, 2, "mensajes en 2 h")
  igual(#m[1].hs, 1)
  igual(#m[1].hs[1].p, 4)
  local p = m[2].hs[1].p[2]
  igual(table.concat(p.k, " "), "50 50 50")
  verdad(p.m and p.m[2] > 20 and p.m[2] <= 30, "95 % del hilo principal: " .. tostring(p.m and p.m[2]))
  igual(p.r, 4000)
  igual(table.concat(p.e, " "), "0 0 3")
  igual(p.a, 0)
  local s = m[2].hs[1].s
  verdad(math.abs(s.i - EPOCA) <= 2, "inicio de la sesión")
  igual(s.mi, 4000)
  igual(s.fu, false)
  local texto = Arnes.json.encode(m[2])
  verdad(#texto < 1500, "un mensaje pequeño: " .. #texto)
  verdad(not a.leidas.mysql_connection_string, "no lee convars de base de datos")
  io.write("      ", #texto, " bytes por hora\n")
end)

prueba("sin historial o sin que Huddle lo pida no manda horas ni lee /perf/ cada cuarto de hora", function()
  local a = abrir({ historial = false })
  correr(a, 3700 * 1000)
  igual(#de(a, "sonhist"), 0)
  local n = 0
  for _, p in ipairs(a.peticiones) do if p.url:find("/perf/", 1, true) then n = n + 1 end end
  verdad(n <= 1, "lecturas de perf " .. n)
  local b = abrir({ conecta = false })
  b.conectar(nil)
  correr(b, 3700 * 1000)
  igual(#de(b, "sonhist"), 0)
end)

prueba("PS-45: con Huddle caído 3 h, las horas llegan al volver y ninguna se repite", function()
  local a = abrir()
  correr(a, 3600 * 1000 + 300 * 1000)
  igual(#de(a, "sonhist"), 1)
  a.caido = true
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado", "cierre")
  correr(a, 3 * 3600 * 1000)
  a.conectar(true)
  correr(a, 400 * 1000)
  local vistas = {}
  for _, m in ipairs(de(a, "sonhist")) do
    for _, h in ipairs(m.hs or {}) do
      verdad(not vistas[h.h], "hora repetida")
      vistas[h.h] = true
    end
  end
  for i = 0, 3 do verdad(vistas[EPOCA // 3600 + i], "falta la hora " .. i) end
end)

prueba("sin acuse lo vuelve a mandar cada vez más espaciado y no pierde nada", function()
  local a = abrir()
  a.sinAcuse = true
  correr(a, 2 * 3600 * 1000 - 1000)
  local n = #de(a, "sonhist")
  verdad(n >= 3 and n <= 9, "reintentos " .. n)
  a.sinAcuse = false
  correr(a, 1000 * 1000)
  local m = de(a, "sonhist")
  igual(m[#m].hs[1].h, EPOCA // 3600)
  local antes = #m
  correr(a, 300 * 1000)
  igual(#de(a, "sonhist"), antes)
end)

prueba("PS-46: un reinicio cierra la sesión y abre otra, también si huddle se reinicia solo no", function()
  local a = abrir()
  correr(a, 2 * 3600 * 1000 + 600 * 1000)
  tirar(a, 400)
  correr(a, 900 * 1000)
  a.nacio = 60
  Arnes.reiniciar(a, RAIZ)
  cargar(a)
  a.conectar(true)
  correr(a, 3600 * 1000)
  for _, m in ipairs(de(a, "sonhist")) do igual(m.ss, nil, "misma sesión") end
  local ultima = de(a, "sonhist")
  igual(ultima[#ultima].hs[1].s.at, 1, "el atasco de antes de reiniciar huddle")
  igual(ultima[#ultima].hs[1].s.mi, 4000)
  a.nacio = a.reloj // 1000
  Arnes.reiniciar(a, RAIZ, true)
  cargar(a)
  a.conectar(true)
  correr(a, 200 * 1000)
  local cerradas = nil
  for _, m in ipairs(de(a, "sonhist")) do cerradas = cerradas or m.ss end
  verdad(cerradas and #cerradas == 1, "sesión cerrada")
  verdad(math.abs(cerradas[1].i - EPOCA) <= 2)
end)

prueba("PS-46: 200 MB por hora durante 5 h marca la subida; el arranque, el vaivén y 100 MB por hora no", function()
  local function sesion(mb)
    local x = {}
    for m = 30, 30 + 5 * 60, 15 do x = Huddle.diagnostico.trepar(x, m * 60, mb(m / 60)) end
    return x.fu
  end
  igual(sesion(function(h) return 4000 + 200 * h end), true)
  igual(sesion(function(h) return 4000 + 100 * h end), false)
  igual(sesion(function(h) return math.floor(4000 + (h > 1 and 3000 or 3000 * h)) end), false)
  igual(sesion(function(h) return 4000 + (h % 2) * 700 end), false)
  local x = {}
  for m = 30, 30 + 5 * 60, 15 do x = Huddle.diagnostico.trepar(x, m * 60, 4000 + 200 * m // 60) end
  igual(x.fu, true)
  igual(Huddle.diagnostico.trepar(x, 21000, 4500).fu, false, "si baja después, no")
  x = {}
  for m = 30, 30 + 5 * 60, 15 do x = Huddle.diagnostico.trepar(x, m * 60, 4000 + 200 * m // 60) end
  x = Huddle.diagnostico.trepar(x, 20700, 4900)
  igual(x.fu, true, "un respiro no la quita")
  igual(x.pico, 5100, "el pico no baja con el respiro")
  igual(Huddle.diagnostico.trepar(x, 21600, 4750).fu, false, "si baja en dos veces, tampoco")
end)

prueba("un atasco sale con lo de los 30 s de antes, y los seguidos van juntos", function()
  local a = abrir({ historial = false })
  correr(a, 400 * 1000)
  Arnes.disparar(a, "onResourceStop", nil, "cobalto_tiendas")
  Arnes.disparar(a, "onResourceStart", nil, "cobalto_tiendas")
  correr(a, 5000)
  for f = 1, 3 do Arnes.disparar(a, "playerDropped", f, "Exiting") end
  tirar(a, 400)
  correr(a, 3000)
  tirar(a, 700)
  correr(a, 1000 * 1000)
  local m = de(a, "sonhist")
  igual(#m, 1)
  igual(#m[1].at, 1)
  local x = m[1].at[1]
  igual(x.ms, 700)
  igual(x.n, 2)
  igual(m[1].hs, nil)
  local vistos = {}
  for _, s in ipairs(x.an) do vistos[s[1]] = s end
  igual(vistos[4][4], 3, "salen tres")
  igual(vistos[1][3], "cobalto_tiendas")
  igual(vistos[0][3], "cobalto_tiendas")
end)

prueba("sin nadie mirando los atascos van como mucho cada 15 min; mirando, cada minuto", function()
  local a = abrir({ historial = false })
  for _ = 1, 50 do
    correr(a, 70 * 1000)
    tirar(a, 300)
  end
  local solo = #de(a, "sonhist")
  verdad(solo <= 4, "solo " .. solo)
  a.recibir({ t = "sonmira" })
  a.sondas = {}
  for _ = 1, 5 do
    correr(a, 70 * 1000)
    tirar(a, 300)
  end
  local mirando = #de(a, "sonhist")
  verdad(mirando >= 4 and mirando <= 6, "mirando " .. mirando)
end)

prueba("el cambio de versión de un recurso queda en su hora", function()
  local a = abrir()
  correr(a, 3700 * 1000)
  a.recursos.cobalto_tiendas.version = "1.5.0"
  Arnes.disparar(a, "onResourceStart", nil, "cobalto_tiendas")
  correr(a, 2 * 3600 * 1000)
  local hallado = nil
  for _, m in ipairs(de(a, "sonhist")) do for _, h in ipairs(m.hs or {}) do for _, x in ipairs(h.c or {}) do
    verdad(not hallado, "una sola vez")
    hallado = x
  end end end
  igual(hallado and table.concat({ hallado[1], hallado[2], hallado[3] }, " "), "cobalto_tiendas 1.4.0 1.5.0")
end)

prueba("los errores se agrupan, van una vez por hora si nadie mira y nunca más de 200 grupos por hora", function()
  local a = abrir({ historial = false, convars = { huddle_sonda_registro = "auto" } })
  local n = 0
  a.manejadores["huddle:sonda:registro"] = nil
  AddEventHandler("huddle:sonda:registro", function(ruta)
    igual(ruta, "auto")
    n = n + 1
    TriggerEvent("huddle:sonda:errores", "lee", Arnes.json.encode({ { "cobalto_tiendas", 0, "attempt to index a nil value (field 'precio') " .. n, 3, os.time(), os.time() } }))
  end)
  correr(a, 3500 * 1000)
  local m = de(a, "sonhist")
  verdad(#m <= 2, "mensajes " .. #m)
  correr(a, 3600 * 1000)
  m = de(a, "sonhist")
  local veces = 0
  for _, x in ipairs(m) do
    igual(x.rg, "lee")
    for _, g in ipairs(x.er or {}) do veces = veces + g[4] end
  end
  verdad(veces >= 150, "veces " .. veces)
  local b = abrir({ historial = false, convars = { huddle_sonda_registro = "auto" } })
  b.recibir({ t = "sonmira" })
  local k = 0
  AddEventHandler("huddle:sonda:registro", function()
    local lista = {}
    for _ = 1, 30 do
      k = k + 1
      lista[#lista + 1] = { "r" .. k, 0, "fallo", 1, os.time(), os.time() }
    end
    TriggerEvent("huddle:sonda:errores", "lee", Arnes.json.encode(lista))
  end)
  correr(b, 3500 * 1000)
  local salen = 0
  for _, x in ipairs(de(b, "sonhist")) do salen = salen + #(x.er or {}) end
  verdad(salen <= 200 and salen > 100, "grupos " .. salen)
end)

prueba("los errores de oxmysql pasan por la limpieza de Node y con tope por minuto", function()
  local a = abrir({ historial = false })
  local pedidos = {}
  AddEventHandler("huddle:sonda:limpia", function(de_, m) pedidos[#pedidos + 1] = { de_, m } end)
  for _ = 1, 100 do Arnes.disparar(a, "oxmysql:error", nil, { resource = "cobalto_tiendas", message = "Unknown column 'precio'", query = "SELECT", parameters = { "license:abc" } }) end
  igual(#pedidos, 30)
  igual(pedidos[1][1], "cobalto_tiendas")
  Arnes.disparar(a, "oxmysql:error", nil, "raro")
end)

local function orden(a, d, id)
  local o = { id = id or "0011223344556677", tipo = "medir", d = Arnes.json.encode(d), e = os.time() * 1000, c = os.time() * 1000 + 30000 }
  o.firma = Huddle.hmac(KO, Huddle.ordenes.texto("AbCdEfGhIjKl", o))
  a.recibir({ t = "orden", o = o })
end

local function resultado(a, id)
  for i = #a.enviados, 1, -1 do
    local m = a.enviados[i]
    if m.t == "resultado" and m.id == (id or "0011223344556677") then return m.estado, m.detalle end
  end
end

local function medible(o)
  o = o or {}
  local a = abrir({ historial = false, convars = { huddle_sonda_medir = o.medir or "1" } })
  local ejecutar = ExecuteCommand
  ExecuteCommand = function(x)
    ejecutar(x)
    if x:find("^profiler record %d") then
      a.grabando = not o.noGraba
      CreateThread(function()
        Wait(tonumber(x:match("%d+")) * 50)
        a.grabando = false
      end)
    end
  end
  AddEventHandler("huddle:sonda:traza", function(id)
    if o.mudo then return end
    CreateThread(function()
      Wait(1000)
      TriggerEvent("huddle:sonda:resumen", id, o.fallo and "" or '{"f":200}', o.fallo or "")
    end)
  end)
  return a
end

prueba("medir graba, guarda, resume y manda el resultado; solo órdenes de la lista", function()
  local a = medible()
  a.ordenes = {}
  orden(a, { s = 10, por = "La dueña" })
  igual(resultado(a), "hecho")
  correr(a, 20000)
  igual(a.ordenes[1], "profiler record 200")
  igual(a.ordenes[2], 'profiler save "/srv/fx/resources/huddle/medida-huddle.bin"')
  igual(#a.ordenes, 2)
  local m = de(a, "sonmed")
  igual(#m, 1)
  igual(m[1].id, "0011223344556677")
  igual(m[1].m.f, 200)
  verdad(table.concat(a.impresos, "\n"):find("La dueña ha pedido medir", 1, true) or table.concat(a.impresos, "\n"):find("La dueña asked", 1, true), "línea en la consola")
end)

prueba("PS-32: no mide si ya graba, si hace menos de 10 min, sin la línea, sin la ACE, en un atasco o lleno", function()
  local a = medible()
  a.grabando = true
  orden(a, { s = 10 })
  igual(select(2, resultado(a)), "grabando")
  a.grabando = false
  orden(a, { s = 10 }, "0011223344556601")
  igual(resultado(a, "0011223344556601"), "hecho")
  orden(a, { s = 10 }, "0011223344556602")
  igual(select(2, resultado(a, "0011223344556602")), "ocupado")
  correr(a, 60000)
  orden(a, { s = 10 }, "0011223344556603")
  igual(select(2, resultado(a, "0011223344556603")), "pronto")
  correr(a, 600000)
  orden(a, { s = 10 }, "0011223344556604")
  igual(resultado(a, "0011223344556604"), "hecho")
  local b = medible({ medir = "0" })
  orden(b, { s = 10 })
  igual(select(2, resultado(b)), "medir")
  local c = medible()
  c.sinAce = true
  orden(c, { s = 10 })
  igual(select(2, resultado(c)), "ace")
  local d = medible()
  tirar(d, 500)
  orden(d, { s = 10 })
  igual(select(2, resultado(d)), "atasco")
  local e = medible()
  for f = 1, 60 do e.dentro[f] = true end
  orden(e, { s = 10 })
  igual(select(2, resultado(e)), "lleno")
  orden(e, { s = 10, conf = true }, "0011223344556605")
  igual(resultado(e, "0011223344556605"), "hecho")
  local g = medible()
  for i, s in ipairs({ 11, "10; quit", -1, 1e9 }) do
    local id = ("00112233445567%02x"):format(i)
    orden(g, { s = s }, id)
    igual(select(2, resultado(g, id)), "datos")
  end
  igual(#g.ordenes, 0)
end)

prueba("si no graba, no se puede leer o Node no contesta, lo dice", function()
  local function caso(o, espera, fallo)
    local a = medible(o)
    orden(a, { s = 10 })
    correr(a, espera)
    local m = de(a, "sonmed")
    igual(#m, 1)
    igual(m[1].f, fallo)
  end
  caso({ noGraba = true }, 5000, "no_graba")
  caso({ fallo = "grande" }, 20000, "grande")
  caso({ mudo = true }, 90000, "no_legible")
  local a = medible()
  a.ruta = '/srv/"; quit'
  orden(a, { s = 10 })
  correr(a, 1000)
  igual(#a.ordenes, 0)
end)

prueba("al quitar el permiso o la línea se para y borra lo guardado", function()
  local a = abrir()
  correr(a, 1000 * 1000)
  verdad(a.kvp["huddle:diagnostico"])
  a.recibir({ t = "permisos", panel = true, ordenes = true, rendimiento = false, nombre = "x" })
  igual(a.kvp["huddle:diagnostico"], nil)
  a.sondas = {}
  correr(a, 3700 * 1000)
  igual(#a.sondas, 0)
end)

prueba("un fallo dentro no para la moderación y a los tres se apaga solo", function()
  local a = abrir()
  local gente = GetNumPlayerIndices
  GetNumPlayerIndices = function()
    if debug.getinfo(2, "S").source:find("diagnostico.lua", 1, true) then error("roto") end
    return gente()
  end
  correr(a, 10000)
  igual(Huddle.diagnostico.actual.rota, true)
  local n = #a.impresos
  correr(a, 10000)
  igual(#a.impresos, n)
end)

local REGLAS = { atascos = { 5, 10 }, lento = { 75 }, memoria = { 6 }, errores = { 50 }, nuevo = {}, recurso = {}, salida = { 30 } }

local function vigilado(o)
  o = o or {}
  local a = abrir({ historial = false, convars = o.convars })
  local m = o.ajuste or {}
  m.t, m.h, m.al = "sonfija", o.historial == true, o.reglas or REGLAS
  a.recibir(m)
  a.ajuste = m
  correr(a, 200 * 1000)
  a.sondas = {}
  return a
end

local function alertas(a)
  local r = {}
  for _, m in ipairs(de(a, "sonhist")) do for _, x in ipairs(m.al or {}) do r[#r + 1] = x end end
  return r
end

prueba("PS-47: cinco atascos en 10 min son un solo aviso, y la bajada llega tras 15 min de calma", function()
  local a = vigilado()
  for _ = 1, 4 do
    tirar(a, 300)
    correr(a, 20 * 1000)
  end
  correr(a, 70 * 1000)
  igual(#alertas(a), 0, "con cuatro, nada")
  for _ = 1, 6 do
    tirar(a, 400)
    correr(a, 20 * 1000)
  end
  correr(a, 120 * 1000)
  local x = alertas(a)
  igual(#x, 1)
  igual(table.concat({ x[1][1], x[1][2], x[1][4], x[1][5] }, " "), "0 0 5 400")
  correr(a, 20 * 60 * 1000)
  igual(#alertas(a), 1, "aún en calma")
  correr(a, 8 * 60 * 1000)
  x = alertas(a)
  igual(#x, 2)
  igual(x[2][1] .. " " .. x[2][2], "0 1")
  for _ = 1, 8 do
    tirar(a, 400)
    correr(a, 20 * 1000)
  end
  correr(a, 70 * 1000)
  igual(#alertas(a), 2, "sin otra subida hasta pasar la calma")
end)

prueba("apagadas de serie: sin reglas no sale ninguna alerta ni se mide la memoria", function()
  local a = vigilado({ reglas = {} })
  for _ = 1, 20 do tirar(a, 400) end
  correr(a, 1200 * 1000)
  igual(#alertas(a), 0)
  igual(next(Huddle.diagnostico.actual.vistas), nil)
end)

prueba("memoria, servidor lento y errores suben una vez cada uno", function()
  local a = vigilado({ reglas = { memoria = { 6 } } })
  a.memoria = 7000
  correr(a, 400 * 1000)
  local x = alertas(a)
  igual(#x, 1)
  igual(x[1][1] .. " " .. x[1][2] .. " " .. x[1][4], "2 0 7000")
  a.memoria = 4000
  correr(a, 25 * 60 * 1000)
  igual(#alertas(a), 2)
  local b = vigilado({ reglas = { lento = { 75 } } })
  local hasta = b.reloj + 700 * 1000
  while b.reloj < hasta do Arnes.paso(b, 90) end
  x = alertas(b)
  igual(#x, 1)
  igual(x[1][1] .. " " .. x[1][4], "1 90")
  local d = vigilado({ reglas = { errores = { 50 } } })
  for i = 1, 6 do
    TriggerEvent("huddle:sonda:errores", "lee", Arnes.json.encode({ { i % 3 == 0 and "radio" or "cobalto_tiendas", 0, "fallo " .. i, 10, os.time(), os.time() } }))
    correr(d, 2000)
  end
  correr(d, 130 * 1000)
  x = alertas(d)
  igual(#x, 1)
  igual(x[1][1] .. " " .. x[1][4] .. " " .. x[1][6], "3 60 cobalto_tiendas")
end)

prueba("un recurso tocado desde fuera avisa; desde Huddle, no; y la gente que se va de golpe también avisa", function()
  local a = vigilado({ reglas = { recurso = {} } })
  Huddle.diagnostico.actual.pedido("chat")
  Arnes.disparar(a, "onResourceStop", nil, "chat")
  Arnes.disparar(a, "onResourceStart", nil, "chat")
  correr(a, 120 * 1000)
  igual(#alertas(a), 0)
  Arnes.disparar(a, "onResourceStop", nil, "cobalto_tiendas")
  Arnes.disparar(a, "onResourceStart", nil, "cobalto_tiendas")
  Arnes.disparar(a, "onResourceStop", nil, "chat")
  correr(a, 120 * 1000)
  local x = alertas(a)
  igual(#x, 1)
  igual(table.concat({ x[1][1], x[1][2], x[1][4], x[1][5], x[1][6] }, " "), "5 2 2 1 cobalto_tiendas")
  local b = vigilado({ reglas = { salida = { 30 } } })
  for f = 1, 40 do b.dentro[f] = true end
  correr(b, 70 * 1000)
  for f = 1, 15 do b.dentro[f] = nil end
  correr(b, 130 * 1000)
  x = alertas(b)
  igual(#x, 1)
  igual(x[1][1] .. " " .. x[1][4] .. " " .. x[1][5], "6 40 25")
  for f = 16, 35 do b.dentro[f] = nil end
  correr(b, 130 * 1000)
  igual(#alertas(b), 1, "no se repite antes de 15 min")
end)

prueba("con Huddle caído la alerta espera y llega una vez; al reiniciar huddle no se pierde la bajada", function()
  local a = vigilado()
  a.caido = true
  for _ = 1, 6 do
    tirar(a, 400)
    correr(a, 10 * 1000)
  end
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado", "cierre")
  correr(a, 200 * 1000)
  a.conectar(nil)
  a.recibir(a.ajuste)
  correr(a, 130 * 1000)
  igual(#alertas(a), 1)
  Arnes.disparar(a, "onResourceStop", nil, "huddle")
  a.manejadores, a.hilos = {}, {}
  cargar(a)
  a.conectar(nil)
  a.recibir(a.ajuste)
  correr(a, 30 * 60 * 1000)
  local x = alertas(a)
  igual(#x, 1)
  igual(x[1][1] .. " " .. x[1][2], "0 1")
end)

local function programable(o)
  local a = medible(o)
  a.ordenes = {}
  local minuto = os.time() // 60 % 1440
  a.recibir({ t = "sonfija", h = false, al = {}, fr = { (minuto + (o and o.en or 5)) % 1440, (minuto + 65) % 1440, 10 } })
  return a
end

prueba("la medición programada sale una vez al día, en su franja y con poca gente", function()
  local a = programable()
  correr(a, 200 * 1000)
  igual(#a.ordenes, 0, "antes de la franja")
  correr(a, 400 * 1000)
  igual(a.ordenes[1], "profiler record 200")
  local m = de(a, "sonmed")
  igual(#m, 1)
  igual(m[1].id, ("0"):rep(16))
  correr(a, 3600 * 1000)
  igual(#de(a, "sonmed"), 1)
  local b = programable({ en = 0 })
  for f = 1, 40 do b.dentro[f] = true end
  correr(b, 600 * 1000)
  igual(#b.ordenes, 0, "con más de la mitad de las plazas")
  local d = programable({ en = 0, medir = "0" })
  correr(d, 600 * 1000)
  igual(#d.ordenes, 0, "sin la línea de medir")
  igual(Huddle.diagnostico.enFranja({ 1380, 120 }, 30), true)
  igual(Huddle.diagnostico.enFranja({ 1380, 120 }, 600), false)
end)

prueba("medir las funciones de un recurso usa su orden fija, y un nombre raro no llega a la consola", function()
  local a = medible()
  a.ordenes = {}
  for i, r in ipairs({ "no_existe", "huddle", "chat; quit", "chat 9", "", 7, "chat\nquit" }) do
    local id = ("00112233445568%02x"):format(i)
    orden(a, { s = 10, r = r }, id)
    igual(select(2, resultado(a, id)), "recurso", tostring(r))
  end
  igual(#a.ordenes, 0)
  local ejecutar = ExecuteCommand
  ExecuteCommand = function(x)
    if x:find("^profiler resource ") then
      a.grabando = true
      CreateThread(function()
        Wait(10000)
        a.grabando = false
      end)
    end
    ejecutar(x)
  end
  orden(a, { s = 10, r = "cobalto_tiendas" })
  igual(resultado(a), "hecho")
  correr(a, 20000)
  igual(a.ordenes[1], "profiler resource cobalto_tiendas 200")
  igual(#de(a, "sonmed"), 1)
end)

local function pedir(a, o)
  o = o or {}
  local r = { cabeceras = nil }
  a.http({ path = o.path or "/metricas", method = o.method or "GET", headers = o.headers or {}, address = o.address or "203.0.113.9:50111" }, {
    writeHead = function(c, h) r.codigo, r.cabeceras = c, h end,
    send = function(x) r.texto = x end
  })
  return r
end

prueba("PS-52: la salida a Prometheus no contesta sin la línea, sin testigo o con uno malo", function()
  local testigo = "hgme_" .. string.rep("a", 43)
  local function con(convar, mt)
    local a = abrir({ convars = { huddle_sonda_metricas = convar } })
    a.recibir({ t = "sonfija", h = true, al = {}, mt = mt })
    correr(a, 1000 * 1000)
    return a
  end
  local bueno = { headers = { authorization = "Bearer " .. testigo } }
  local sin = con(nil, "x")
  local huella = Huddle.sha256(testigo)
  sin = con(nil, huella)
  igual(pedir(sin, bueno).codigo, 404)
  igual(pedir(con("1", nil), bueno).codigo, 404)
  local a = con("1", huella)
  igual(pedir(a).codigo, 401)
  igual(pedir(a, { headers = { Authorization = "Bearer hgme_malo" } }).codigo, 401)
  igual(pedir(a, { path = "/metricas?testigo=" .. testigo }).codigo, 404)
  igual(pedir(a, { method = "POST", headers = bueno.headers }).codigo, 404)
  correr(a, 1000)
  local r = pedir(a, bueno)
  igual(r.codigo, 200)
  for _, x in ipairs({ "huddle_players 0", "huddle_hitches_total 0", 'huddle_entities{type="object"} 3', "huddle_memory_megabytes 4000", 'huddle_tick_interval_milliseconds{quantile="0.95"} 50' }) do verdad(r.texto:find(x, 1, true), "falta " .. x .. "\n" .. r.texto) end
  for _ = 1, 10 do r = pedir(a, bueno) end
  igual(r.codigo, 429)
  correr(a, 1000)
  local ajeno = "hgme_" .. string.rep("b", 43)
  for _ = 1, 50 do igual(pedir(a).codigo, 401) end
  for _ = 1, 50 do igual(pedir(a, { headers = { authorization = "Bearer corto" } }).codigo, 401) end
  for k = 1, 20 do r = pedir(a, { headers = { authorization = "Bearer " .. ajeno }, address = "198.51.100.7:" .. (40000 + k) }) end
  igual(r.codigo, 429, "quien prueba testigos se frena")
  igual(pedir(a, bueno).codigo, 200, "un extraño no gasta el límite del lector")
  correr(a, 1000)
  igual(pedir(a, { headers = { authorization = "Bearer " .. ajeno }, address = "198.51.100.7:40000" }).codigo, 401)
  for _, x in pairs(a.kvp) do verdad(not tostring(x):find(testigo, 1, true), "el testigo no se guarda") end
  a.recibir({ t = "sonfija", h = true, al = {} })
  correr(a, 2000)
  igual(pedir(a, bueno).codigo, 404, "anulado")
end)

prueba("coste por tick", function()
  local a = abrir()
  local antes = os.clock()
  local n = 20000
  for _ = 1, n do Arnes.paso(a, 50) end
  local con = os.clock() - antes
  local b = abrir({ conecta = false })
  antes = os.clock()
  for _ = 1, n do Arnes.paso(b, 50) end
  local sin = os.clock() - antes
  local coste = (con - sin) * 1000 / n
  io.write(("      %.4f ms de más por vuelta\n"):format(coste))
  verdad(coste < 0.05, "coste " .. coste)
end)

io.write(("\n%d pruebas, %d fallos\n"):format(total, fallos))
os.exit(fallos == 0 and 0 or 1)
