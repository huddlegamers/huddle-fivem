local aqui = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = aqui .. "/?.lua;" .. package.path
local Arnes = require("arnes")
local RAIZ = arg[1] or aqui .. "/../huddle"

local fallos, total = 0, 0
local function prueba(nombre, fn)
  total = total + 1
  local ok, e = pcall(fn)
  if ok then
    io.write("ok    ", nombre, "\n")
  else
    fallos = fallos + 1
    io.write("FALLO ", nombre, "\n      ", tostring(e), "\n")
  end
end

local function igual(a, b, que)
  if a ~= b then error((que or "") .. ": esperaba " .. tostring(b) .. ", llegó " .. tostring(a), 2) end
end

local function verdad(v, que)
  if not v then error(que or "esperaba verdad", 2) end
end

local CLAVE = "hgfx.01JABCDEFGHJKM.AbCdEfGhIjKl." .. string.rep("x", 43)
local BORDES = { "0.001", "0.002", "0.004", "0.006", "0.008", "0.01", "0.015", "0.02", "0.03", "0.05", "0.07", "0.1", "0.15", "0.25" }
local PERMISOS = { t = "permisos", panel = true, ordenes = true, sanciones = false, rendimiento = true, nombre = "Bahía Cobalto" }

local function perf(hilos)
  local r = { "# HELP tickTime Time spent on server ticks", "# TYPE tickTime histogram" }
  for _, nombre in ipairs({ "svNetwork", "svSync", "svMain" }) do
    local cubos = hilos[nombre]
    if cubos then
      local suma = 0
      for i = 1, 15 do suma = suma + (cubos[i] or 0) end
      r[#r + 1] = ('tickTime_count{name="%s"} %d'):format(nombre, suma)
      r[#r + 1] = ('tickTime_sum{name="%s"} 12.5'):format(nombre)
      local van = 0
      for i, le in ipairs(BORDES) do
        van = van + (cubos[i] or 0)
        r[#r + 1] = ('tickTime_bucket{name="%s",le="%s"} %d'):format(nombre, le, van)
      end
      r[#r + 1] = ('tickTime_bucket{name="%s",le="+Inf"} %d'):format(nombre, suma)
    end
  end
  return table.concat(r, "\n") .. "\n"
end

local SANO = { svMain = { [7] = 50, [8] = 40, [9] = 10 }, svNetwork = { [1] = 100 }, svSync = { [2] = 100 } }

local function abrir(o)
  o = o or {}
  local convars = { huddle_clave = CLAVE, huddle_url = "https://huddlegamers.com", sv_maxclients = "64", huddle_sonda = "1", netPort = "30120", onesync = "on", version = "FXServer-master SERVER v1.0.0.21014 linux", mysql_connection_string = "mysql://root:secreta@localhost/bahia", sv_licenseKey = "cfxk_secreta" }
  for k, v in pairs(o.convars or {}) do convars[k] = v or nil end
  local a = Arnes.nuevo({ convars = convars, servidor = function(p)
    if p.url:find("/perf/", 1, true) then
      if o.perf then return o.perf(p) end
      return 200, perf(SANO)
    end
    return 200, "{}"
  end })
  a.micro = 0
  a.leidas = {}
  Arnes.instalar(a)
  getmetatable(os).__index.microtime = function() return a.micro end
  local leer, leerEntero = GetConvar, GetConvarInt
  GetConvar = function(k, d) a.leidas[k] = true return leer(k, d) end
  GetConvarInt = function(k, d) a.leidas[k] = true return leerEntero(k, d) end
  a.vehiculos, a.peatones, a.objetos, a.listas = 120, 80, 900, 0
  local function listar(clave, coste)
    return function()
      a.listas = a.listas + 1
      a.micro = a.micro + (a.costes and a.costes[clave] or coste)
      local r = {}
      for i = 1, a[clave] do r[i] = i end
      return r
    end
  end
  GetAllVehicles, GetAllPeds, GetAllObjects = listar("vehiculos", 10), listar("peatones", 10), listar("objetos", 50)
  a.recursos = { huddle = { estado = "started", version = "1.15.0", author = "Huddle Gamers" }, chat = { estado = "started" }, cobalto_tiendas = { estado = "started", version = "1.4.0", author = "Equipo Cobalto", description = "Tiendas" }, cobalto_eventos = { estado = "stopped" }, mapa_enorme = { estado = "starting" }, _cfx_internal = { estado = "started" } }
  Huddle = nil
  if o.antes then o.antes(a) end
  Arnes.cargar(a, RAIZ, o.orden)
  if o.tras then o.tras(a) end
  a.enviados = {}
  AddEventHandler("huddle:enlace:enviar", function(x)
    local m = Arnes.json.decode(x)
    a.enviados[#a.enviados + 1] = m
    if m.t ~= "lote" then return end
    local entradas = {}
    for i, x in ipairs(m.c.entradas or {}) do entradas[i] = { f = x.f, t = "dentro", usuario = "01JUSUARIOAAAA", staff = false, prioridad = 0, grupos = {} } end
    CreateThread(function()
      Wait(50)
      TriggerEvent("huddle:enlace:recibido", Arnes.json.encode({ t = "r", n = m.n, c = { v = 1, verificacion = "verificado", ajustes = { exigir = false }, entradas = entradas } }))
    end)
  end)
  AddEventHandler("huddle:enlace:sonda", function(x)
    local m = Arnes.json.decode(x)
    a.instantes = a.instantes or {}
    a.instantes[m] = a.reloj
    a.enviados[#a.enviados + 1] = m
  end)
  if not o.sinNode then
    AddEventHandler("huddle:sonda:mide", function() TriggerEvent("huddle:sonda:medida", 6.8 * 2 ^ 30, 16 * 2 ^ 30, 8 * 2 ^ 30, 49560) end)
  end
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  a.recibir = function(m) Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode(m)) end
  a.recibir(o.permisos or PERMISOS)
  Arnes.avanzar(a, 1100)
  local aplazos = {}
  for f = 1, o.jugadores or 20 do
    aplazos[f] = Arnes.conectar(a, f, { license = "license:" .. ("%040x"):format(f) })
    a.jugadores[f].nombre, a.jugadores[f].ping = "Persona" .. f, 40 + f
  end
  for _ = 1, 40 do
    Arnes.avanzar(a, 250)
    for _, d in ipairs(aplazos) do
      if d.responder and not d.hecho then
        d.responder({ accion = "entendido" })
        d.responder = nil
      end
    end
  end
  for f = 1, o.jugadores or 20 do Arnes.unir(a, f, f) end
  Arnes.avanzar(a, 1000)
  return a
end

local function de(a, t)
  local r = {}
  for _, m in ipairs(a.enviados) do if m.t == t then r[#r + 1] = m end end
  return r
end

local function ultima(a)
  local s = de(a, "salud")
  return s[#s]
end

local function mirar(a, ms)
  a.recibir({ t = "sonmira" })
  Arnes.avanzar(a, ms or 12000)
  return a
end

prueba("sin nadie mirando no lee, no cuenta y no manda nada", function()
  local a = abrir()
  a.leidas, a.listas = {}, 0
  local antes = #a.peticiones
  Arnes.avanzar(a, 120000)
  igual(#de(a, "salud") + #de(a, "sonda"), 0)
  igual(a.listas, 0)
  verdad(not a.leidas.netPort and not a.leidas.version, "convars")
  for i = antes + 1, #a.peticiones do verdad(not a.peticiones[i].url:find("127.0.0.1", 1, true), "perf") end
end)

prueba("con alguien mirando manda la salud cada 10 s con lo que hay y nada de personas", function()
  local a = mirar(abrir(), 33500)
  igual(#de(a, "salud"), 4)
  local s = ultima(a)
  igual(s.pf, "ok")
  igual(s.ab, true)
  igual(#s.b, 60)
  igual(s.tm, 50)
  igual(s.tp, 50)
  igual(s.tn, 0)
  igual(s.u, 49560)
  igual(s.j, 20)
  igual(table.concat(s.en, " "), "120 80 900")
  igual(table.concat(s.r, " "), "3 1 1")
  igual(table.concat(s.pi, " "), "20 50 59 60")
  igual(s.m[2], 16 * 2 ^ 30)
  igual(s.cv[8], "FXServer-master SERVER v1.0.0.21014 linux")
  local crudo = Arnes.json.encode(a.enviados)
  for _, no in ipairs({ "Persona1", "license:0", "203.0.113", "secreta" }) do
    for _, m in ipairs(de(a, "salud")) do verdad(not Arnes.json.encode(m):find(no, 1, true), no) end
  end
  verdad(#Arnes.json.encode(s) < 1200, "un mensaje pequeño: " .. #Arnes.json.encode(s))
  verdad(#crudo > 0)
end)

prueba("al cerrar la pestaña, al caer el enlace o al quitar el permiso deja de trabajar", function()
  for _, cierre in ipairs({
    function(a) a.recibir({ t = "sondeja" }) end,
    function(a) Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado", "cierre") end,
    function(a) a.recibir({ t = "permisos", panel = true, ordenes = true, nombre = "Bahía Cobalto" }) end
  }) do
    local a = mirar(abrir(), 15000)
    cierre(a)
    local n, listas, hilos = #de(a, "salud"), a.listas, #a.hilos
    Arnes.avanzar(a, 60000)
    igual(#de(a, "salud"), n)
    igual(a.listas, listas)
    verdad(#a.hilos <= hilos, "sin hilos de más")
  end
end)

prueba("abrir y cerrar muchas veces no deja dos sondas a la vez", function()
  local a = abrir()
  for _ = 1, 20 do
    a.recibir({ t = "sonmira" })
    a.recibir({ t = "sondeja" })
  end
  a.recibir({ t = "sonmira" })
  a.recibir({ t = "sonmira" })
  Arnes.avanzar(a, 43500)
  verdad(#de(a, "salud") <= 6, #de(a, "salud"))
end)

prueba("apagada de serie: sin la línea lo dice y no mide; sin la función de la clave ni contesta", function()
  local a = mirar(abrir({ convars = { huddle_sonda = false } }), 30000)
  igual(#de(a, "salud"), 0)
  igual(#de(a, "sonda"), 1)
  igual(de(a, "sonda")[1].on, false)
  igual(a.listas, 0)
  local b = mirar(abrir({ permisos = { t = "permisos", panel = true, ordenes = true, nombre = "x" } }), 30000)
  igual(#de(b, "salud") + #de(b, "sonda"), 0)
end)

prueba("si se quita la línea con la pestaña abierta, para y lo dice", function()
  local a = mirar(abrir(), 12000)
  a.convars.huddle_sonda = "0"
  local n = #de(a, "salud")
  Arnes.avanzar(a, 30000)
  igual(#de(a, "salud"), n)
  local d = de(a, "sonda")
  igual(d[#d].on, false)
end)

prueba("hilos: mediana, 95 % y peor salen de la diferencia entre dos lecturas, no de lo acumulado desde el arranque", function()
  local n = 0
  local a = mirar(abrir({ perf = function()
    n = n + 1
    return 200, perf({ svMain = { [14] = 1000, [7] = 100 * n }, svNetwork = { [1] = 10 * n }, svSync = { [15] = 5, [3] = 10 * n } })
  end }), 24000)
  local s = de(a, "salud")
  igual(s[1].pf, "ok", "la primera salud ya lleva dos lecturas")
  igual(s[1].hs, 2, "la primera no cuenta lo de antes de mirar")
  igual(s[1].h[1][1], 12.5)
  igual(s[1].h[1][3], 15.0)
  igual(s[1].h[1][4], 100)
  igual(s[1].h[3][3], 4.0)
  verdad(s[2].hs > 10, s[2].hs)
  igual(s[2].h[1][2], s[1].h[1][2])
end)

prueba("hilos: con una sola lectura no se inventa nada, y un hilo que aparece tarde tampoco trae lo acumulado", function()
  local n, falta = 0, true
  local a = mirar(abrir({ perf = function()
    n = n + 1
    if n > 1 and falta then return nil end
    return 200, perf({ svMain = { [14] = 1000, [7] = 100 * n }, svSync = n > 3 and { [14] = 5000, [3] = 10 * n } or nil })
  end }), 4000)
  igual(#de(a, "salud"), 1)
  igual(ultima(a).pf, "espera")
  igual(ultima(a).h, nil)
  falta = false
  Arnes.avanzar(a, 20000)
  local s = ultima(a)
  igual(s.pf, "ok")
  igual(s.h[2], 0)
  igual(s.h[3], 0, "svSync acaba de salir")
  igual(s.h[1][3], 15.0)
end)

prueba("hilos: aunque la sonda vaya frenada y pase más de un minuto entre lecturas, siguen saliendo", function()
  local a = abrir()
  getmetatable(os).__index.microtime = function() a.micro = a.micro + 600 return a.micro end
  mirar(a, 600000)
  igual(ultima(a).fa, 8)
  igual(ultima(a).cd, 80, "dice cada cuántos segundos manda")
  igual(ultima(a).pf, "ok")
  verdad(ultima(a).hs >= 60, ultima(a).hs)
end)

prueba("hilos: con /perf/ protegido, cerrado, roto o sin puerto se dice cuál y no se inventa nada", function()
  local casos = {
    { "clave", function() return 401, "Unauthorized." end },
    { "mala", function() return 401, "Unauthorized." end, { huddle_sonda_perf = "ana:otra" } },
    { "no", function() return 0, "" end },
    { "no", function() return 404, "" end },
    { "no", function() return 200, "<html>otra cosa</html>" end },
    { "no", function() return 200, 'tickTime_count{name="svMain"} nan\ntickTime_bucket{name="svMain",le="0.05"} hola\n' end },
    { "no", function() return 200, perf(SANO) .. string.rep("x", 1048577) end },
    { "no", function() return nil end },
    { "puerto", nil, { netPort = false } }
  }
  for i, x in ipairs(casos) do
    local s = ultima(mirar(abrir({ perf = x[2], convars = x[3] }), 13500))
    igual(s.pf, x[1], "caso " .. i)
    verdad(s.h == nil and s.ab == nil, "caso " .. i)
    verdad(s.b and s.pi and s.en, "lo demás sale igual")
  end
end)

prueba("hilos: con usuario y contraseña propios los manda solo a 127.0.0.1 y nunca a Huddle", function()
  local vistos = {}
  local a = mirar(abrir({ convars = { huddle_sonda_perf = "ana:clave-larga" }, perf = function(p)
    vistos[#vistos + 1] = p
    local suya = p.cabeceras ~= nil and p.cabeceras.Authorization == "Basic YW5hOmNsYXZlLWxhcmdh"
    return suya and 200 or 401, perf(SANO)
  end }), 13000)
  igual(ultima(a).pf, "ok")
  igual(ultima(a).ab, nil)
  for _, p in ipairs(vistos) do igual(p.url, "http://127.0.0.1:30120/perf/") end
  for _, m in ipairs(a.enviados) do verdad(not Arnes.json.encode(m):find("clave-larga", 1, true)) end
end)

prueba("hilos: con la contraseña puesta en Huddle prueba sin ella al empezar y cada 5 minutos, y si le contestan avisa", function()
  local protegido, sin, con = true, 0, 0
  local a = abrir({ convars = { huddle_sonda_perf = "ana:clave-larga" }, perf = function(p)
    if p.cabeceras then con = con + 1 else sin = sin + 1 end
    return (p.cabeceras or not protegido) and 200 or 401, perf(SANO)
  end })
  mirar(a, 200000)
  igual(sin, 1)
  verdad(con >= 18, con)
  igual(ultima(a).pf, "ok")
  igual(ultima(a).ab, nil)
  protegido = false
  Arnes.avanzar(a, 130000)
  igual(sin, 2)
  igual(ultima(a).pf, "ok")
  igual(ultima(a).ab, true)
  protegido = true
  Arnes.avanzar(a, 310000)
  igual(ultima(a).ab, nil, "al protegerlo se va el aviso")
end)

prueba("hilos: no sigue redirecciones, que podrían sacar la contraseña de la máquina", function()
  for _, clave in ipairs({ false, "ana:clave-larga" }) do
    local vistos = {}
    local a = mirar(abrir({ convars = { huddle_sonda_perf = clave }, perf = function(p)
      vistos[#vistos + 1] = p
      if p.opciones == nil or p.opciones.followLocation ~= false then return 200, perf(SANO) end
      return 302, ""
    end }), 13000)
    verdad(#vistos > 0)
    igual(ultima(a).pf, "no")
    for _, p in ipairs(vistos) do igual(p.opciones.followLocation, false) end
  end
end)

prueba("un atasco de 101 a 150 ms, que ya para la sonda, también se cuenta", function()
  local a = mirar(abrir(), 12000)
  igual(ultima(a).ta, 0)
  Arnes.paso(a, 100)
  igual(#de(a, "sonda"), 1, "100 ms justos no paran")
  Arnes.paso(a, 120)
  Arnes.avanzar(a, 43000)
  igual(ultima(a).ta, 1)
  igual(ultima(a).tn, 0, "no llega a pico")
  igual(ultima(a).tp, 120)
end)

prueba("si contar atasca el servidor no sale un total a medias: sale entero, o no sale y dice por qué", function()
  local a = abrir()
  local contar = GetAllObjects
  local atasca = true
  GetAllPeds = function() if atasca then a.reloj = a.reloj + 200 a.micro = a.micro + 200000 end return contar() end
  mirar(a, 95000)
  verdad(#de(a, "salud") > 0)
  for _, s in ipairs(de(a, "salud")) do verdad(s.en == nil or #s.en == 3, "a medias") end
  igual(ultima(a).eg, "muchas", "no vuelve a contar lo que atasca")
  igual(#ultima(a).en, 3, "ya están los tres")
  local b = abrir()
  GetAllObjects = function() return nil end
  mirar(b, 45000)
  igual(ultima(b).en, nil)
end)

prueba("lo que se tarda en contar cuenta desde el más viejo de los tres", function()
  local a = abrir()
  a.costes = { objetos = 2000 }
  mirar(a, 65000)
  verdad(ultima(a).ee >= 50, ultima(a).ee)
end)

prueba("si contar los recursos atasca una vez, lo vuelve a probar tras la pausa", function()
  local a = abrir()
  local como, veces = GetResourceState, 0
  GetResourceState = function(n) if debug.getinfo(2, "S").source:find("sonda.lua", 1, true) then veces = veces + 1 end if veces == 1 then veces = 2 a.reloj = a.reloj + 120 a.micro = a.micro + 120000 end return como(n) end
  mirar(a, 45000)
  igual(table.concat(ultima(a).r, " "), "3 1 1")
  igual(ultima(a).er, nil)
end)

prueba("si no se pueden contar los recursos no dice cero: dice por qué, y no se atasca en bucle por su culpa", function()
  local a = abrir()
  local como, atasca = GetResourceState, true
  GetResourceState = function(n) if atasca and debug.getinfo(2, "S").source:find("sonda.lua", 1, true) then a.reloj = a.reloj + 120 a.micro = a.micro + 120000 end return como(n) end
  mirar(a, 200000)
  verdad(#de(a, "salud") > 10, "acaba midiendo lo demás")
  for _, s in ipairs(de(a, "salud")) do
    igual(s.r, nil)
    igual(s.er, "muchos")
  end
  local pausas = 0
  for _, d in ipairs(de(a, "sonda")) do if d.pa then pausas = pausas + 1 end end
  igual(pausas, 2)
  a.recibir({ t = "sonrec", id = "00000000000000ab" })
  Arnes.avanzar(a, 100000)
  igual(#de(a, "sonrs"), 0, "ni una lista vacía")
  atasca = false
  Arnes.avanzar(a, 330000)
  igual(table.concat(ultima(a).r, " "), "3 1 1")
  igual(ultima(a).er, nil)
end)

prueba("PS-60: con 600 recursos y 25 peticiones en 10 s, manda una lista, con calma y siempre detrás de la moderación", function()
  local a = mirar(abrir(), 12000)
  for i = 1, 595 do a.recursos[("r%04d"):format(i)] = { estado = "started", version = "1.0" } end
  Arnes.avanzar(a, 30000)
  a.enviados, a.instantes = {}, {}
  for i = 1, 25 do
    a.recibir({ t = "sonrec", id = ("%016x"):format(i) })
    Arnes.avanzar(a, 400)
  end
  local listas, van, antes = {}, {}, nil
  for _, m in ipairs(a.enviados) do
    if a.instantes[m] then
      verdad(antes == nil or a.instantes[m] - antes >= 250, "sin ráfagas")
      antes = a.instantes[m]
    end
    if m.t == "sonrs" then
      if not van[m.id] then listas[#listas + 1] = m.id end
      van[m.id] = (van[m.id] or 0) + 1
    end
  end
  igual(#listas, 1)
  igual(van[listas[1]], 6)
  Arnes.avanzar(a, 15000)
  verdad(#de(a, "sonrs") <= 12, "la última pedida, y ya")
  for _, ocupado in ipairs({
    function(si) Huddle.estado.enEnvio = si and { n = -1 } or nil end,
    function(si) Huddle.estado.san.cola = si and { { q = "x" } } or {} end,
    function(si) Huddle.estado.staff.enviando = si and { n = -1, f = {}, desde = GetGameTimer() } or nil end,
    function(si) Huddle.estado.frenoHasta = si and GetGameTimer() + 5000 or 0 end
  }) do
    Arnes.avanzar(a, 16000)
    ocupado(true)
    a.enviados, a.instantes = {}, {}
    a.recibir({ t = "sonrec", id = "00000000000000ff" })
    a.recibir({ t = "sonmira" })
    Arnes.avanzar(a, 3000)
    igual(#de(a, "sonrs") + #de(a, "salud") + #de(a, "sonda"), 0, "espera a la moderación")
    ocupado(false)
    Arnes.avanzar(a, 8000)
    igual(#de(a, "sonrs"), 6)
    verdad(#de(a, "salud") > 0 and #de(a, "sonda") > 0)
  end
end)

prueba("lo más que puede mandar son 4 por segundo, y al reconectar no suelta lo que tenía en cola", function()
  local a = mirar(abrir(), 12000)
  for i = 1, 2000 do a.recursos[("r%04d"):format(i)] = { estado = "started", version = "1.0" } end
  Arnes.avanzar(a, 30000)
  a.enviados, a.instantes = {}, {}
  local desde = a.reloj
  for i = 1, 600 do
    if i % 20 == 0 then
      Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado", "cierre")
      Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
      a.recibir(PERMISOS)
    end
    a.recibir({ t = "sonmira" })
    a.recibir({ t = "sonrec", id = ("%016x"):format(i) })
    Arnes.avanzar(a, 500)
  end
  local cuando = {}
  for _, m in ipairs(a.enviados) do if a.instantes[m] then cuando[#cuando + 1] = a.instantes[m] end end
  local peor, primero = 0, 1
  for i, t in ipairs(cuando) do
    while t - cuando[primero] >= 10000 do primero = primero + 1 end
    peor = math.max(peor, i - primero + 1)
    if i > 1 then verdad(t - cuando[i - 1] >= 250, "sin ráfagas: " .. t - cuando[i - 1]) end
  end
  io.write(("      %d mensajes en %d s; como mucho %d en 10 s\n"):format(#cuando, (a.reloj - desde) / 1000, peor))
  verdad(#cuando > 100, "la prueba aprieta: " .. #cuando)
  verdad(peor <= 41, peor)
end)

prueba("PS-30: con un atasco de más de 100 ms la sonda deja de trabajar 30 s, y luego sigue", function()
  local a = mirar(abrir(), 12000)
  local salud, listas, pedidas = #de(a, "salud"), a.listas, #a.peticiones
  Arnes.paso(a, 160)
  local avisos = de(a, "sonda")
  igual(avisos[#avisos].pa, 30)
  igual(avisos[#avisos].ms, 160)
  local quieto = a.reloj
  while a.reloj - quieto < 29900 do Arnes.paso(a, 50) end
  igual(#de(a, "salud"), salud)
  igual(a.listas, listas)
  for i = pedidas + 1, #a.peticiones do verdad(not a.peticiones[i].url:find("/perf/", 1, true)) end
  Arnes.avanzar(a, 12000)
  verdad(#de(a, "salud") > salud, "vuelve")
  igual(ultima(a).tp, 160)
  igual(ultima(a).tn, 1)
end)

local function pausas(a, desde)
  local r = {}
  for i = (desde or 0) + 1, #a.enviados do if a.enviados[i].t == "sonda" then r[#r + 1] = a.enviados[i] end end
  return r
end

prueba("B1: si otra persona abre Servidor en plena pausa, contesta con lo que queda y no como si ya hubiera acabado", function()
  local a = mirar(abrir(), 12000)
  Arnes.paso(a, 160)
  Arnes.avanzar(a, 10000)
  local van, salud = #a.enviados, #de(a, "salud")
  a.recibir({ t = "sonmira" })
  Arnes.avanzar(a, 1000)
  local d = pausas(a, van)
  igual(#d, 1)
  igual(d[1].pa, 20)
  igual(d[1].ms, 160)
  igual(d[1].on, true)
  Arnes.avanzar(a, 18500)
  igual(#de(a, "salud"), salud, "no mide antes de tiempo")
end)

prueba("B1: el aviso de pausa que espera en la cola no se pisa, y una salud de antes no sale detrás", function()
  local a = mirar(abrir(), 12000)
  Huddle.estado.frenoHasta = GetGameTimer() + 15000
  Arnes.avanzar(a, 11000)
  local van, salud = #a.enviados, #de(a, "salud")
  Arnes.paso(a, 160)
  a.recibir({ t = "sonmira" })
  Arnes.avanzar(a, 1000)
  igual(#pausas(a, van), 0, "la moderación va antes")
  Arnes.avanzar(a, 8000)
  local d = pausas(a, van)
  igual(#d, 1)
  igual(d[1].ms, 160)
  verdad(d[1].pa >= 24 and d[1].pa <= 29, d[1].pa)
  igual(#de(a, "salud"), salud, "la de antes del atasco se tira")
end)

prueba("B1: tras la pausa, la primera salud ya está medida después", function()
  local a = mirar(abrir(), 12000)
  local antes = ultima(a)
  igual(antes.j, 20)
  a.vehiculos = 7
  Arnes.paso(a, 160)
  local van, desde = #de(a, "salud"), a.reloj
  while #de(a, "salud") == van do
    Arnes.paso(a, 50)
    verdad(a.reloj - desde < 40000, "vuelve")
  end
  verdad(a.reloj - desde >= 33000, "deja 3 s para volver a medir: " .. a.reloj - desde)
  igual(ultima(a).en[1], 7, "lo ha vuelto a contar")
end)

prueba("B1: cerrar y volver a abrir la pestaña en plena pausa no vuelve a medir antes de tiempo", function()
  local a = mirar(abrir(), 12000)
  Arnes.paso(a, 160)
  local desde = a.reloj
  Arnes.avanzar(a, 5000)
  a.recibir({ t = "sondeja" })
  Arnes.avanzar(a, 1000)
  local van, salud, listas, pedidas = #a.enviados, #de(a, "salud"), a.listas, #a.peticiones
  a.recibir({ t = "sonmira" })
  while a.reloj - desde < 29900 do Arnes.paso(a, 50) end
  igual(pausas(a, van)[1].pa, 24)
  igual(#de(a, "salud"), salud)
  igual(a.listas, listas)
  for i = pedidas + 1, #a.peticiones do verdad(not a.peticiones[i].url:find("/perf/", 1, true)) end
  Arnes.avanzar(a, 5000)
  verdad(#de(a, "salud") > salud, "y luego sigue")
  van = #a.enviados
  a.recibir({ t = "sonmira" })
  igual(pausas(a, van)[1].pa, nil, "acabada, ya no dice pausa")
end)

prueba("una lista nueva sustituye a las partes de la anterior que esperan en la cola", function()
  local a = mirar(abrir(), 12000)
  for i = 1, 595 do a.recursos[("r%04d"):format(i)] = { estado = "started", version = "1.0" } end
  Arnes.avanzar(a, 30000)
  a.recibir({ t = "sonrec", id = "00000000000000a1" })
  Arnes.avanzar(a, 1000)
  local ya = #de(a, "sonrs")
  verdad(ya >= 1 and ya < 6, ya)
  Huddle.estado.frenoHasta = GetGameTimer() + 20000
  Arnes.avanzar(a, 10000)
  a.recibir({ t = "sonrec", id = "00000000000000a2" })
  Arnes.avanzar(a, 15000)
  local cuantas = {}
  for _, m in ipairs(de(a, "sonrs")) do cuantas[m.id] = (cuantas[m.id] or 0) + 1 end
  igual(cuantas["00000000000000a1"], ya, "lo viejo no sale")
  igual(cuantas["00000000000000a2"], 6)
end)

prueba("una lista que falla se intenta dos veces y se deja, sin apagar la sonda", function()
  local a = mirar(abrir(), 12000)
  local real, veces = GetResourceMetadata, 0
  GetResourceMetadata = function() veces = veces + 1 error("sin metadatos") end
  a.recibir({ t = "sonrec", id = "00000000000000ab" })
  Arnes.avanzar(a, 60000)
  igual(veces, 2)
  igual(#de(a, "sonrs"), 0)
  local d = de(a, "sonda")
  igual(d[#d].rota, false)
  GetResourceMetadata = real
  a.recibir({ t = "sonrec", id = "00000000000000ac" })
  Arnes.avanzar(a, 16000)
  igual(#de(a, "sonrs"), 1)
end)

prueba("PS-30: si el servidor va siempre atascado, manda como mucho dos mensajes cada 30 s y casi no trabaja", function()
  local a = abrir()
  a.recibir({ t = "sonmira" })
  local listas = a.listas
  for _ = 1, 1000 do Arnes.paso(a, 200) end
  verdad(#de(a, "salud") <= 7, #de(a, "salud"))
  verdad(#de(a, "sonda") <= 9, #de(a, "sonda"))
  verdad(a.listas - listas <= 7 * 3, "casi nada de trabajo")
end)

prueba("ningún trozo pasa de 1 ms aunque haya 2.000 jugadores y 2.000 recursos", function()
  local a = abrir({ jugadores = 0 })
  for f = 1, 2000 do a.jugadores[f] = { ids = {}, vivo = true, nombre = "x", ping = f % 300 } end
  Huddle.sonda.actual = nil
  local lista = {}
  for f = 1, 2000 do lista[f] = f end
  local enviados = {}
  Huddle.sonda.montar({ T = Huddle.textos("es"), recurso = "huddle", libre = function() return true end, enviar = function(m) enviados[#enviados + 1] = m end, ahorro = function() return false end, jugadores = function() return lista end })
  a.recursos = {}
  for i = 1, 2000 do a.recursos[("r%04d"):format(i)] = { estado = "started", version = "1.0" } end
  for _, n in ipairs({ "GetPlayerPing", "GetResourceState", "GetResourceMetadata" }) do
    local real = _G[n]
    _G[n] = function(...) a.micro = a.micro + 20 return real(...) end
  end
  Huddle.sonda.actual.fijar(true)
  Huddle.sonda.actual.recibir({ t = "sonmira" })
  Huddle.sonda.actual.recibir({ t = "sonrec", id = "00000000000000aa" })
  local peor, suma, vueltas = 0, 0, 0
  for _ = 1, 1200 do
    local antes = a.micro
    Arnes.paso(a, 50)
    local gasto = a.micro - antes
    peor, suma, vueltas = math.max(peor, gasto), suma + gasto, vueltas + 1
  end
  verdad(peor <= 1000, "el peor trozo: " .. peor .. " us")
  verdad(suma / vueltas < 500, "la media por vuelta: " .. suma / vueltas .. " us")
  local partes, filas = 0, 0
  for _, m in ipairs(enviados) do if m.t == "sonrs" then partes, filas = partes + 1, filas + #m.r end end
  igual(partes, 20)
  igual(filas, 2000)
  igual(enviados[#enviados].pi[1], 2000)
end)

prueba("si contar entidades tarda, no lo repite en 5 min; si tarda mucho, no vuelve a contar", function()
  local a = abrir()
  a.costes = { objetos = 2000 }
  mirar(a, 65000)
  igual(ultima(a).en[3], 900)
  igual(ultima(a).eg, nil)
  igual(a.listas, 7, "3 veces vehículos y peatones, 1 objetos")
  local b = abrir()
  b.costes = { objetos = 9000 }
  mirar(b, 400000)
  igual(ultima(b).eg, "muchas")
end)

prueba("mide su coste y se frena: por encima de 0,5 ms de media hace la mitad, y vuelve cuando baja", function()
  local a = abrir()
  local caro = true
  local contar = GetNumPlayerIndices
  GetNumPlayerIndices = function() a.micro = a.micro + (caro and 900000 or 0) return contar() end
  mirar(a, 170000)
  igual(ultima(a).fa, 4)
  verdad(ultima(a).co > 500)
  local antes = #de(a, "salud")
  Arnes.avanzar(a, 80000)
  verdad(#de(a, "salud") - antes <= 2, "manda menos")
  caro = false
  Arnes.avanzar(a, 300000)
  igual(ultima(a).fa, nil)
end)

prueba("en modo ahorro manda cada 30 s", function()
  local a = abrir()
  a.recibir({ t = "modo", m = "ahorro", lote = 300000, refresco = 600000 })
  mirar(a, 64500)
  igual(#de(a, "salud"), 3)
  igual(ultima(a).cd, 30, "dice cada cuántos segundos manda")
end)

prueba("aislamiento: si la sonda falla 3 veces se apaga sola, lo dice, y la moderación sigue", function()
  local a = abrir()
  GetPlayerPing = function() error("ping roto") end
  mirar(a, 60000)
  local d = de(a, "sonda")
  igual(d[#d].rota, true)
  igual(d[#d].on, true)
  local dichos, listas = #a.impresos, a.listas
  Arnes.avanzar(a, 60000)
  igual(a.listas, listas)
  igual(#a.impresos, dichos, "no repite")
  local fallo, apagada = 0, 0
  for _, x in ipairs(a.impresos) do
    if x:find("ping roto", 1, true) then fallo = fallo + 1 end
    if x:find("se ha apagado sola", 1, true) then apagada = apagada + 1 end
  end
  igual(fallo, 3)
  igual(apagada, 1)
  GetPlayerPing = function() return 40 end
  a.recibir({ t = "sonmira" })
  igual(de(a, "sonda")[#de(a, "sonda")].rota, true, "sigue apagada")
  a.enviados = {}
  a.recibir({ t = "mira", cada = 2000 })
  Arnes.avanzar(a, 5000)
  verdad(#de(a, "paquete") > 0, "la lista de jugadores sale igual")
end)

prueba("aislamiento: si el fichero de la sonda no carga o no arranca, el resto del recurso funciona", function()
  local orden = {}
  for _, x in ipairs(Arnes.resolver(RAIZ)) do if x ~= "nucleo/sonda.lua" then orden[#orden + 1] = x end end
  local a = mirar(abrir({ orden = orden }), 3000)
  igual(#de(a, "sonda"), 0)
  a.recibir({ t = "mira", cada = 2000 })
  Arnes.avanzar(a, 5000)
  verdad(#de(a, "paquete") > 0)
end)

prueba("aislamiento: cada lectura rota por separado no tumba nada ni sale de la sonda", function()
  for _, n in ipairs({ "GetNumResources", "GetResourceState", "GetNumPlayerIndices", "GetAllVehicles", "PerformHttpRequest", "GetGameTimer" }) do
    local a = abrir()
    local real = _G[n]
    local dentro = Huddle.sonda.actual.recibir
    verdad(dentro)
    if n == "GetGameTimer" then
      local veces = 0
      _G[n] = function() veces = veces + 1 if debug.getinfo(2, "S").source:find("sonda.lua", 1, true) then error("roto") end return real() end
    else
      _G[n] = function(...) if debug.getinfo(2, "S").source:find("sonda.lua", 1, true) then error("roto") end return real(...) end
    end
    mirar(a, 120000)
    a.enviados = {}
    a.recibir({ t = "mira", cada = 2000 })
    Arnes.avanzar(a, 5000)
    verdad(#de(a, "paquete") > 0, n)
    _G[n] = real
  end
end)

prueba("sin Node o sin OneSync, esos datos no salen y se dice por qué", function()
  local a = mirar(abrir({ sinNode = true, convars = { onesync = "off" } }), 13500)
  local s = ultima(a)
  igual(s.m, nil)
  igual(s.u, nil)
  igual(s.en, nil)
  igual(s.eg, "onesync")
  igual(a.listas, 0)
end)

prueba("la medida del proceso solo se acepta del propio recurso", function()
  local a = abrir({ sinNode = true })
  AddEventHandler("huddle:sonda:mide", function()
    a.invocador = "otro"
    TriggerEvent("huddle:sonda:medida", 1, 1, 1, 1)
    a.invocador = nil
  end)
  igual(ultima(mirar(a, 13500)).m, nil)
end)

prueba("PS-33: solo lee las convars de la lista blanca, y manda solo esas", function()
  local a = abrir()
  a.leidas = {}
  mirar(a, 65000)
  local buenas = {}
  for _, n in ipairs({ "huddle_sonda", "huddle_sonda_perf", "netPort", "sv_maxclients", "sv_enforceGameBuild", "onesync", "sv_pureLevel", "sv_endpointPrivacy", "sv_scriptHookAllowed", "sv_filterRequestControl", "version" }) do buenas[n] = true end
  for _, n in ipairs({ "mysql_connection_string", "sv_licenseKey", "sv_prometheusBasicAuthPassword", "sv_prometheusBasicAuthUser", "rcon_password" }) do verdad(not a.leidas[n], n) end
  local de = io.open(RAIZ .. "/nucleo/sonda.lua"):read("a")
  local n = 0
  for nombre in de:gmatch('GetConvar[Int]*%("([%w_]+)"') do
    n = n + 1
    verdad(buenas[nombre], nombre)
  end
  igual(n, 12)
  igual(select(2, de:gsub("GetConvar", "")), n, "todas con el nombre escrito")
  igual(#ultima(a).cv, 8)
end)

prueba("no ejecuta nada en la consola ni lee ficheros", function()
  local texto = io.open(RAIZ .. "/nucleo/sonda.lua"):read("a")
  for _, x in ipairs({ "ExecuteCommand", "LoadResourceFile", "io.open", "io.popen", "os.execute", "RegisterConsoleListener", "StopResource", "StartResource", "SetConvar" }) do verdad(not texto:find(x, 1, true), x) end
  local a = mirar(abrir(), 65000)
  igual(#a.ordenes, 0)
end)

prueba("la lista de recursos sale en partes, ordenada y sin el interno; un id malo no hace nada", function()
  local a = mirar(abrir(), 12000)
  a.recibir({ t = "sonrec", id = "no-vale" })
  a.recibir({ t = "sonrec", id = "00000000000000ab" })
  a.recibir({ t = "sonrec", id = "00000000000000ac" })
  Arnes.avanzar(a, 3000)
  local r = de(a, "sonrs")
  igual(#r, 1, "solo la última que se pidió")
  igual(r[1].id, "00000000000000ac")
  igual(r[1].tot, 5)
  local nombres = {}
  for i, x in ipairs(r[1].r) do nombres[i] = x[1] .. x[2] end
  igual(table.concat(nombres, " "), "chat1 cobalto_eventos0 cobalto_tiendas1 huddle1 mapa_enorme2")
  igual(r[1].r[3][3], "1.4.0")
end)

prueba("cuánto cuesta de verdad por vuelta, con 200 y con 2.000 jugadores", function()
  for _, n in ipairs({ 200, 2000 }) do
    local a = abrir({ jugadores = 0 })
    local lista, salud, peor, bytes = {}, nil, 0, nil
    for f = 1, n do
      lista[f] = f
      a.jugadores[f] = { ids = {}, vivo = true, nombre = "x", ping = 30 + f % 200 }
    end
    for i = 1, 300 do a.recursos["r" .. i] = { estado = "started" } end
    local real = function() return os.clock() * 1000 end
    Huddle.sonda.montar({ T = Huddle.textos("es"), recurso = "huddle", reloj = real, libre = function() return true end, enviar = function(m)
      if m.t == "salud" then salud = m end
    end, ahorro = function() return false end, jugadores = function() return lista end })
    Huddle.sonda.actual.fijar(true)
    Huddle.sonda.actual.recibir({ t = "sonmira" })
    local solo = {}
    for _, h in ipairs(a.hilos) do solo[#solo + 1] = h end
    a.hilos = { solo[#solo] }
    for _ = 1, 1500 do
      local antes = real()
      Arnes.paso(a, 50)
      peor = math.max(peor, real() - antes)
    end
    bytes = #Arnes.json.encode(salud)
    io.write(("      %d jugadores: %.4f ms de media por vuelta, %.2f ms la peor, %d bytes por mensaje\n"):format(n, salud.co / 1000, peor, bytes))
    verdad(salud.co < 500, "por debajo de 0,5 ms: " .. salud.co)
    verdad(bytes < 1200, bytes)
  end
end)

io.write(("\n%d pruebas, %d fallos\n"):format(total, fallos))
os.exit(fallos == 0 and 0 or 1)
