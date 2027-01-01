Huddle = Huddle or {}
Huddle.diagnostico = {}

local PUNTO_S = 900
local HORA_S = 3600
local PICO_MS = 150
local TICK_MAXIMO = 1000
local ENTERA_MAXIMO_MS = 5
local HORAS_GUARDADAS = 25
local HORAS_MENSAJE = 6
local SESIONES_MENSAJE = 3
local CAMBIOS_HORA = 10
local ATASCOS_GUARDADOS = 60
local ATASCOS_MENSAJE = 30
local ERRORES_GUARDADOS = 40
local ERRORES_MENSAJE = 20
local ERRORES_HORA = 200
local ANTES_MS = 30000
local ANTES = 6
local SUCESOS = 60
local SEGUIDOS_S = 60
local CALMA_VIENDO_S = 5
local RECIEN_S = 180
local ASIENTO_S = 1800
local MISMA_SESION_S = 120
local RECOGIDA_MS = 5000
local ACUSE_MS = 60000
local ESPERA_MAXIMA_MS = 900000
local VIENDO_MS = 60000
local SOLO_MS = 900000
local AHORRO_MS = 3600000
local REGISTRO_MS = 60000
local REGISTRO_VIENDO_MS = 10000
local VERSIONES_MS = 30000
local RECURSOS_MAXIMO = 2000
local PERF_MAXIMO = 1048576
local FALLOS_MAXIMOS = 3
local FUGA_MB_HORA = 150
local FUGA_S = 14400
local FUGA_SIGUE_S = 7200
local FUGA_BAJA_MB = 50
local MEDIR_CADA_MS = 600000
local MEDIR_LEE_MS = 60000
local MEDIR_CALMA_MS = 30000
local FOTOGRAMAS = { [10] = 200, [25] = 500, [50] = 1000 }
local REGLA = { atascos = 0, lento = 1, memoria = 2, errores = 3, nuevo = 4, recurso = 5, salida = 6 }
local DURA = { atascos = true, lento = true, memoria = true, errores = true }
local CALMA_S = 900
local ALERTAS_GUARDADAS = 20
local VENTANA_LENTO_S = 300
local MEMORIA_CADA_S = 300
local ERRORES_MINUTOS = 10
local GENTE_CADA_S = 5
local GENTE_MUESTRAS = 12
local GENTE_MINIMA = 10
local TOCADOS_S = 30
local PROGRAMADA_CADA_S = 72000
local PROGRAMADA_REPASO_S = 60
local ID_PROGRAMADA = ("0"):rep(16)
local METRICAS_MS = 10000
local METRICAS_SEGUNDO = 5
local KVP_ESTADO = "huddle:diagnostico"
local KVP_VERSIONES = "huddle:versiones"
local SUCESO = { arranca = 0, para = 1, huddle = 2, entran = 3, salen = 4, errores = 5, medida = 6, recien = 7 }
local REGISTROS = { lee = true, bloqueado = true, no_esta = true }

