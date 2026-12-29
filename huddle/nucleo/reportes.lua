Huddle = Huddle or {}
Huddle.reportes = {}

local M = Huddle.reportes
local DE_SERIE = { "reporte", "report" }
local COMANDOS_MAXIMOS = 3
local TEXTO_LARGO = 300
local CERCA_M = 30
local CERCANOS = 20
local ESPERA_MS = 120000
local CONFIRMA_MS = 8000
local SIN_CONFIRMAR_MS = 30000
local ENVIOS = 2
local REGISTRO_MS = 20000
local ANTES_MS = 120000
local DESPUES_MS = 10000
local RADIO_M = 100
local PERSONAS = 48
local MUESTRAS = 80
local KVP = "huddle:reportes"
local KVP_IDOS = "huddle:reportes:ido:"
local NOMBRADOS = 5
local IDOS = 1000
local IDOS_S = 86400
local VISTAS_MS = 90000000

M.CADA_MS = 2000

function M.nombres(valor, serie)
  serie = serie or DE_SERIE
  if type(valor) ~= "string" or valor:match("^%s*$") then return serie, true end
  local r, vistos = {}, {}
  for trozo in valor:gmatch("[^%s,]+") do
    local n = trozo:lower():gsub("^/", "")
    if not n:match("^[a-z0-9_]+$") or #n < 2 or #n > 24 or #r >= COMANDOS_MAXIMOS then return serie, false end
    if not vistos[n] then
      vistos[n] = true
      r[#r + 1] = n
    end
  end
  return r, #r > 0
end

function M.deOtro(nombre, recurso)
  for _, c in ipairs(GetRegisteredCommands() or {}) do
    if type(c) == "table" and type(c.name) == "string" and c.name:lower() == nombre and c.resource ~= recurso then return tostring(c.resource or "?") end
  end
  return nil
end

function M.sobre(texto, dentro, cerca)
  for _, f in ipairs(M.nombrados(texto)) do
    if dentro(f) then return f end
  end
  local suelto = tonumber(texto:match("^(%d+)%s") or "")
  suelto = suelto and math.tointeger(suelto)
  if suelto and cerca[suelto] and dentro(suelto) then return suelto end
  return nil
end

function M.nombrados(texto)
  local r, vistos = {}, {}
  for n in texto:gmatch("#(%d+)") do
    local f = #n <= 5 and math.tointeger(tonumber(n)) or nil
    if f and f >= 1 and f <= 65535 and not vistos[f] then
      vistos[f] = true
      r[#r + 1] = f
    end
  end
  return r
end

local function redondo(v)
  return math.floor(v + 0.5)
end

function M.foto(buf, f, inst, desde, corte, hasta, nombre)
  local de = {}
  for _, m in ipairs(buf) do
    if m.en >= desde and m.en <= hasta and m.j[f] then de[#de + 1] = m end
  end
  if #de == 0 then return nil end
  local base = de[1].en
  local orden, por = {}, {}
  for _, m in ipairs(de) do
    local yo = m.j[f]
    for g, p in pairs(m.j) do
      local dx, dy = p[1] - yo[1], p[2] - yo[2]
      if g == f or p[3] == yo[3] and yo[3] == inst and dx * dx + dy * dy <= RADIO_M * RADIO_M then
        local x = por[g]
        if not x then
          x = { f = g, n = nombre(g), de = g == f or nil, p = {}, d = math.huge }
          por[g] = x
          orden[#orden + 1] = x
        end
        x.d = math.min(x.d, dx * dx + dy * dy)
        if #x.p < MUESTRAS * 3 then
          x.p[#x.p + 1] = redondo((m.en - base) / 1000)
          x.p[#x.p + 1] = p[1]
          x.p[#x.p + 1] = p[2]
        end
      end
    end
  end
  table.sort(orden, function(a, b)
    if (a.de == true) ~= (b.de == true) then return a.de == true end
    if a.d ~= b.d then return a.d < b.d end
    return a.f < b.f
  end)
  local j = {}
  for i = 1, math.min(#orden, PERSONAS) do
    orden[i].d = nil
    j[i] = orden[i]
  end
  local s = math.max(1, redondo((de[#de].en - base) / 1000))
  return { s = s, en = math.max(0, math.min(s, redondo((corte - base) / 1000))), j = j }
end

function M.arranque(servidor)
  local v = GetConvar("huddle_arranque", "")
  if type(v) == "string" and v ~= "" then return v end
  v = Huddle.sha256(table.concat({ servidor, os.time(), GetGameTimer(), math.random(1, 2147483647) }, ":")):sub(1, 16)
  pcall(SetConvar, "huddle_arranque", v)
  return v
end

function M.nueva(dep)
  local T, estado = dep.T, dep.estado
  local guardado = GetResourceKvpString(KVP)
  local r = { on = guardado == "1" or guardado == "2", inst = guardado == "2", idos = {}, vistas = {}, listos = {}, enviados = {}, enfriado = {}, espera = {}, nombres = {}, choques = {}, registrado = false, registrando = false, arranque = M.arranque(dep.servidor), ultimo = 0, dicho = nil, buf = nil, fotos = {}, n = 0 }

  local function almacenar(fn, ...)
    if pcall(fn, ...) then return end
    if not r.sinAlmacen then print(T("rep_almacen")) end
    r.sinAlmacen = true
  end

  local function clavesIdos()
    local claves = {}
    local h = StartFindKvp(KVP_IDOS)
    if not h or h == -1 then return claves end
    repeat
      local k = FindKvp(h)
      claves[#claves + 1] = k
    until not k
    EndFindKvp(h)
    return claves
  end

  local function olvidarTodos()
    local claves = clavesIdos()
    for _, k in ipairs(claves) do almacenar(DeleteResourceKvpNoSync, k) end
    if #claves > 0 then almacenar(FlushResourceKvp) end
    r.idos = {}
  end

  local function podarIdos()
    local corte = os.time() - IDOS_S
    local sobran = math.max(0, #r.idos - IDOS)
    local quedan = {}
    for i, x in ipairs(r.idos) do
      if i <= sobran or x.en < corte or x.a ~= r.arranque and x.p[1] <= r.ultimo then
        almacenar(DeleteResourceKvpNoSync, x.k)
        r.sucio = true
      else
        quedan[#quedan + 1] = x
      end
    end
    r.idos = quedan
  end

  local function recordarIdo(p, a)
    local en = os.time()
    local k = KVP_IDOS .. p[1] .. ":" .. en
    r.idos[#r.idos + 1] = { k = k, en = en, a = a, p = p }
    almacenar(SetResourceKvpNoSync, k, json.encode({ en = en, a = a, p = p }))
    r.sucio = true
    if #r.idos > IDOS then podarIdos() end
  end

  local function cargarIdos()
    if not r.on then return olvidarTodos() end
    for _, f in ipairs(GetPlayers()) do r.ultimo = math.max(r.ultimo, math.tointeger(tonumber(f)) or 0) end
    local ahora = os.time()
    for _, k in ipairs(clavesIdos()) do
      local ok, x = pcall(json.decode, GetResourceKvpString(k) or "")
      local p = ok and type(x) == "table" and type(x.p) == "table" and x.p or nil
      local f = p and math.tointeger(tonumber(p[1]))
      local en = p and math.tointeger(tonumber(x.en))
      if f and en then
        r.idos[#r.idos + 1] = { k = k, en = math.min(en, ahora), a = x.a, p = { f, type(p[2]) == "string" and p[2] or "", type(p[3]) == "string" and p[3] or false, type(p[4]) == "string" and p[4] or false } }
        if x.a == r.arranque then r.ultimo = math.max(r.ultimo, f) end
      else
        almacenar(DeleteResourceKvpNoSync, k)
        r.sucio = true
      end
    end
    table.sort(r.idos, function(a, b)
      if a.en ~= b.en then return a.en < b.en end
      return a.k < b.k
    end)
    podarIdos()
  end

  local function idosDe(nombrados)
    local busca, por = {}, {}
    for _, g in ipairs(nombrados) do busca[g] = true end
    for i = #r.idos, 1, -1 do
      local p = r.idos[i].p
      if busca[p[1]] then
        por[p[1]] = por[p[1]] or {}
        table.insert(por[p[1]], p)
      end
    end
    return por
  end

  local function limpio(valor)
    return Huddle.staff.limpiar(valor, TEXTO_LARGO + 1)
  end

  function r.anuncia()
    return r.on and r.inst and GetConvarInt("huddle_mapa_instantanea", 0) == 1
  end

  local function conFoto()
    return r.anuncia() and Huddle.mapa.activo ~= nil and Huddle.mapa.activo()
  end

  local function contarEstado()
    if not r.on or not r.registrado or not dep.enlazado() then return end
    local x = {}
    for i, c in ipairs(r.choques) do x[i] = { c.n, c.r } end
    local m = { t = "repe", c = #r.nombres > 0 and r.nombres or nil, x = #x > 0 and x or nil, i = GetConvarInt("huddle_mapa_instantanea", 0) == 1 }
    local firma = json.encode(m)
    if firma == r.dicho then return end
    r.dicho = firma
    dep.enviar(m)
  end

  local function lugarDe(f)
    if GetConvar("onesync", "off") == "off" then return nil end
    local ped = GetPlayerPed(tostring(f))
    if not ped or ped == 0 then return nil end
    local ok, c = pcall(GetEntityCoords, ped)
    if not ok or not c or c.x == 0 and c.y == 0 and c.z == 0 then return nil end
    return { x = c.x, y = c.y, z = c.z, inst = GetPlayerRoutingBucket(tostring(f)) }
  end

  local function persona(f)
    local j, ref = estado.jugadores[f], estado.staff.refs[f]
    return { f, Huddle.staff.nombre(GetPlayerName(f)), ref and ref.r or false, j and j.usuario or false }
  end

  local function cercaDe(f, yo)
    local lista = {}
    if not yo then return lista end
    for g in pairs(estado.jugadores) do
      local c = g ~= f and lugarDe(g) or nil
      if c and c.inst == yo.inst then
        local dx, dy, dz = c.x - yo.x, c.y - yo.y, c.z - yo.z
        local d = dx * dx + dy * dy + dz * dz
        if d <= CERCA_M * CERCA_M then lista[#lista + 1] = { f = g, d = d } end
      end
    end
    table.sort(lista, function(a, b) return a.d < b.d end)
    return lista
  end

  local function comando(f, args, crudo)
    f = math.tointeger(tonumber(f))
    if not f or f < 1 then return end
    local nombre = r.nombres[1] or DE_SERIE[1]
    if not r.on then return dep.chat(f, T("rep_apagado")) end
    local texto = type(crudo) == "string" and crudo:match("^%S+%s+(.*)$") or nil
    texto = limpio(texto or table.concat(type(args) == "table" and args or {}, " "))
    if texto == "" then return dep.chat(f, T("rep_ayuda", { comando = nombre })) end
    if utf8.len(texto) > TEXTO_LARGO then return dep.chat(f, T("rep_largo", { n = TEXTO_LARGO })) end
    local j = estado.jugadores[f]
    if not j then return dep.chat(f, T("rep_sin_enlace")) end
    if r.enviados[f] then return dep.chat(f, T("rep_enviando")) end
    local ahora = GetGameTimer()
    local hasta = r.enfriado[j.licencia]
    if hasta and hasta > ahora then return dep.chat(f, T("rep_espera", { s = math.ceil((hasta - ahora) / 1000) })) end
    local h = dep.enlazado() and dep.huellas(f, j.usuario) or nil
    if not h then return dep.chat(f, T("rep_sin_enlace")) end
    local yo = lugarDe(f)
    local lista = cercaDe(f, yo)
    local cerca, c = {}, {}
    for i, x in ipairs(lista) do
      cerca[x.f] = true
      if i <= CERCANOS then c[i] = persona(x.f) end
    end
    local so = M.sobre(texto, function(g) return g ~= f and estado.jugadores[g] ~= nil end, cerca)
    local no, mas = {}, #lista > CERCANOS
    local function anotar(p)
      if #no < NOMBRADOS then no[#no + 1] = p else mas = true end
    end
    local nombrados = M.nombrados(texto)
    local idos = idosDe(nombrados)
    for _, g in ipairs(nombrados) do
      if g ~= f then
        if g ~= so and estado.jugadores[g] then
          local p = persona(g)
          anotar({ p[1], p[2], p[3], p[4], true })
        end
        for _, p in ipairs(idos[g] or {}) do anotar(p) end
      end
    end
    r.n = r.n + 1
    local q = Huddle.sha256(table.concat({ dep.servidor, f, os.time(), ahora, r.n, math.random(1, 2147483647) }, ":")):sub(1, 16)
    local m = { t = "reporte", q = q, e = { f = f, n = Huddle.staff.nombre(GetPlayerName(f)), i = h.i, k = #h.k > 0 and h.k or nil, l = h.l }, u = j.usuario, x = texto, p = yo and { redondo(yo.x), redondo(yo.y) } or nil, c = #c > 0 and c or nil, cn = #lista, so = so and persona(so) or nil, no = #no > 0 and no or nil, mas = mas or nil }
    r.enviados[f] = { q = q, m = m, desde = ahora, en = ahora, veces = 1, licencia = j.licencia, inst = yo and yo.inst or 0 }
    dep.enviar(m)
  end

  local function sugerir(f)
    if not r.on then return end
    for _, n in ipairs(r.nombres) do
      TriggerClientEvent("chat:addSuggestion", f, "/" .. n, T("rep_sugerencia"), { { name = T("rep_sugerencia_campo"), help = T("rep_sugerencia_ayuda") } })
    end
  end

  local function registrar()
    if r.registrado or r.registrando then return end
    r.registrando = true
    CreateThread(function()
      while GetGameTimer() < REGISTRO_MS do Wait(500) end
      local pedidos, bien = M.nombres(dep.comandos)
      if not bien then print(T("rep_nombre_malo")) end
      for _, n in ipairs(pedidos) do
        local otro = M.deOtro(n, dep.recurso)
        if otro then
          r.choques[#r.choques + 1] = { n = n, r = otro }
          print(T("rep_choque", { comando = n, nombre = otro }))
        else
          r.nombres[#r.nombres + 1] = n
          RegisterCommand(n, comando, false)
        end
      end
      if #r.nombres == 0 then print(T("rep_sin_comando")) end
      r.registrado = true
      for f in pairs(r.listos) do sugerir(f) end
      contarEstado()
    end)
  end

  local function mostrar(f, x, entrando)
    local texto = T("rep_respuesta", { texto = x.texto })
    dep.chat(f, texto)
    if entrando then
      TriggerClientEvent("huddle:aviso", f, x.id, T("rep_respuesta_titulo"), x.texto, T("rep_respuesta_cerrar"))
    else
      TriggerClientEvent("huddle:mensaje", f, T("rep_respuesta_titulo"), x.texto)
    end
    print(T("rep_consola", { por = x.por ~= "" and x.por or "Huddle", id = x.r, texto = x.texto }))
  end

  function r.fijar(m)
    r.on = m.on == true
    r.inst = m.i == true
    if r.on then SetResourceKvp(KVP, r.inst and "2" or "1") else DeleteResourceKvp(KVP) end
    if not r.on then
      r.enviados = {}
      olvidarTodos()
    end
    if not conFoto() then r.buf, r.fotos = nil, {} end
    if r.on then registrar() end
    contarEstado()
  end

  function r.recibir(m)
    if m.t == "repa" then
      r.fijar(m)
      return true
    end
    if m.t ~= "rep" then return false end
    for f, x in pairs(r.enviados) do
      if x.q == m.q then
        r.enviados[f] = nil
        if type(m.r) == "string" then
          r.enfriado[x.licencia] = x.desde + ESPERA_MS
          dep.chat(f, T("rep_enviado"))
          if conFoto() then r.fotos[#r.fotos + 1] = { id = m.r, f = f, en = x.desde, inst = x.inst } end
        elseif m.e == "espera" then
          local s = math.max(1, math.min(math.tointeger(m.s) or 120, 120))
          r.enfriado[x.licencia] = GetGameTimer() + s * 1000
          dep.chat(f, T("rep_espera", { s = s }))
        else
          dep.chat(f, T(m.e == "abiertos" and "rep_abiertos" or m.e == "lleno" and "rep_lleno" or "rep_apagado"))
        end
        break
      end
    end
    return true
  end

  function r.responder(o, hecho)
    if not r.on then return hecho("sin_permiso_local", "reportes") end
    local ok, d = pcall(json.decode, o.d)
    d = ok and type(d) == "table" and d or {}
    local texto = Huddle.staff.texto(d.texto)
    if texto == "" or not Huddle.staff.esRef(d.j) or type(d.r) ~= "string" or not d.r:match("^R%-[A-Z0-9]+$") then return hecho("rechazada", "reporte") end
    local clave = d.r .. "/" .. tostring(math.tointeger(d.m) or o.id)
    if r.vistas[clave] then return hecho("hecho", nil) end
    local x = { id = o.id, texto = texto, r = d.r, por = Huddle.staff.nombre(d.por), clave = clave, hecho = { hecho } }
    for f, ref in pairs(estado.staff.refs) do
      if ref.r == d.j and estado.jugadores[f] then
        if r.listos[f] then
          r.vistas[clave] = GetGameTimer()
          mostrar(f, x, false)
          return hecho("hecho", nil)
        end
        r.espera[f] = r.espera[f] or {}
        for _, y in ipairs(r.espera[f]) do
          if y.clave == clave then
            y.hecho[#y.hecho + 1] = hecho
            return
          end
        end
        table.insert(r.espera[f], x)
        return
      end
    end
    hecho("objetivo_cambiado", nil)
  end

  local function contestar(x, que)
    for _, hecho in ipairs(x.hecho) do hecho(que, nil) end
  end

  function r.listo(f)
    if not estado.jugadores[f] then return end
    r.listos[f] = true
    sugerir(f)
    local cola = r.espera[f]
    r.espera[f] = nil
    for _, x in ipairs(cola or {}) do
      r.vistas[x.clave] = GetGameTimer()
      mostrar(f, x, true)
      contestar(x, "hecho")
    end
  end

  function r.faltaba(f, usuario, arranque)
    if not r.on then return end
    recordarIdo({ f, "", false, usuario or false }, arranque)
    if arranque == r.arranque then r.ultimo = math.max(r.ultimo, f) end
  end

  function r.entra(f)
    if f <= r.ultimo then return end
    r.ultimo = f
    podarIdos()
  end

  function r.salir(f)
    if r.on and estado.jugadores[f] then recordarIdo(persona(f), r.arranque) end
    r.listos[f] = nil
    r.enviados[f] = nil
    local cola = r.espera[f]
    r.espera[f] = nil
    for _, x in ipairs(cola or {}) do contestar(x, "objetivo_cambiado") end
  end

  function r.caido()
    r.dicho = nil
  end

  function r.graba()
    return conFoto()
  end

  function r.muestra(puntos)
    if not conFoto() then
      r.buf = nil
      return
    end
    local ahora = GetGameTimer()
    local j = {}
    for _, p in ipairs(puntos) do
      if not p.sin then j[p.f] = { p.x, p.y, p.inst } end
    end
    r.buf = r.buf or {}
    r.buf[#r.buf + 1] = { en = ahora, j = j }
    while r.buf[1] and ahora - r.buf[1].en > ANTES_MS + DESPUES_MS * 2 do table.remove(r.buf, 1) end
  end

  local function mandarFotos(ahora)
    for i = #r.fotos, 1, -1 do
      local x = r.fotos[i]
      if ahora - x.en >= DESPUES_MS then
        table.remove(r.fotos, i)
        local d = r.buf and M.foto(r.buf, x.f, math.max(0, math.min(255, x.inst)), x.en - ANTES_MS, x.en, x.en + DESPUES_MS, function(f) return Huddle.staff.nombre(GetPlayerName(f)) end)
        if d and dep.enlazado() then dep.enviar({ t = "repi", id = x.id, s = d.s, en = d.en, j = d.j }) end
      end
    end
  end

  function r.ronda()
    local ahora = GetGameTimer()
    if r.on and not r.registrado then registrar() end
    for f, x in pairs(r.enviados) do
      if ahora - x.en >= CONFIRMA_MS then
        if dep.enlazado() and x.veces < ENVIOS then
          x.en, x.veces = ahora, x.veces + 1
          dep.enviar(x.m)
        elseif x.veces >= ENVIOS or ahora - x.desde >= SIN_CONFIRMAR_MS then
          r.enviados[f] = nil
          dep.chat(f, T("rep_sin_confirmar"))
        end
      end
    end
    for k, hasta in pairs(r.enfriado) do
      if hasta <= ahora then r.enfriado[k] = nil end
    end
    if ahora >= (r.repaso or 0) then
      r.repaso = ahora + 60000
      podarIdos()
      if r.sucio then
        r.sucio = false
        almacenar(FlushResourceKvp)
      end
      for k, en in pairs(r.vistas) do
        if ahora - en > VISTAS_MS then r.vistas[k] = nil end
      end
    end
    if r.buf and not conFoto() then r.buf, r.fotos = nil, {} end
    if #r.fotos > 0 then mandarFotos(ahora) end
    contarEstado()
  end

  function r.revisar()
    if not r.registrado then return end
    for _, n in ipairs(r.nombres) do
      local otro = M.deOtro(n, dep.recurso)
      local ya = false
      for _, c in ipairs(r.choques) do ya = ya or c.n == n end
      if otro and not ya and #r.choques < COMANDOS_MAXIMOS then
        r.choques[#r.choques + 1] = { n = n, r = otro }
        print(T("rep_choque_tarde", { comando = n, nombre = otro }))
      end
    end
  end

  almacenar(cargarIdos)
  return r
end
