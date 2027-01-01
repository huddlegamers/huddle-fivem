Huddle = Huddle or {}
Huddle.sonda = {}

local HILOS = { "svMain", "svNetwork", "svSync" }
local TROZO_MS = 0.5
local ENTERA_MS = 1
local ENTERA_MAXIMO_MS = 5
local ENTERA_ESPERA_MS = 300000
local GASTO_MS = 0.5
local GASTO_BAJO_MS = 0.2
local GASTO_VENTANA_MS = 60000
local FACTOR_MAXIMO = 8
local ATASCO_MS = 100
local PICO_MS = 150
local PAUSA_MS = 30000
local FALLOS_MAXIMOS = 3
local ENVIO_MS = 10000
local ENVIO_AHORRO_MS = 30000
local PRIMER_ENVIO_MS = 3000
local REPETIR_MS = 2000
local PERF_ESPERA_MS = 5000
local PERF_VENTANA_MS = 60000
local PERF_SEGUNDA_MS = 2000
local PERF_MAXIMO = 1048576
local PERF_LINEAS = 400
local TROPIEZOS_MAXIMOS = 2
local PERF_PRUEBA_MS = 300000
local BARRAS = 60
local PING_MAXIMO = 2000
local RECURSOS_MAXIMO = 2000
local RECURSOS_POR_MENSAJE = 100
local LISTA_CADA_MS = 15000
local LISTA_INTENTOS = 2
local REPARTO_MS = 250
local MEDIDAS_ESPERANDO = 4
local INTERNO = "_cfx_internal"
local ESTADOS = { stopped = 0, started = 1, starting = 2, stopping = 3 }

function Huddle.sonda.ajustes()
  return {
    GetConvar("sv_maxclients", ""),
    GetConvar("sv_enforceGameBuild", ""),
    GetConvar("onesync", "off"),
    GetConvar("sv_pureLevel", ""),
    GetConvar("sv_endpointPrivacy", ""),
    GetConvar("sv_scriptHookAllowed", ""),
    GetConvar("sv_filterRequestControl", ""),
    GetConvar("version", "")
  }
end

function Huddle.sonda.cronometro()
  if type(os.microtime) == "function" then
    return function() return os.microtime() / 1000 end
  end
  return function() return os.clock() * 1000 end
end