function Huddle.diagnostico.trepar(c, en, mb)
  if not c.en or mb <= c.mb then return { en = en, mb = mb, pico = mb, pasos = { { en, mb } }, fu = false } end
  if mb < c.pico - math.max(FUGA_BAJA_MB, (c.pico - c.mb) * 0.25) then return { en = en, mb = mb, pico = mb, pasos = { { en, mb } }, fu = false } end
  c.pico = math.max(c.pico, mb)
  c.pasos[#c.pasos + 1] = { en, mb }
  while c.pasos[2] and en - c.pasos[2][1] >= FUGA_SIGUE_S do table.remove(c.pasos, 1) end
  local va = en - c.en
  local reciente = c.pasos[1]
  local sigue = en - reciente[1] >= FUGA_SIGUE_S and (mb - reciente[2]) * HORA_S / (en - reciente[1]) >= FUGA_MB_HORA / 2
  if va >= FUGA_S and sigue and (mb - c.mb) * HORA_S / va >= FUGA_MB_HORA then c.fu = true end
  return c
end

function Huddle.diagnostico.trio(cuentas, n)
  if n == 0 then return nil end
  local mitad, alto, peor, van = nil, nil, 0, 0
  for ms = 0, TICK_MAXIMO do
    local x = cuentas[ms]
    if x then
      van, peor = van + x, ms
      if not mitad and van >= n * 0.5 then mitad = ms end
      if not alto and van >= n * 0.95 then alto = ms end
    end
  end
  return { mitad, alto, peor }
end

function Huddle.diagnostico.antes(sucesos, ahora, encendido)
  local r, sumas = {}, {}
  if encendido and encendido < RECIEN_S then r[1] = { SUCESO.recien, math.max(0, math.min(600, encendido)), "", 0 } end
  for i = #sucesos, 1, -1 do
    local x = sucesos[i]
    if ahora - x.en > ANTES_MS then break end
    local s = math.max(0, (ahora - x.en) // 1000)
    if x.q == SUCESO.entran or x.q == SUCESO.salen or x.q == SUCESO.errores then
      local clave = x.q .. x.r
      if sumas[clave] then
        sumas[clave][4] = sumas[clave][4] + x.n
      elseif #r < ANTES then
        sumas[clave] = { x.q, s, x.r, x.n }
        r[#r + 1] = sumas[clave]
      end
    elseif #r < ANTES then
      r[#r + 1] = { x.q, s, x.r, x.n }
    end
  end
  return r
end

function Huddle.diagnostico.enFranja(franja, minuto)
  local desde, hasta = franja[1], franja[2]
  if desde <= hasta then return minuto >= desde and minuto < hasta end
  return minuto >= desde or minuto < hasta
end

local function leerKvp(clave)
  local texto = GetResourceKvpString(clave)
  if type(texto) ~= "string" or texto == "" then return nil end
  local bien, r = pcall(json.decode, texto)
  return bien and type(r) == "table" and r or nil
end

local function tabla(v) return type(v) == "table" and v or {} end

function Huddle.diagnostico.nueva(e)
  local c = { permiso = false, historial = false, turno = nil, rota = false, fallos = 0, hs = {}, ss = {}, at = {}, er = {}, orden = {}, s = nil, punto = nil, sucesos = {}, vuelo = nil, id = 0, espera = ACUSE_MS, enviado = -AHORRO_MS, registro = "apagado", contado = "apagado", miradoEn = -REGISTRO_MS, versiones = nil, repaso = nil, base = nil, vetadas = {}, deHuddle = {}, salidos = { h = 0, n = 0 }, midiendo = nil, medidaEn = nil, atascoEn = nil, cerrando = nil, reglas = {}, al = {}, alq = {}, vistas = {}, franja = nil, programadaEn = nil, testigo = nil, ultimo = {}, desfase = math.random(20, 240) }
  local reloj = Huddle.sonda.cronometro()
  local parar

  local function falla(motivo)
    c.fallos = c.fallos + 1
    pcall(function() print(e.T("dia_fallo", { motivo = tostring(motivo):sub(1, 160) })) end)
    if c.fallos < FALLOS_MAXIMOS or c.rota then return end
    c.rota = true
    parar()
    pcall(function() print(e.T("dia_apagado")) end)
  end

  local function segura(fn)
    return function(...)
      local bien, r = pcall(fn, ...)
      if bien then return r end
      falla(r)
      return nil
    end
  end

  local function aparte(fn)
    CreateThread(function() segura(fn)() end)
  end

  local function encendida()
    return GetConvarInt("huddle_sonda", 0) == 1
  end

  local function guardar()
    local s = c.s and { i = c.s.i, u = c.s.u, jx = c.s.jx, p95 = c.s.p95, at = c.s.at, mi = c.s.mi, ma = c.s.ma, me = c.s.me, fu = c.s.fu, er = c.s.er, c = c.s.c } or nil
    SetResourceKvpNoSync(KVP_ESTADO, json.encode({ v = 1, h = c.historial, hs = c.hs, ss = c.ss, at = c.at, s = s, rg = c.reglas, al = c.al, alq = c.alq, fr = c.franja, pe = c.programadaEn, mt = c.testigo }))
  end

  local function vistaSesion(s)
    local mh = nil
    if s.mi and s.ma and s.me and s.u - s.me >= HORA_S then mh = math.floor((s.ma - s.mi) * HORA_S / (s.u - s.me) + 0.5) end
    return { i = s.i, u = s.u, jx = s.jx, p95 = s.p95, at = s.at, mi = s.mi, ma = s.ma, mh = mh, fu = s.fu == true, er = s.er }
  end

  local function encendido()
    return c.s and os.time() - c.s.i or nil
  end

  local function suceso(q, r, n)
    c.sucesos[#c.sucesos + 1] = { en = GetGameTimer(), q = q, r = Huddle.staff.limpiar(r or "", 64), n = n or 0 }
    if #c.sucesos > SUCESOS then table.remove(c.sucesos, 1) end
  end

  local function nuevoPunto()
    return { q = os.time() // PUNTO_S, cuentas = {}, n = 0, at = 0, ap = 0, js = 0, jn = 0, jx = 0, er = 0 }
  end

  local function apuntarAlerta(g, t, n, x, r)
    if #c.alq >= ALERTAS_GUARDADAS then
      table.remove(c.alq, 1)
      if c.vuelo then c.vuelo.al = math.max(0, c.vuelo.al - 1) end
    end
    c.alq[#c.alq + 1] = { REGLA[g], t, os.time(), math.max(0, math.floor(n or 0)), math.max(0, math.floor(x or 0)), Huddle.staff.limpiar(r or "", 64) }
    guardar()
  end

  local function marcar(g, mal, n, x, r)
    local a, en = c.al[g] or {}, os.time()
    c.al[g] = a
    if mal then
      a.bien = nil
      if not a.on and en - (a.fin or 0) >= CALMA_S then
        a.on = en
        apuntarAlerta(g, 0, n, x, r)
      end
      return
    end
    if not a.on then return end
    a.bien = a.bien or en
    if en - a.bien < CALMA_S then return end
    local dura = a.bien - a.on
    a.on, a.bien, a.fin = nil, nil, en
    apuntarAlerta(g, 1, dura, 0, "")
  end

  local function suceder(g, n, x, r)
    local a, en = c.al[g] or {}, os.time()
    c.al[g] = a
    if en - (a.fin or 0) < CALMA_S then return end
    a.fin = en
    apuntarAlerta(g, 2, n, x, r)
  end

  local function vigilarAtascos(en)
    local regla = c.reglas.atascos
    if not regla then return end
    local lista, desde, peor = c.vistas.atascos or {}, en - regla[2] * 60, 0
    while lista[1] and lista[1][1] < desde do table.remove(lista, 1) end
    for _, a in ipairs(lista) do peor = math.max(peor, a[2]) end
    c.vistas.atascos = lista
    marcar("atascos", #lista >= regla[1], #lista, peor)
  end

  local function vigilarLento(en)
    local regla, v = c.reglas.lento, c.vistas.lento
    if not regla then return end
    if not v then
      c.vistas.lento = { en = en, n = 0, cuentas = {} }
      return
    end
    if en - v.en < VENTANA_LENTO_S then return end
    c.vistas.lento = nil
    local r = Huddle.diagnostico.trio(v.cuentas, v.n)
    if r then marcar("lento", r[2] > regla[1], r[2], r[3]) end
  end

  local function vigilarMemoria(en)
    local regla = c.reglas.memoria
    if not regla or en - (c.vistas.memoria or 0) < MEMORIA_CADA_S then return end
    c.vistas.memoria = en
    e.medir(function(rss)
      if type(rss) ~= "number" or rss <= 0 or rss > 1e15 or not c.reglas.memoria then return end
      local mb = math.floor(rss / 1048576)
      local alta, fuga = mb > regla[1] * 1024, c.historial and c.s ~= nil and c.s.fu == true
      marcar("memoria", alta or fuga, mb, not alta and fuga and 1 or 0)
    end)
  end

  local function contarErroresAlerta(quien, n)
    if not c.reglas.errores then return end
    local v, minuto = c.vistas.errores or {}, os.time() // 60
    local u = v[#v]
    if not u or u.m ~= minuto then
      u = { m = minuto, n = 0, de = {} }
      v[#v + 1] = u
    end
    u.n, u.de[quien] = u.n + n, (u.de[quien] or 0) + n
    c.vistas.errores = v
  end

  local function vigilarErrores(en)
    local regla = c.reglas.errores
    if not regla then return end
    local v, total, de, quien, mas = c.vistas.errores or {}, 0, {}, "", 0
    while v[1] and v[1].m <= en // 60 - ERRORES_MINUTOS do table.remove(v, 1) end
    for _, x in ipairs(v) do
      total = total + x.n
      for r, n in pairs(x.de) do
        de[r] = (de[r] or 0) + n
        if de[r] > mas then quien, mas = r, de[r] end
      end
    end
    marcar("errores", total > regla[1], total, 0, quien)
  end

  local function tocado(nombre, arranca)
    if not c.reglas.recurso or (encendido() or 0) < RECIEN_S then return end
    local v = c.vistas.recurso or { en = os.time(), n = 0, de = {} }
    if not v.de[nombre] then v.n = v.n + 1 end
    v.primero, v.de[nombre] = v.primero or nombre, { arranca }
    c.vistas.recurso = v
  end

  local function vigilarTocados(en)
    local v = c.vistas.recurso
    if not v or en - v.en < TOCADOS_S then return end
    c.vistas.recurso = nil
    suceder("recurso", v.n, v.de[v.primero][1] and 1 or 0, v.primero)
  end

  local function vigilarGente(en, gente)
    local regla = c.reglas.salida
    if not regla then return end
    local v = c.vistas.gente or { en = 0 }
    c.vistas.gente = v
    if en - v.en < GENTE_CADA_S then return end
    v.en = en
    local antes = 0
    for _, n in ipairs(v) do antes = math.max(antes, n) end
    if antes >= GENTE_MINIMA and (antes - gente) * 100 > antes * regla[1] then
      suceder("salida", antes, gente)
      c.vistas.gente = nil
      return
    end
    v[#v + 1] = gente
    if #v > GENTE_MUESTRAS then table.remove(v, 1) end
  end

  local function vigilar(gente)
    local en = os.time()
    vigilarAtascos(en)
    vigilarLento(en)
    vigilarMemoria(en)
    vigilarErrores(en)
    vigilarTocados(en)
    vigilarGente(en, gente)
  end

  local function fijarReglas(nuevas)
    local reglas = {}
    for g in pairs(REGLA) do
      local x = nuevas[g]
      if type(x) == "table" then
        local a, b = math.tointeger(x[1]), math.tointeger(x[2])
        if g == "nuevo" or g == "recurso" or (a and a > 0 and (g ~= "atascos" or b and b > 0 and b <= 60)) then reglas[g] = { a, b } end
      end
    end
    for g in pairs(REGLA) do
      if not reglas[g] then c.al[g], c.vistas[g == "salida" and "gente" or g] = nil, nil end
    end
    c.reglas = reglas
  end

  local function atasco(dt)
    local ahora, en = GetGameTimer(), os.time()
    if c.reglas.atascos and not c.midiendo then
      local v = c.vistas.atascos or {}
      if #v >= 200 then table.remove(v, 1) end
      v[#v + 1] = { en, dt }
      c.vistas.atascos = v
    end
    c.atascoEn = ahora
    c.punto.at, c.punto.ap = c.punto.at + 1, math.max(c.punto.ap, dt)
    if c.s then c.s.at = c.s.at + 1 end
    if c.midiendo then suceso(SUCESO.medida) end
    local x = c.at[#c.at]
    if x and #c.at > (c.vuelo and c.vuelo.at or 0) and en - (x.fin or x.e) < SEGUIDOS_S then
      x.ms, x.n, x.fin = math.max(x.ms, dt), x.n + 1, en
      return
    end
    if #c.at >= ATASCOS_GUARDADOS then
      table.remove(c.at, 1)
      if c.vuelo then c.vuelo.at = math.max(0, c.vuelo.at - 1) end
    end
    if x and x.e >= en then en = x.e + 1 end
    c.at[#c.at + 1] = { e = en, ms = dt, n = 1, an = Huddle.diagnostico.antes(c.sucesos, ahora, encendido()) }
  end

  local function pedirPerf(fn)
    local puerto = GetConvarInt("netPort", 0)
    if puerto < 1 or puerto > 65535 then return fn(nil) end
    local quien = GetConvar("huddle_sonda_perf", "")
    PerformHttpRequest(("http://127.0.0.1:%d/perf/"):format(puerto), function(codigo, texto)
      if codigo ~= 200 or type(texto) ~= "string" or #texto > PERF_MAXIMO then return fn(nil) end
      aparte(function()
        local n = 0
        fn(Huddle.sonda.leerPerf(texto, function()
          n = n + 1
          if n % 20 == 0 then Wait(0) end
        end))
      end)
    end, "GET", nil, quien ~= "" and { Authorization = "Basic " .. Huddle.mapa.base64(quien) } or nil, { followLocation = false })
  end

  local function contarEntidades()
    local modo = GetConvar("onesync", "off")
    if modo == "off" or modo == "" or type(GetAllVehicles) ~= "function" then return nil end
    local r = {}
    for i, listar in ipairs({ GetAllVehicles, GetAllPeds, GetAllObjects }) do
      if c.vetadas[i] then return nil end
      local antes = reloj()
      local lista = listar()
      if reloj() - antes > ENTERA_MAXIMO_MS then c.vetadas[i] = true end
      if type(lista) ~= "table" then return nil end
      r[i] = #lista
      Wait(0)
    end
    return r
  end

  local function trioDe(hilos, base, nombre)
    local r = hilos and hilos[nombre] and base and base[nombre] and Huddle.sonda.percentiles(hilos[nombre], base[nombre])
    return r and { r[1], r[2], r[3] } or nil
  end

  local function desdeCero(h)
    if not h then return nil end
    local ceros = {}
    for i = 1, #h.bordes do ceros[i] = 0 end
    local r = Huddle.sonda.percentiles(h, { bordes = h.bordes, cuentas = ceros, total = 0 })
    return r and r[2] or nil
  end

  local function horaDe(h)
    local x = c.hs[#c.hs]
    if x and x.h == h then return x end
    if #c.hs >= HORAS_GUARDADAS then
      table.remove(c.hs, 1)
      c.vuelo = nil
    end
    x = { h = h, p = {}, c = {} }
    c.hs[#c.hs + 1] = x
    return x
  end

  local function cerrarPunto(p, turno)
    local listo = { perf = false, memoria = false }
    local hilos, memoria = nil, nil
    pedirPerf(function(r) hilos, listo.perf = r, true end)
    e.medir(function(rss) memoria, listo.memoria = type(rss) == "number" and rss > 0 and rss < 1e15 and math.floor(rss / 1048576) or nil, true end)
    local entidades = contarEntidades()
    local hasta = GetGameTimer() + RECOGIDA_MS
    while not (listo.perf and listo.memoria) and GetGameTimer() < hasta do Wait(100) end
    if c.turno ~= turno or not c.historial then return end
    local en, s = os.time(), c.s
    s.u, s.jx, s.p95 = en, math.max(s.jx, p.jx), desdeCero(hilos and hilos.svMain) or s.p95
    c.ultimo = { hilos = trioDe(hilos, c.base, "svMain"), memoria = memoria, entidades = entidades }
    if memoria then
      s.ma = memoria
      if en - s.i >= ASIENTO_S then
        if not s.mi then s.mi, s.me = memoria, en end
        s.c = Huddle.diagnostico.trepar(tabla(s.c), en, memoria)
        s.fu = s.c.fu
      end
    end
    if p.n > 0 or hilos then
      local hora = horaDe(p.q // 4)
      local ultimo = hora.p[#hora.p]
      if not ultimo or ultimo.q < p.q then
        hora.p[#hora.p + 1] = {
          q = p.q, m = trioDe(hilos, c.base, "svMain"), n = trioDe(hilos, c.base, "svNetwork"), s = trioDe(hilos, c.base, "svSync"),
          k = Huddle.diagnostico.trio(p.cuentas, p.n), a = p.at, ap = p.ap, jm = p.jn > 0 and math.floor(p.js / p.jn * 10 + 0.5) / 10 or 0, jx = p.jx, e = entidades, r = memoria, er = p.er
        }
      end
      hora.s = vistaSesion(s)
    end
    c.base = hilos
    guardar()
  end

  local function repasarVersiones(turno)
    local viejas, nuevas, cambios = c.versiones or leerKvp(KVP_VERSIONES), {}, {}
    local nombres = {}
    for i = 0, math.min(GetNumResources(), RECURSOS_MAXIMO) - 1 do
      local n = GetResourceByFindIndex(i)
      if type(n) == "string" and n ~= "" then nombres[#nombres + 1] = n end
    end
    for i, n in ipairs(nombres) do
      local v = GetResourceState(n) ~= "missing" and Huddle.staff.limpiar(GetResourceMetadata(n, "version", 0), 24) or ""
      if v ~= "" then
        nuevas[n] = v
        if viejas and viejas[n] and viejas[n] ~= v then cambios[#cambios + 1] = { Huddle.staff.limpiar(n, 64), viejas[n], v, os.time() } end
      elseif viejas and viejas[n] then
        nuevas[n] = viejas[n]
      end
      if i % 25 == 0 then Wait(0) end
    end
    if c.turno ~= turno then return end
    c.versiones = nuevas
    if not viejas or #cambios > 0 or next(viejas) == nil then SetResourceKvpNoSync(KVP_VERSIONES, json.encode(nuevas)) end
    if #cambios == 0 or not c.historial then return end
    c.cambios = c.cambios or {}
    for _, x in ipairs(cambios) do c.cambios[#c.cambios + 1] = x end
  end

  local function colgarCambios()
    if not c.cambios or not c.cambios[1] then return end
    local hora = c.hs[#c.hs]
    if not hora or #hora.p == 0 or c.vuelo and #c.hs <= c.vuelo.hs then return end
    while c.cambios[1] and #hora.c < CAMBIOS_HORA do hora.c[#hora.c + 1] = table.remove(c.cambios, 1) end
  end

  local function apuntarErrores(lista)
    for _, x in ipairs(lista) do
      if type(x) == "table" and type(x[1]) == "string" and math.tointeger(x[2]) and type(x[3]) == "string" and math.tointeger(x[4]) then
        local clave = x[2] .. "|" .. x[1] .. "|" .. x[3]:gsub("%d+", "#")
        local g = c.er[clave]
        if g then
          g[3], g[4], g[6] = x[3], g[4] + x[4], x[6]
        elseif #c.orden < ERRORES_GUARDADOS then
          c.er[clave] = { x[1], x[2], x[3], x[4], x[5], x[6] }
          c.orden[#c.orden + 1] = clave
        end
        suceso(SUCESO.errores, x[1], x[4])
        if c.punto then contarErroresAlerta(x[1], x[4]) end
        if c.punto then c.punto.er = c.punto.er + x[4] end
        if c.s then c.s.er = c.s.er + x[4] end
      end
    end
  end

  local function soltarVuelo(acusado)
    local v = c.vuelo
    if not v then return end
    c.vuelo = nil
    if acusado then
      for _ = 1, v.hs do table.remove(c.hs, 1) end
      for _ = 1, v.ss do table.remove(c.ss, 1) end
      for _ = 1, v.at do table.remove(c.at, 1) end
      for _ = 1, v.al do table.remove(c.alq, 1) end
      c.espera = ACUSE_MS
      guardar()
      return
    end
    c.espera, c.contado = math.min(ESPERA_MAXIMA_MS, c.espera * 2), nil
    local lista = {}
    for _, g in ipairs(v.er) do lista[#lista + 1] = g end
    local sucesos, punto, s = c.sucesos, c.punto, c.s
    c.sucesos, c.punto, c.s = {}, nil, nil
    apuntarErrores(lista)
    c.sucesos, c.punto, c.s = sucesos, punto, s
  end

  local function mandar(ahora)
    local hora = os.time() // HORA_S
    local acabadas = 0
    local listas = not (c.cerrando and ahora - c.cerrando < RECOGIDA_MS * 3)
    for _, x in ipairs(c.hs) do
      if listas and (x.h < hora - 1 or x.h < hora and os.time() % HORA_S >= c.desfase) and #x.p > 0 and acabadas < HORAS_MENSAJE then acabadas = acabadas + 1 else break end
    end
    local van = ahora - c.enviado
    local cada = e.viendo() and VIENDO_MS or e.ahorro() and AHORRO_MS or SOLO_MS
    local x = c.at[#c.at]
    local quieto = x and os.time() - (x.fin or x.e) >= (e.viendo() and CALMA_VIENDO_S or SEGUIDOS_S)
    local toca = acabadas > 0 and van >= VIENDO_MS or #c.ss > 0 and van >= VIENDO_MS or quieto and van >= cada or #c.alq > 0 and van >= VIENDO_MS or #c.orden > 0 and van >= (e.viendo() and VIENDO_MS or c.reglas.nuevo and SOLO_MS or AHORRO_MS) or c.contado ~= c.registro and van >= VIENDO_MS
    if not toca or not e.enlazado() or not e.libre() then return end
    if c.salidos.h ~= hora then c.salidos = { h = hora, n = 0 } end
    local hs, ss, at, er = {}, {}, {}, {}
    for i = 1, acabadas do hs[i] = { h = c.hs[i].h, p = c.hs[i].p, s = c.hs[i].s, c = #c.hs[i].c > 0 and c.hs[i].c or nil } end
    for i = 1, math.min(#c.ss, SESIONES_MENSAJE) do ss[i] = c.ss[i] end
    for i = 1, math.min(#c.at, ATASCOS_MENSAJE) do at[i] = { e = c.at[i].e, ms = c.at[i].ms, n = c.at[i].n, an = #c.at[i].an > 0 and c.at[i].an or nil } end
    while c.orden[1] and #er < ERRORES_MENSAJE and c.salidos.n < ERRORES_HORA do
      local clave = table.remove(c.orden, 1)
      er[#er + 1], c.er[clave] = c.er[clave], nil
      c.salidos.n = c.salidos.n + 1
    end
    local al = {}
    for i = 1, #c.alq do al[i] = c.alq[i] end
    c.id = c.id % 2147483000 + 1
    c.vuelo = { id = c.id, hs = #hs, ss = #ss, at = #at, al = #al, er = er, en = ahora }
    c.enviado, c.contado = ahora, c.registro
    local function lleno(x) return #x > 0 and x or nil end
    e.enviar({ t = "sonhist", id = c.id, rg = c.registro, hs = lleno(hs), ss = lleno(ss), at = lleno(at), er = lleno(er), al = lleno(al) })
  end

  local function mirarRegistro(ahora)
    if ahora - c.miradoEn < (e.viendo() and REGISTRO_VIENDO_MS or REGISTRO_MS) then return end
    c.miradoEn = ahora
    local donde = GetConvar("huddle_sonda_registro", "")
    if donde == "" or donde == "0" then
      c.registro = "apagado"
      return
    end
    if c.registro ~= "bloqueado" then TriggerEvent("huddle:sonda:registro", donde) end
  end

  local programar

  local function segundo(ahora, turno)
    if not encendida() then
      parar()
      return
    end
    local p = c.punto
    local gente = GetNumPlayerIndices()
    p.js, p.jn, p.jx = p.js + gente, p.jn + 1, math.max(p.jx, gente)
    if next(c.reglas) then vigilar(gente) end
    if c.franja then programar(gente) end
    if os.time() // PUNTO_S ~= p.q then
      c.punto = nuevoPunto()
      if c.historial then
        c.cerrando = ahora
        aparte(function()
          cerrarPunto(p, turno)
          c.cerrando = nil
        end)
      elseif #c.at > 0 then guardar() end
    end
    if c.repaso and ahora >= c.repaso then
      c.repaso = nil
      if c.historial then aparte(function() repasarVersiones(turno) end) end
    end
    colgarCambios()
    mirarRegistro(ahora)
    if c.vuelo and ahora - c.vuelo.en >= c.espera then soltarVuelo(false) end
    if not c.vuelo then mandar(ahora) end
  end

  local function abrirSesion(turno)
    local subida = nil
    e.medir(function(_, _, _, s) subida = type(s) == "number" and s >= 0 and math.floor(s) or false end)
    local hasta = GetGameTimer() + RECOGIDA_MS
    while subida == nil and GetGameTimer() < hasta do Wait(50) end
    if c.turno ~= turno then return end
    local en = os.time()
    local inicio = en - (subida or GetGameTimer() // 1000)
    local s = c.s
    if s and math.abs(s.i - inicio) < MISMA_SESION_S then return end
    if s and s.i < inicio and c.historial then
      c.ss[#c.ss + 1] = vistaSesion(s)
      while #c.ss > SESIONES_MENSAJE * 2 do
        table.remove(c.ss, 1)
        c.vuelo = nil
      end
    end
    c.s = { i = inicio, u = en, jx = GetNumPlayerIndices(), at = 0, er = 0, fu = false }
    guardar()
  end

  local function recordar()
    if c.recordado then return end
    c.recordado = true
    local x = leerKvp(KVP_ESTADO)
    if not x or x.v ~= 1 then return end
    c.hs, c.ss, c.at = tabla(x.hs), tabla(x.ss), tabla(x.at)
    for _, h in ipairs(c.hs) do h.p, h.c = tabla(h.p), tabla(h.c) end
    for _, a in ipairs(c.at) do a.an = tabla(a.an) end
    local s = x.s
    if type(s) == "table" and math.tointeger(s.i) and math.tointeger(s.u) then
      s.jx, s.at, s.er = math.tointeger(s.jx) or 0, math.tointeger(s.at) or 0, math.tointeger(s.er) or 0
      c.s = s
    end
    c.historial = x.h == true
    c.al, c.alq, c.programadaEn = tabla(x.al), tabla(x.alq), math.tointeger(x.pe)
    fijarReglas(tabla(x.rg))
    c.franja = type(x.fr) == "table" and math.tointeger(x.fr[1]) and math.tointeger(x.fr[2]) and math.tointeger(x.fr[3]) and x.fr or nil
    c.testigo = type(x.mt) == "string" and #x.mt == 64 and x.mt or nil
  end

  local function empezar()
    if c.turno or c.rota or not encendida() then return end
    local turno = {}
    c.turno, c.punto, c.base, c.previo = turno, nuevoPunto(), nil, nil
    c.repaso = GetGameTimer() + VERSIONES_MS
    pedirPerf(function(r)
      if c.turno == turno and not c.base then c.base = r end
    end)
    aparte(function() abrirSesion(turno) end)
    CreateThread(function()
      local ultimo = 0
      while c.turno == turno do
        local espera = 0
        local bien, motivo = pcall(function()
          local ahora = GetGameTimer()
          if c.previo then
            local dt = ahora - c.previo
            if dt > 0 then
              local p, caja = c.punto, math.min(dt, TICK_MAXIMO)
              p.cuentas[caja], p.n = (p.cuentas[caja] or 0) + 1, p.n + 1
              local v = c.vistas.lento
              if v and not c.midiendo then v.cuentas[caja], v.n = (v.cuentas[caja] or 0) + 1, v.n + 1 end
              if dt > PICO_MS then atasco(dt) end
            end
          end
          c.previo = ahora
          if ahora - ultimo >= 1000 and c.s then
            ultimo = ahora
            segundo(ahora, turno)
          end
        end)
        if not bien then
          c.previo = nil
          falla(motivo)
          espera = 1000
        end
        if c.turno ~= turno then return end
        Wait(espera)
      end
    end)
  end

  function parar()
    c.turno = nil
    c.vuelo = nil
    c.previo = nil
  end

  local function acabarMedida(id, texto, fallo)
    local m = c.midiendo
    if not m or m.id ~= id then return end
    c.midiendo = nil
    if type(texto) == "string" and texto:sub(1, 1) == "{" then
      e.crudo('{"t":"sonmed","id":"' .. id .. '","m":' .. texto .. "}")
    else
      e.crudo(json.encode({ t = "sonmed", id = id, f = type(fallo) == "string" and fallo ~= "" and fallo or "fallo" }))
    end
  end

  local function grabando()
    local r = type(ProfilerIsRecording) == "function" and ProfilerIsRecording()
    return r == true or r == 1
  end

  local function vetoMedir(d)
    if not c.permiso then return "sin_permiso_local", "funcion" end
    if not encendida() or c.rota then return "sin_permiso_local", "sonda" end
    if GetConvarInt("huddle_sonda_medir", 0) ~= 1 then return "sin_permiso_local", "medir" end
    if not IsPrincipalAceAllowed("resource." .. e.recurso, "command.profiler") then return "sin_permiso_local", "ace" end
    if d.r ~= nil and not (type(d.r) == "string" and #d.r <= 64 and d.r:match("^[%w_%-%.]+$") and d.r ~= e.recurso and GetResourceState(d.r) == "started") then return "rechazada", "recurso" end
    if c.midiendo then return "rechazada", "ocupado" end
    if grabando() then return "rechazada", "grabando" end
    local ahora = GetGameTimer()
    if c.medidaEn and ahora - c.medidaEn < MEDIR_CADA_MS then return "rechazada", "pronto" end
    if c.atascoEn and ahora - c.atascoEn < MEDIR_CALMA_MS then return "rechazada", "atasco" end
    if d.conf ~= true and GetNumPlayerIndices() > GetConvarInt("sv_maxclients", 48) * 0.9 then return "rechazada", "lleno" end
    return nil
  end

  local function grabar(id, segundos, recurso)
    local ruta = GetResourcePath(e.recurso)
    if type(ruta) ~= "string" or ruta:find('[%c";]') then return "no_legible" end
    TriggerEvent("huddle:sonda:borra")
    ExecuteCommand((recurso and "profiler resource " .. recurso .. " " or "profiler record ") .. FOTOGRAMAS[segundos])
    Wait(1000)
    if not grabando() then return "no_graba" end
    local hasta = GetGameTimer() + segundos * 3000 + 10000
    while grabando() and GetGameTimer() < hasta do Wait(250) end
    if grabando() then ExecuteCommand("profiler record stop") end
    Wait(250)
    ExecuteCommand(('profiler save "%s/medida-huddle.bin"'):format(ruta))
    TriggerEvent("huddle:sonda:traza", id, MEDIR_LEE_MS, recurso ~= nil)
    Wait(MEDIR_LEE_MS + 5000)
    return "no_legible"
  end

  local function medirAhora(id, segundos, recurso)
    c.midiendo, c.medidaEn = { id = id }, GetGameTimer()
    CreateThread(function()
      local bien, fallo = pcall(grabar, id, segundos, recurso)
      acabarMedida(id, nil, bien and fallo or "fallo")
    end)
  end

  function programar(gente)
    local en = os.time()
    if en - (c.vistas.programada or 0) < PROGRAMADA_REPASO_S then return end
    c.vistas.programada = en
    if c.programadaEn and en - c.programadaEn < PROGRAMADA_CADA_S then return end
    if not FOTOGRAMAS[c.franja[3]] or not Huddle.diagnostico.enFranja(c.franja, en // 60 % 1440) then return end
    if gente > GetConvarInt("sv_maxclients", 48) * 0.5 or not e.enlazado() or vetoMedir({}) then return end
    c.programadaEn = en
    guardar()
    print(e.T("med_programada", { s = c.franja[3] }))
    medirAhora(ID_PROGRAMADA, c.franja[3], nil)
  end

  function c.atender(o, responder)
    local hecho, d = pcall(json.decode, o.d)
    d = hecho and type(d) == "table" and d or {}
    local segundos = math.tointeger(d.s)
    if not FOTOGRAMAS[segundos or 0] then
      responder("rechazada", "datos")
      return
    end
    local estado, detalle = vetoMedir(d)
    if estado then
      responder(estado, detalle)
      return
    end
    local por = Huddle.staff.nombre(d.por)
    print(e.T("med_linea", { por = por ~= "" and por or "Huddle", s = segundos }))
    responder("hecho", nil)
    medirAhora(o.id, segundos, d.r)
  end

  local function metricas()
    local l, s = {}, c.s
    local function linea(nombre, tipo, ayuda, valores)
      l[#l + 1] = ("# HELP %s %s\n# TYPE %s %s"):format(nombre, ayuda, nombre, tipo)
      for _, v in ipairs(valores) do l[#l + 1] = ("%s%s %s"):format(nombre, v[1], tostring(v[2])) end
    end
    linea("huddle_players", "gauge", "Players online.", { { "", GetNumPlayerIndices() } })
    linea("huddle_players_max", "gauge", "Server slots.", { { "", GetConvarInt("sv_maxclients", 48) } })
    local t = c.punto and Huddle.diagnostico.trio(c.punto.cuentas, c.punto.n)
    if t then linea("huddle_tick_interval_milliseconds", "gauge", "Time between ticks in the current quarter of an hour.", { { '{quantile="0.5"}', t[1] }, { '{quantile="0.95"}', t[2] }, { '{quantile="1"}', t[3] } }) end
    if s then
      linea("huddle_uptime_seconds", "gauge", "Seconds since the server started.", { { "", math.max(0, os.time() - s.i) } })
      linea("huddle_hitches_total", "counter", "Hitches over 150 ms since the server started.", { { "", s.at } })
      linea("huddle_errors_total", "counter", "Errors seen since the server started.", { { "", s.er } })
    end
    local u = c.ultimo
    if u.hilos then linea("huddle_main_thread_milliseconds", "gauge", "Main thread tick time in the last quarter of an hour.", { { '{quantile="0.5"}', u.hilos[1] }, { '{quantile="0.95"}', u.hilos[2] } }) end
    if u.memoria then linea("huddle_memory_megabytes", "gauge", "Server process memory, read every quarter of an hour.", { { "", u.memoria } }) end
    if u.entidades then linea("huddle_entities", "gauge", "Entities, read every quarter of an hour.", { { '{type="vehicle"}', u.entidades[1] }, { '{type="ped"}', u.entidades[2] }, { '{type="object"}', u.entidades[3] } }) end
    return table.concat(l, "\n") .. "\n"
  end

  local servido = { en = -METRICAS_MS, texto = "", s = 0, n = 0, malos = {} }

  local function servir(req, res)
    local function contestar(codigo, texto, cabeceras)
      cabeceras = cabeceras or {}
      cabeceras["Cache-Control"], cabeceras["X-Content-Type-Options"] = "no-store", "nosniff"
      cabeceras["Content-Type"] = cabeceras["Content-Type"] or "text/plain; charset=utf-8"
      res.writeHead(codigo, cabeceras)
      res.send(texto)
    end
    if req.path ~= "/metricas" or req.method ~= "GET" or not c.turno or not c.testigo or GetConvarInt("huddle_sonda_metricas", 0) ~= 1 then return contestar(404, "") end
    local ahora = GetGameTimer()
    if servido.s ~= ahora // 1000 then servido.s, servido.n, servido.malos = ahora // 1000, 0, {} end
    local dado = nil
    for nombre, valor in pairs(type(req.headers) == "table" and req.headers or {}) do
      if type(nombre) == "string" and nombre:lower() == "authorization" and type(valor) == "string" and #valor <= 120 then dado = valor:match("^[Bb]earer (%S+)$") end
    end
    local function rechazar() contestar(401, "", { ["WWW-Authenticate"] = "Bearer" }) end
    if not dado or #dado ~= 48 or dado:sub(1, 5) ~= "hgme_" then return rechazar() end
    local quien = tostring(req.address):gsub(":%d+$", "")
    local malos = servido.malos[quien] or 0
    if malos >= METRICAS_SEGUNDO then return contestar(429, "", { ["Retry-After"] = "1" }) end
    if not Huddle.igualesSeguro(Huddle.sha256(dado), c.testigo) then
      servido.malos[quien] = malos + 1
      return rechazar()
    end
    servido.n = servido.n + 1
    if servido.n > METRICAS_SEGUNDO then return contestar(429, "", { ["Retry-After"] = "1" }) end
    if ahora - servido.en >= METRICAS_MS then servido.en, servido.texto = ahora, metricas() end
    contestar(200, servido.texto, { ["Content-Type"] = "text/plain; version=0.0.4; charset=utf-8" })
  end

  function c.servir(req, res)
    if pcall(servir, req, res) then return end
    pcall(function()
      res.writeHead(500, {})
      res.send("")
    end)
  end

  function c.pedido(nombre)
    if type(nombre) == "string" then c.deHuddle[nombre] = GetGameTimer() end
  end

  c.fijar = segura(function(permiso)
    c.permiso = permiso == true
    if not c.permiso then
      parar()
      if c.recordado or GetResourceKvpString(KVP_ESTADO) then
        c.recordado, c.historial, c.hs, c.ss, c.at, c.er, c.orden, c.s = true, false, {}, {}, {}, {}, {}, nil
        c.reglas, c.al, c.alq, c.vistas, c.franja, c.programadaEn, c.testigo, c.ultimo = {}, {}, {}, {}, nil, nil, nil, {}
        DeleteResourceKvpNoSync(KVP_ESTADO)
        DeleteResourceKvpNoSync(KVP_VERSIONES)
        c.versiones = nil
      end
    end
  end)

  c.soltar = segura(function() soltarVuelo(false) end)

  c.guardar = segura(function()
    if c.turno then guardar() end
  end)

  local atender = segura(function(m)
    if m.t == "sonok" then
      if c.vuelo and m.id == c.vuelo.id then soltarVuelo(true) end
      return
    end
    if not c.permiso then return end
    recordar()
    local antes = c.historial
    c.historial = m.h == true
    if type(m.al) == "table" then fijarReglas(m.al) end
    local fr = m.fr
    c.franja = type(fr) == "table" and math.tointeger(fr[1]) and math.tointeger(fr[2]) and math.tointeger(fr[3]) and fr or nil
    c.testigo = type(m.mt) == "string" and #m.mt == 64 and m.mt:match("^%x+$") and m.mt or nil
    if antes and not c.historial then
      c.hs, c.ss, c.cambios, c.vuelo = {}, {}, nil, nil
    end
    if not antes and c.historial then c.repaso = GetGameTimer() + VERSIONES_MS end
    empezar()
    if c.turno then guardar() end
  end)

  function c.recibir(m)
    if m.t ~= "sonfija" and m.t ~= "sonok" then return false end
    atender(m)
    return true
  end

  c.arrancar = segura(function()
    if not encendida() then return end
    local x = leerKvp(KVP_ESTADO)
    if not x or x.v ~= 1 then return end
    recordar()
    c.permiso = true
    empezar()
  end)

  function c.enganchar(solo)
    AddEventHandler("huddle:sonda:errores", solo(segura(function(estado, texto)
      if REGISTROS[estado] then c.registro = estado end
      local bien, lista = pcall(json.decode, texto)
      if c.turno and bien and type(lista) == "table" then apuntarErrores(lista) end
    end)))
    AddEventHandler("huddle:sonda:resumen", solo(segura(acabarMedida)))
    local baseEn, baseN = 0, 0
    AddEventHandler("oxmysql:error", segura(function(x)
      if not c.turno or type(x) ~= "table" or type(x.message) ~= "string" then return end
      local minuto = os.time() // 60
      if baseEn ~= minuto then baseEn, baseN = minuto, 0 end
      if baseN >= 30 then return end
      baseN = baseN + 1
      TriggerEvent("huddle:sonda:limpia", type(x.resource) == "string" and x.resource:sub(1, 64) or "", x.message:sub(1, 1000))
    end))
    AddEventHandler("onResourceStart", segura(function(nombre)
      if not c.turno or nombre == e.recurso then return end
      local pedida = c.deHuddle[nombre]
      c.deHuddle[nombre] = nil
      local suya = pedida and GetGameTimer() - pedida < ANTES_MS
      suceso(suya and SUCESO.huddle or SUCESO.arranca, nombre)
      if not suya then tocado(nombre, true) end
      c.repaso = GetGameTimer() + VERSIONES_MS
    end))
    AddEventHandler("onResourceStop", segura(function(nombre)
      if nombre == e.recurso then return c.guardar() end
      if not c.turno then return end
      suceso(SUCESO.para, nombre)
      local pedida = c.deHuddle[nombre]
      if not pedida or GetGameTimer() - pedida >= ANTES_MS then tocado(nombre, false) end
    end))
    AddEventHandler("playerJoining", segura(function()
      if c.turno then suceso(SUCESO.entran, "", 1) end
    end))
    AddEventHandler("playerDropped", segura(function()
      if c.turno then suceso(SUCESO.salen, "", 1) end
    end))
  end

  return c
end