function Huddle.sonda.leerPerf(texto, ceder)
  local hilos, desde = {}, 1
  for _ = 1, PERF_LINEAS do
    local a = texto:find("tickTime_", desde, true)
    if not a then break end
    local fin = (texto:find("\n", a, true) or #texto + 1) - 1
    desde = fin + 1
    local que, etiquetas, valor = texto:sub(a, fin):match("^tickTime_(%a+){([^}]*)}%s+(%S+)")
    local nombre = etiquetas and etiquetas:match('name="(%w+)"')
    local n = tonumber(valor)
    if nombre and n and n >= 0 and n < 1e15 then
      local h = hilos[nombre] or { bordes = {}, cuentas = {} }
      hilos[nombre] = h
      if que == "count" then
        h.total = n
      elseif que == "bucket" then
        local le = tonumber((etiquetas:match('le="([%d%.eE%+%-]+)"')))
        if le then
          h.bordes[#h.bordes + 1] = le * 1000
          h.cuentas[#h.cuentas + 1] = n
        end
      end
    end
    ceder()
  end
  local r = {}
  for nombre, h in pairs(hilos) do
    local vale = h.total ~= nil and #h.bordes > 0 and h.cuentas[#h.cuentas] <= h.total
    for i = 2, #h.bordes do
      if h.bordes[i] <= h.bordes[i - 1] or h.cuentas[i] < h.cuentas[i - 1] then vale = false end
    end
    if vale then r[nombre] = h end
  end
  return r
end

local function redondo(v)
  return math.floor(v * 10 + 0.5) / 10
end

function Huddle.sonda.percentiles(h, base)
  if not base or #base.bordes ~= #h.bordes then return nil end
  local total = h.total - base.total
  if total <= 0 then return nil end
  local cuentas = {}
  for i, n in ipairs(h.cuentas) do
    cuentas[i] = n - base.cuentas[i]
    if base.bordes[i] ~= h.bordes[i] or cuentas[i] < (cuentas[i - 1] or 0) or cuentas[i] > total then return nil end
  end
  local ultimo = h.bordes[#h.bordes]
  local function en(q)
    local rango = q * total
    for i, n in ipairs(cuentas) do
      if n >= rango then
        local suelo, antes = h.bordes[i - 1] or 0, cuentas[i - 1] or 0
        return redondo(suelo + (h.bordes[i] - suelo) * (n > antes and (rango - antes) / (n - antes) or 1))
      end
    end
    return -redondo(ultimo)
  end
  local peor = -redondo(ultimo)
  if cuentas[#cuentas] == total then
    for i = #cuentas, 1, -1 do
      if cuentas[i] > (cuentas[i - 1] or 0) then
        peor = redondo(h.bordes[i])
        break
      end
    end
  end
  return { en(0.5), en(0.95), peor, math.floor(total) }
end

function Huddle.sonda.resumirPing(cuentas, n, peor, ceder)
  if n == 0 then return { 0, 0, 0, 0 } end
  local mitad, alto, vistos = nil, nil, 0
  for ms = 0, PING_MAXIMO do
    vistos = vistos + (cuentas[ms] or 0)
    if not mitad and vistos >= n * 0.5 then mitad = ms end
    if vistos >= n * 0.95 then
      alto = ms
      break
    end
    if ms % 200 == 199 then ceder() end
  end
  return { n, mitad or peor, alto or peor, peor }
end

function Huddle.sonda.nueva(e)
  local c = { permiso = false, viendo = false, rota = false, fallos = 0, turno = nil, factor = 1, pedida = nil, listada = nil, pausa = nil, salen = { partes = {} }, cartero = false, repartido = nil }
  local reloj = e.reloj or Huddle.sonda.cronometro()
  local contar, parar, falla

  function falla(motivo)
    c.fallos = c.fallos + 1
    pcall(function() print(e.T("son_fallo", { motivo = tostring(motivo):sub(1, 160) })) end)
    if c.fallos < FALLOS_MAXIMOS or c.rota then return end
    c.rota = true
    parar()
    pcall(function() print(e.T("son_apagada")) end)
    pcall(contar)
  end

  local function segura(fn)
    return function(...)
      local bien, r = pcall(fn, ...)
      if bien then return r end
      falla(r)
      return nil
    end
  end

  local function encendida()
    return GetConvarInt("huddle_sonda", 0) == 1
  end

  local function estadoActual()
    local queda = c.pausa and c.pausa.hasta - GetGameTimer() or 0
    return { t = "sonda", on = encendida(), rota = c.rota, pa = queda > 0 and math.ceil(queda / 1000) or nil, ms = queda > 0 and c.pausa.ms or nil }
  end

  local function repartir()
    local s = c.salen
    if not s.sonda and not s.salud and not s.partes[1] then return true end
    local ahora = GetGameTimer()
    if c.repartido and ahora - c.repartido < REPARTO_MS or not e.libre() then return false end
    local m = s.sonda and estadoActual() or s.salud or s.partes[1]
    if s.sonda then s.sonda = nil elseif m == s.salud then s.salud = nil else table.remove(s.partes, 1) end
    c.repartido = ahora
    e.enviar(m)
    return not s.sonda and not s.salud and not s.partes[1]
  end

  local function emitir()
    if c.cartero or repartir() then return end
    c.cartero = true
    CreateThread(function()
      while true do
        Wait(REPARTO_MS)
        local bien, vacio = pcall(repartir)
        if not bien or vacio then
          c.cartero = false
          if not bien then
            c.salen = { partes = {} }
            falla(vacio)
          end
          return
        end
      end
    end)
  end

  function contar()
    c.salen.sonda = true
    emitir()
  end

  function parar()
    c.viendo = false
    c.turno = nil
    c.pedida = nil
    c.salen = { sonda = c.salen.sonda, partes = {} }
  end

  local function entera(m, clave, ceder, fn)
    if m.vetadas[clave] or m.lentas[clave] and GetGameTimer() < m.lentas[clave] then return nil end
    ceder(true)
    local antes = reloj()
    local r = fn()
    local tarda = reloj() - antes
    if tarda > ENTERA_MAXIMO_MS then m.vetadas[clave] = true elseif tarda > ENTERA_MS then m.lentas[clave] = GetGameTimer() + ENTERA_ESPERA_MS end
    ceder(true)
    return r
  end

  local function pedirPerf(m, conClave)
    local puerto = GetConvarInt("netPort", 0)
    if puerto < 1 or puerto > 65535 then
      m.perf = "puerto"
      return
    end
    local ficha = {}
    m.pidiendo, m.pedida = ficha, GetGameTimer()
    local cabeceras = nil
    local quien = GetConvar("huddle_sonda_perf", "")
    m.conClave = quien ~= ""
    local sin = m.conClave and conClave ~= true and m.pedida >= (m.prueba or 0)
    if sin then m.prueba = m.pedida + PERF_PRUEBA_MS end
    if m.conClave and not sin then cabeceras = { Authorization = "Basic " .. Huddle.mapa.base64(quien) } end
    PerformHttpRequest(("http://127.0.0.1:%d/perf/"):format(puerto), function(codigo, texto)
      if m.pidiendo ~= ficha then return end
      m.pidiendo = nil
      m.respuesta = { codigo = codigo, sin = sin, texto = codigo == 200 and type(texto) == "string" and #texto <= PERF_MAXIMO and texto or nil }
    end, "GET", nil, cabeceras, { followLocation = false })
  end

  local function mirarPerf(m, ceder)
    local r = m.respuesta
    m.respuesta = nil
    if r.sin then
      m.sinProteger = r.codigo == 200
      if r.codigo == 401 then
        pedirPerf(m, true)
        return
      end
    end
    if not r.texto then
      m.hilos, m.lecturas = nil, {}
      m.perf = r.codigo == 401 and (m.conClave and "mala" or "clave") or "no"
      return
    end
    local hilos = Huddle.sonda.leerPerf(r.texto, ceder)
    if next(hilos) == nil then
      m.hilos, m.lecturas = nil, {}
      m.perf = "no"
      return
    end
    local ahora = GetGameTimer()
    while m.lecturas[2] and ahora - m.lecturas[1].en > PERF_VENTANA_MS do table.remove(m.lecturas, 1) end
    local base = m.lecturas[1]
    if not base then
      m.lecturas[1] = { en = ahora, hilos = hilos }
      m.hilos, m.perf, m.toca[1] = nil, "espera", ahora + PERF_SEGUNDA_MS
      return
    end
    local salen = {}
    for i, nombre in ipairs(HILOS) do
      local h = hilos[nombre]
      salen[i] = h and Huddle.sonda.percentiles(h, base.hilos[nombre]) or 0
      ceder()
    end
    m.lecturas[#m.lecturas + 1] = { en = ahora, hilos = hilos }
    m.hilos, m.desde, m.perf, m.abierto = salen, math.max(1, (ahora - base.en) // 1000), "ok", not m.conClave or m.sinProteger == true
  end

  local TRABAJOS = {
    { cada = 10000, fn = pedirPerf },
    { cada = 10000, fn = function(m)
      m.memoria = nil
      e.medir(function(rss, total, libre, encendido)
        local function vale(n) return type(n) == "number" and n >= 0 and n < 1e15 and math.floor(n) or -1 end
        m.memoria = { vale(rss), vale(total), vale(libre) }
        m.encendido = vale(encendido)
      end)
    end },
    { cada = 10000, fn = function(m, ceder)
      local cuentas, n, peor = {}, 0, 0
      for i, f in ipairs(e.jugadores()) do
        local ms = tonumber(GetPlayerPing(f))
        if ms and ms >= 0 then
          ms = math.min(math.floor(ms), 60000)
          n, peor = n + 1, math.max(peor, ms)
          local caja = math.min(ms, PING_MAXIMO)
          cuentas[caja] = (cuentas[caja] or 0) + 1
        end
        if i % 5 == 0 then ceder() end
      end
      m.ping = Huddle.sonda.resumirPing(cuentas, n, peor, ceder)
    end },
    { cada = 30000, clave = "entidades", fn = function(m, ceder)
      local modo = GetConvar("onesync", "off")
      if modo == "off" or modo == "" or type(GetAllVehicles) ~= "function" then
        m.cuentas, m.sinEntidades = {}, "onesync"
        return
      end
      for i, listar in ipairs({ GetAllVehicles, GetAllPeds, GetAllObjects }) do
        entera(m, "entidades" .. i, ceder, function()
          local lista = listar()
          if type(lista) == "table" then m.cuentas[i] = { n = #lista, en = GetGameTimer() } end
        end)
      end
      m.sinEntidades = (m.vetadas.entidades1 or m.vetadas.entidades2 or m.vetadas.entidades3) and "muchas" or nil
    end },
    { cada = 30000, clave = "recursos", fn = function(m, ceder)
      entera(m, "recursos", ceder, function()
        local r = {}
        for i = 0, GetNumResources() - 1 do
          local n = GetResourceByFindIndex(i)
          if type(n) == "string" and n ~= "" and n ~= INTERNO then r[#r + 1] = n end
        end
        m.nombres = r
      end)
      m.sinRecursos = not m.nombres and "muchos" or nil
      if not m.nombres then return end
      local marcha, parados, otros = 0, 0, 0
      for i, n in ipairs(m.nombres) do
        local s = GetResourceState(n)
        if s == "started" then marcha = marcha + 1 elseif s == "stopped" then parados = parados + 1 elseif s ~= "missing" then otros = otros + 1 end
        if i % 5 == 0 then ceder() end
      end
      m.recursos = { marcha, parados, otros }
    end },
    { cada = 60000, fn = function(m, ceder)
      local r = Huddle.sonda.ajustes()
      for i, valor in ipairs(r) do
        ceder()
        r[i] = Huddle.staff.limpiar(valor, i == #r and 80 or 24)
      end
      m.convars = r
    end }
  }

  local function listar(m, ceder)
    local p = c.pedida
    p.veces = p.veces + 1
    if p.veces > LISTA_INTENTOS then
      c.pedida = nil
      return
    end
    local id = p.id
    c.listada = GetGameTimer()
    local nombres = {}
    for i, n in ipairs(m.nombres or {}) do nombres[i] = n end
    ceder(true)
    table.sort(nombres)
    ceder(true)
    local n = math.min(#nombres, RECURSOS_MAXIMO)
    local partes, listas = math.max(1, math.ceil(n / RECURSOS_POR_MENSAJE)), {}
    for p = 1, partes do
      local r = {}
      for i = (p - 1) * RECURSOS_POR_MENSAJE + 1, math.min(p * RECURSOS_POR_MENSAJE, n) do
        local nombre = nombres[i]
        r[#r + 1] = {
          Huddle.staff.limpiar(nombre, 64),
          ESTADOS[GetResourceState(nombre)] or 4,
          Huddle.staff.limpiar(GetResourceMetadata(nombre, "version", 0), 24),
          Huddle.staff.limpiar(GetResourceMetadata(nombre, "author", 0), 48),
          Huddle.staff.limpiar(GetResourceMetadata(nombre, "description", 0), 120)
        }
        ceder()
      end
      ceder(true)
      listas[#listas + 1] = { t = "sonrs", id = id, p = p, de = partes, tot = #nombres, r = #r > 0 and r or nil }
      ceder(true)
    end
    if c.pedida == p then c.pedida = nil end
    c.salen.partes = listas
    emitir()
  end

  local function apuntarTick(m, ahora, dt)
    local s = ahora // 1000
    local x = m.segundos[s]
    if not x then
      x = { peor = 0, suma = 0, n = 0, picos = 0, atascos = 0 }
      m.segundos[s] = x
      m.segundos[s - BARRAS - 1] = nil
      m.primero = m.primero or s
    end
    x.peor, x.suma, x.n = math.max(x.peor, dt), x.suma + dt, x.n + 1
    if dt > PICO_MS then x.picos = x.picos + 1 end
    if dt > ATASCO_MS then x.atascos = x.atascos + 1 end
  end

  local function ticks(m, ahora)
    local barras, suma, n, peor, picos, atascos = {}, 0, 0, 0, 0, 0
    local s = ahora // 1000
    for i = 1, BARRAS do
      local x = m.segundos[s - BARRAS + i]
      barras[i] = x and x.peor or -1
      if x then suma, n, peor, picos, atascos = suma + x.suma, n + x.n, math.max(peor, x.peor), picos + x.picos, atascos + x.atascos end
    end
    if n == 0 then return nil end
    return barras, redondo(suma / n), peor, picos, atascos
  end

  local function contado(m)
    local a, b, o = m.cuentas[1], m.cuentas[2], m.cuentas[3]
    if not a or not b or not o then return nil end
    return { a.n, b.n, o.n }, math.min(a.en, b.en, o.en)
  end

  local function cadencia() return (e.ahorro() and ENVIO_AHORRO_MS or ENVIO_MS) * c.factor end

  local function mandar(m, ahora)
    m.enviado = ahora
    local barras, media, peor, picos, atascos = ticks(m, ahora)
    local en, contadas = contado(m)
    c.salen.salud = {
      t = "salud", pf = m.perf or "espera", ab = m.perf == "ok" and m.abierto or nil, h = m.hilos, hs = m.hilos and m.desde or nil,
      b = barras, tm = media, tp = peor, tn = picos, ta = atascos,
      m = m.memoria, u = m.encendido, j = GetNumPlayerIndices(), r = m.recursos, er = m.recursos == nil and m.sinRecursos or nil, cv = m.convars,
      en = en, ee = en and (ahora - contadas) // 1000 or nil, eg = m.sinEntidades,
      pi = m.ping, co = m.coste, fa = c.factor > 1 and c.factor or nil, cd = cadencia() // 1000
    }
    emitir()
  end

  local function siguiente(m, ahora)
    if m.respuesta then return function(ceder) mirarPerf(m, ceder) end end
    if m.pidiendo and ahora - m.pedida > PERF_ESPERA_MS then
      m.pidiendo, m.hilos, m.lecturas, m.perf = nil, nil, {}, "no"
    end
    for i, t in ipairs(TRABAJOS) do
      if ahora >= (m.toca[i] or 0) and ahora >= (t.clave and m.apartadas[t.clave] or 0) then
        m.toca[i] = ahora + t.cada * c.factor
        return function(ceder) t.fn(m, ceder) end, t.clave
      end
    end
    if c.pedida and m.nombres and (not c.listada or ahora - c.listada >= LISTA_CADA_MS or c.listada > ahora) then return function(ceder) listar(m, ceder) end end
    return nil
  end

  local function trabajar(m, ahora)
    if not m.hilo then
      local fn, clave = siguiente(m, ahora)
      if not fn then return end
      m.clave = clave
      m.hilo = coroutine.create(function()
        fn(function(vuelta) coroutine.yield(vuelta) end)
      end)
    end
    local antes = reloj()
    repeat
      local bien, vuelta = coroutine.resume(m.hilo)
      if not bien then
        m.hilo = nil
        error(vuelta, 0)
      end
      if coroutine.status(m.hilo) == "dead" then
        m.hilo = nil
        return
      end
    until vuelta or reloj() - antes >= TROZO_MS
  end

  local function frenar(m, ahora)
    if ahora - m.gastoDesde < GASTO_VENTANA_MS then return end
    local media = m.gasto / math.max(1, m.vueltas)
    m.coste = math.floor(media * 1000 + 0.5)
    m.gasto, m.vueltas, m.gastoDesde = 0, 0, ahora
    if media > GASTO_MS then c.factor = math.min(FACTOR_MAXIMO, c.factor * 2) elseif media < GASTO_BAJO_MS and c.factor > 1 then c.factor = c.factor // 2 end
  end

  local function tropezar(m, ahora)
    local clave = m.culpa
    m.culpa = nil
    m.tropiezos[clave] = (m.tropiezos[clave] or 0) + 1
    if m.tropiezos[clave] < TROPIEZOS_MAXIMOS then return end
    m.apartadas[clave] = ahora + ENTERA_ESPERA_MS
    if clave == "recursos" then m.sinRecursos = "muchos" end
  end

  local function vuelta(m, ahora)
    if m.previo then
      local dt = ahora - m.previo
      apuntarTick(m, ahora, dt)
      if dt > ATASCO_MS then
        if m.hilo and m.clave == "entidades" then m.sinEntidades = m.sinEntidades or "atasco" end
        if m.hilo and m.clave == "recursos" then m.sinRecursos = "atasco" end
        if m.culpa then tropezar(m, ahora) end
        m.previo, m.hilo, m.pidiendo, m.respuesta = nil, nil, nil, nil
        c.pausa = { hasta = ahora + PAUSA_MS, ms = dt }
        c.salen.salud = nil
        m.primerEnvio = c.pausa.hasta + PRIMER_ENVIO_MS
        contar()
        return
      end
    end
    m.previo = ahora
    local antes = reloj()
    trabajar(m, ahora)
    m.culpa = reloj() - antes > ENTERA_MAXIMO_MS and m.clave or nil
    local cada = cadencia()
    if ahora >= m.primerEnvio and ahora - m.enviado >= (c.yaToca and REPETIR_MS or cada) then
      c.yaToca = false
      mandar(m, ahora)
    end
    m.gasto, m.vueltas = m.gasto + reloj() - antes, m.vueltas + 1
    frenar(m, ahora)
  end

  local function empezar()
    local ahora = GetGameTimer()
    local turno = {}
    c.turno, c.viendo = turno, true
    local m = { cuentas = {}, toca = {}, vetadas = {}, lentas = {}, tropiezos = {}, apartadas = {}, lecturas = {}, segundos = {}, gasto = 0, vueltas = 0, gastoDesde = ahora, primerEnvio = math.max(ahora, c.pausa and c.pausa.hasta or 0) + PRIMER_ENVIO_MS, enviado = -ENVIO_AHORRO_MS * FACTOR_MAXIMO }
    CreateThread(function()
      while c.turno == turno do
        local espera = 0
        local bien, motivo = pcall(function()
          local t = GetGameTimer()
          if c.pausa and t < c.pausa.hasta then
            espera = 1000
            return
          end
          c.pausa = nil
          if not encendida() then
            parar()
            contar()
            return
          end
          vuelta(m, t)
        end)
        if not bien then
          m.previo = nil
          falla(motivo)
          espera = 1000
        end
        if c.turno ~= turno then return end
        Wait(espera)
      end
    end)
  end

  c.fijar = segura(function(permiso)
    c.permiso = permiso == true
    if not c.permiso then parar() end
  end)

  c.soltar = segura(function() parar() end)

  local atender = segura(function(m)
    if m.t == "sondeja" then
      parar()
      return
    end
    if not c.permiso then return end
    if m.t == "sonmira" then
      contar()
      if c.rota or not encendida() then return end
      if c.turno then c.yaToca = true else empezar() end
    elseif type(m.id) == "string" and #m.id == 16 and m.id:match("^%x+$") and c.viendo then
      c.pedida = { id = m.id, veces = 0 }
    end
  end)

  function c.recibir(m)
    if m.t ~= "sonmira" and m.t ~= "sondeja" and m.t ~= "sonrec" then return false end
    atender(m)
    return true
  end

  return c
end

function Huddle.sonda.montar(e)
  local esperan = {}
  AddEventHandler("huddle:sonda:medida", function(...)
    local quien = GetInvokingResource()
    if quien ~= nil and quien ~= e.recurso then return end
    local tocan = esperan
    esperan = {}
    for _, fn in ipairs(tocan) do fn(...) end
  end)
  e.medir = function(fn)
    if #esperan >= MEDIDAS_ESPERANDO then table.remove(esperan, 1) end
    esperan[#esperan + 1] = fn
    TriggerEvent("huddle:sonda:mide")
  end
  Huddle.sonda.medir = e.medir
  Huddle.sonda.actual = Huddle.sonda.nueva(e)
end
