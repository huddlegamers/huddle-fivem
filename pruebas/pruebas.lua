local aqui = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = aqui .. "/?.lua;" .. package.path
local Arnes = require("arnes")
local RAIZ = aqui .. "/../huddle"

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
local LIC_A = "license:" .. string.rep("a", 40)
local LIC_B = "license:" .. string.rep("b", 40)
local LIC_C = "license:" .. string.rep("c", 40)
local VECTOR = {
  hc = "5597331b5e11a448def3bd037b7d568a3ca2ae638c1694b514f663c35efe371e",
  a = "6b561c5c9cf018c93f96cc3247a44714326af584c0e348c953d6ffe1fed5157d",
  b = "395d487c413f992e0a4ec7c3a1b9f43498250ce6783513b28007d31c9268a066",
  firma = "388ad0ce73cf65f3e33b66663d41db41ac227598b496e5fbac44744ad0211ce5"
}

local function listaVector()
  return { e = 1765900000000, c = 1766504800000, l = true, d = { { VECTOR.a, 0 }, { VECTOR.b, 1 } }, f = VECTOR.firma }
end

local function montar(servidor, convars, extra)
  extra = extra or {}
  local a = Arnes.nuevo({ servidor = servidor, convars = convars or { huddle_clave = CLAVE, huddle_url = "https://huddlegamers.com", sv_maxclients = "2" }, exports = extra.exports, estados = extra.estados })
  Arnes.instalar(a)
  Huddle = nil
  Arnes.cargar(a, RAIZ)
  return a
end

local function responder(fn)
  return function(p)
    local r = fn(p.cuerpo, p)
    if r == false then return nil end
    return 200, Arnes.json.encode(r)
  end
end

local function entradaDe(cuerpo, respuesta)
  local r = {}
  for _, e in ipairs(cuerpo.entradas or {}) do r[#r + 1] = respuesta(e) end
  return r
end

prueba("sha256 y hmac coinciden con el servidor", function()
  dofile(RAIZ .. "/nucleo/sha256.lua")
  igual(Huddle.sha256(CLAVE), VECTOR.hc, "huella de la clave")
  igual(Huddle.sha256(LIC_A), VECTOR.a, "huella de la licencia")
end)

prueba("la lista firmada por Huddle se verifica y una lista tocada no", function()
  dofile(RAIZ .. "/nucleo/sha256.lua")
  dofile(RAIZ .. "/nucleo/lista.lua")
  verdad(Huddle.lista.verificar("AbCdEfGhIjKl", VECTOR.hc, listaVector()), "firma buena")
  local tocada = listaVector()
  tocada.d[1][2] = 1
  verdad(not Huddle.lista.verificar("AbCdEfGhIjKl", VECTOR.hc, tocada), "staff añadido a mano")
  local otra = listaVector()
  otra.d[#otra.d + 1] = { Huddle.sha256(LIC_C), 0 }
  verdad(not Huddle.lista.verificar("AbCdEfGhIjKl", VECTOR.hc, otra), "entrada añadida")
  verdad(not Huddle.lista.verificar("OtroServidor", VECTOR.hc, listaVector()), "otro servidor")
  verdad(not Huddle.lista.verificar("AbCdEfGhIjKl", Huddle.sha256("otra"), listaVector()), "otra clave")
end)

prueba("con la lista guardada entra quien estaba, el staff siempre y, caducada, solo el staff", function()
  dofile(RAIZ .. "/nucleo/sha256.lua")
  dofile(RAIZ .. "/nucleo/lista.lua")
  local l = listaVector()
  local i = Huddle.lista.indice(l)
  igual(Huddle.lista.admite(l, i, LIC_A, l.e).t, "dentro")
  igual(Huddle.lista.admite(l, i, LIC_C, l.e).t, "fuera")
  local s = Huddle.lista.admite(l, i, LIC_B, l.c + 1)
  igual(s.t, "dentro")
  igual(s.staff, true)
  igual(Huddle.lista.admite(l, i, LIC_A, l.c + 1).t, "fuera")
  l.l = false
  igual(Huddle.lista.admite(l, i, LIC_C, l.e).t, "dentro", "sin lista blanca")
end)

prueba("cola: el staff primero, luego la prioridad, plazas reservadas y gracia al que se cae", function()
  dofile(RAIZ .. "/nucleo/cola.lua")
  local c = Huddle.cola.nueva()
  c:entrar(1, 0, false)
  c:entrar(2, 10, false)
  c:entrar(3, 0, true)
  igual(c:puesto(3), 1)
  igual(c:puesto(2), 2)
  igual(c:puesto(1), 3)
  verdad(c:puedePasar(3, 8, 10, 2), "staff pasa")
  verdad(not c:puedePasar(2, 8, 10, 2), "uno a uno")
  c:salir(3)
  verdad(c:puedePasar(2, 9, 10, 2), "prioridad usa plaza reservada")
  c:salir(2)
  verdad(not c:puedePasar(1, 8, 10, 2), "normal no usa reservadas")
  verdad(c:puedePasar(1, 7, 10, 2), "normal con plazas libres")
  verdad(not c:puedePasar(1, 10, 10, 0), "lleno")
  c:caido("U1", 1000)
  igual(c:prioridadCon("U1", 0, 5, 1000 + 4 * 60000), 100, "dentro de la gracia")
  igual(c:prioridadCon("U1", 0, 5, 1000 + 6 * 60000), 0, "gracia pasada")
  igual(c:prioridadCon("U1", 0, 0, 2000), 0, "sin gracia")
end)

prueba("textos en español e inglés con datos", function()
  dofile(RAIZ .. "/nucleo/textos.lua")
  igual(Huddle.textos("es")("cola_puesto", { puesto = 3, total = 9 }), "Puesto 3 de 9")
  igual(Huddle.textos("en")("cola_puesto", { puesto = 3, total = 9 }), "Position 3 of 9")
  igual(Huddle.textos("xx")("cola_titulo"), "Estás en la cola")
  igual(Huddle.textos("es")("fuera_sin_rol", { comunidad = "100% RP" }):find("100% RP", 1, true) ~= nil, true)
end)

prueba("sin clave o con dirección http ajena el recurso no sale a la red", function()
  local a = montar(function() error("no debía pedir") end, { huddle_clave = "", huddle_url = "https://huddlegamers.com" })
  Arnes.avanzar(a, 3000)
  igual(#a.peticiones, 0)
  verdad(a.impresos[1]:find("huddle_clave", 1, true), "aviso de clave")
  a = montar(function() error("no debía pedir") end, { huddle_clave = CLAVE, huddle_url = "http://ejemplo.net" })
  Arnes.avanzar(a, 3000)
  igual(#a.peticiones, 0)
end)

prueba("vinculado y con rol: entra, recibe sus grupos ACE y se quitan al salir", function()
  local a = montar(responder(function(c)
    return {
      v = 1,
      comunidad = "Los Santos RP",
      ajustes = { exigir = true, plazas = 0, graciaMin = 5, lista = true },
      entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIO0001", staff = false, prioridad = 0, grupos = { "policia", "hg_ems" } } end)
    }
  end))
  local d = Arnes.conectar(a, 70001, { license = LIC_A, fivem = "fivem:123" })
  Arnes.avanzar(a, 3000)
  verdad(d.hecho, "terminó")
  igual(d.motivo, nil, "sin motivo")
  local cuerpo
  for _, p in ipairs(a.peticiones) do
    if p.cuerpo.entradas then cuerpo = p.cuerpo end
  end
  igual(cuerpo.entradas[1].licencia, LIC_A)
  igual(cuerpo.entradas[1].fivem, "fivem:123")
  igual(a.peticiones[1].cabeceras.Authorization, "Bearer " .. CLAVE)
  local ordenes = table.concat(a.ordenes, "|")
  verdad(ordenes:find("add_principal identifier." .. LIC_A .. " group.policia", 1, true), ordenes)
  verdad(ordenes:find("add_principal identifier." .. LIC_A .. " group.hg_ems", 1, true), ordenes)
  Arnes.unir(a, 70001, 5)
  Arnes.irse(a, 5)
  ordenes = table.concat(a.ordenes, "|")
  verdad(ordenes:find("remove_principal identifier." .. LIC_A .. " group.policia", 1, true), ordenes)
end)

prueba("grupos y licencias con caracteres raros nunca llegan a la consola", function()
  local a = montar(responder(function(c)
    return { v = 1, ajustes = {}, entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIO0001", grupos = { "admin; quit", "ok\nquit", "BIEN", "bien" } } end) }
  end))
  local d = Arnes.conectar(a, 70002, { license = LIC_A })
  Arnes.avanzar(a, 3000)
  verdad(d.hecho)
  igual(#a.ordenes, 1, table.concat(a.ordenes, "|"))
  igual(a.ordenes[1], "add_principal identifier." .. LIC_A .. " group.bien")
  local b = Arnes.conectar(a, 70003, { license = "license:abc; quit" })
  Arnes.avanzar(a, 500)
  verdad(b.hecho)
  verdad(b.motivo ~= nil, "rechazado sin licencia válida")
end)

prueba("sin vínculo: enseña el código, lo vuelve a preguntar y entra al vincular", function()
  local vinculado = false
  local a = montar(responder(function(c)
    return {
      v = 1,
      comunidad = "Los Santos RP",
      ajustes = { exigir = true, plazas = 0, graciaMin = 5, lista = true },
      entradas = entradaDe(c, function(e)
        if vinculado then return { f = e.f, t = "dentro", usuario = "01JUSUARIO0002", grupos = {} } end
        return { f = e.f, t = "codigo", codigo = e.codigo and "ABCD-EFGH" or "ABCD-EFGH", caducaMs = 600000, opcional = false }
      end)
    }
  end))
  local d = Arnes.conectar(a, 70004, { license = LIC_B })
  Arnes.avanzar(a, 2000)
  verdad(not d.hecho, "espera")
  local t = d.tarjetas[#d.tarjetas]
  igual(t.type, "AdaptiveCard")
  igual(t.body[3].text, "ABCD-EFGH")
  verdad(t.body[2].text:find("Los Santos RP", 1, true), "nombre de la comunidad")
  igual(#t.actions, 1, "no hay saltar si es obligatorio")
  vinculado = true
  d.responder({ accion = "comprobar" })
  Arnes.avanzar(a, 3000)
  verdad(d.hecho, "entró")
  igual(d.motivo, nil)
  local reenviado = false
  for _, p in ipairs(a.peticiones) do
    if p.cuerpo.entradas and p.cuerpo.entradas[1].codigo == "ABCD-EFGH" then reenviado = true end
  end
  verdad(reenviado, "manda el código que ya enseñó")
end)

prueba("vincular opcional: «Entrar sin vincular» deja pasar", function()
  local a = montar(responder(function(c)
    return { v = 1, ajustes = { exigir = false }, entradas = entradaDe(c, function(e) return { f = e.f, t = "codigo", codigo = "WXYZ-2345", caducaMs = 600000, opcional = true } end) }
  end))
  local d = Arnes.conectar(a, 70005, { license = LIC_C })
  Arnes.avanzar(a, 2000)
  local t = d.tarjetas[#d.tarjetas]
  igual(#t.actions, 2)
  d.responder({ accion = "saltar" })
  Arnes.avanzar(a, 1000)
  verdad(d.hecho)
  igual(d.motivo, nil)
end)

prueba("sin el rol de la lista blanca: mensaje claro con la comunidad", function()
  local a = montar(responder(function(c)
    return { v = 1, comunidad = "Los Santos RP", ajustes = { lista = true }, entradas = entradaDe(c, function(e) return { f = e.f, t = "fuera", motivo = "sin_rol" } end) }
  end))
  local d = Arnes.conectar(a, 70006, { license = LIC_A })
  Arnes.avanzar(a, 3000)
  verdad(d.hecho)
  verdad(d.motivo:find("lista blanca", 1, true) and d.motivo:find("Los Santos RP", 1, true), d.motivo)
end)

prueba("si Huddle cae usa la última lista buena guardada; una tocada a mano no vale", function()
  local a = montar(function() return nil end)
  a.ficheros["cache-lista.json"] = Arnes.json.encode(listaVector())
  Huddle = nil
  Arnes.cargar(a, RAIZ)
  a.epoca = 1765900000 + 60
  local d = Arnes.conectar(a, 70007, { license = LIC_A })
  Arnes.avanzar(a, 20000)
  verdad(d.hecho, "terminó")
  igual(d.motivo, nil, "dentro con la lista guardada")
  local e = Arnes.conectar(a, 70008, { license = LIC_C })
  Arnes.avanzar(a, 20000)
  verdad(e.motivo and e.motivo:find("no responde", 1, true), tostring(e.motivo))
  local mala = listaVector()
  mala.d[#mala.d + 1] = { Huddle.sha256(LIC_C), 1 }
  local b = montar(function() return nil end)
  b.ficheros["cache-lista.json"] = Arnes.json.encode(mala)
  Huddle = nil
  Arnes.cargar(b, RAIZ)
  b.epoca = 1765900000 + 60
  local x = Arnes.conectar(b, 70009, { license = LIC_C })
  Arnes.avanzar(b, 20000)
  verdad(x.motivo ~= nil, "lista tocada no deja entrar")
end)

prueba("la lista nueva de Huddle se guarda solo si la firma es buena", function()
  local buena = listaVector()
  local a = montar(responder(function(c)
    if c.lista then return { v = 1, ajustes = {}, entradas = {}, lista = buena } end
    return { v = 1, ajustes = {}, entradas = {} }
  end))
  Arnes.avanzar(a, 2000)
  verdad(a.ficheros["cache-lista.json"], "guardada")
  local mala = listaVector()
  mala.f = string.rep("0", 64)
  local b = montar(responder(function() return { v = 1, ajustes = {}, entradas = {}, lista = mala } end))
  Arnes.avanzar(b, 2000)
  igual(b.ficheros["cache-lista.json"], nil)
end)

prueba("cola llena: tarjeta con el puesto y entra al quedar una plaza", function()
  local a = montar(responder(function(c)
    return { v = 1, ajustes = { plazas = 0 }, entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIO000" .. (e.f - 80000), grupos = {}, prioridad = 0 } end) }
  end))
  a.dentro[1] = true
  a.dentro[2] = true
  local d = Arnes.conectar(a, 80003, { license = LIC_A })
  Arnes.avanzar(a, 4000)
  verdad(not d.hecho, "espera en la cola")
  local t = d.tarjetas[#d.tarjetas]
  igual(t.body[2].text, "Puesto 1 de 1")
  Arnes.avanzar(a, 11000)
  local enCola = nil
  for _, p in ipairs(a.peticiones) do
    if p.cuerpo.latido then enCola = p.cuerpo.latido.cola end
  end
  igual(enCola, 1, "el latido lleva cuántos esperan en la cola")
  a.dentro[2] = nil
  Arnes.avanzar(a, 3000)
  verdad(d.hecho, "entró")
end)

prueba("latido con los jugadores vinculados y grupos al momento", function()
  local grupos = { "policia" }
  local a = montar(responder(function(c)
    local r = { v = 1, ajustes = {}, entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIO0003", grupos = { "policia" } } end) }
    if c.latido and c.latido.jugadores then r.grupos = { ["01JUSUARIO0003"] = { g = grupos, s = false, p = 0 } } end
    return r
  end))
  local d = Arnes.conectar(a, 70010, { license = LIC_A })
  Arnes.avanzar(a, 2000)
  verdad(d.hecho)
  Arnes.unir(a, 70010, 9)
  grupos = { "ems" }
  Arnes.avanzar(a, 11000)
  local ordenes = table.concat(a.ordenes, "|")
  verdad(ordenes:find("add_principal identifier." .. LIC_A .. " group.ems", 1, true), ordenes)
  verdad(ordenes:find("remove_principal identifier." .. LIC_A .. " group.policia", 1, true), ordenes)
  local visto = false
  for _, p in ipairs(a.peticiones) do
    if p.cuerpo.latido and p.cuerpo.latido.jugadores and p.cuerpo.latido.jugadores[1][2] == "01JUSUARIO0003" then visto = true end
  end
  verdad(visto, "el latido lleva la cuenta de Huddle")
end)

prueba("txAdmin: la cuenta atrás del reinicio va en el siguiente latido y un cliente no la puede falsear", function()
  local a = montar(responder(function() return { v = 1, ajustes = {}, entradas = {} } end))
  Arnes.avanzar(a, 1500)
  local antes = #a.peticiones
  Arnes.disparar(a, "txAdmin:events:scheduledRestart", "", { secondsRemaining = 300 })
  Arnes.avanzar(a, 1500)
  local ultimo = a.peticiones[#a.peticiones].cuerpo
  verdad(#a.peticiones > antes, "latido adelantado")
  verdad(ultimo.latido.reinicio <= 300 and ultimo.latido.reinicio >= 298, tostring(ultimo.latido.reinicio))
  Arnes.disparar(a, "txAdmin:events:scheduledRestartSkipped", 12, {})
  Arnes.avanzar(a, 1500)
  igual(Huddle.estado.reinicioEn ~= nil, true, "un jugador no la quita")
  Arnes.disparar(a, "txAdmin:events:scheduledRestartSkipped", "", {})
  igual(Huddle.estado.reinicioEn, nil)
end)

prueba("sin permiso ACE avisa una vez y no ejecuta nada", function()
  local a = montar(responder(function(c)
    return { v = 1, ajustes = {}, entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIO0004", grupos = { "admin" } } end) }
  end))
  a.sinAce = true
  local d = Arnes.conectar(a, 70011, { license = LIC_A })
  Arnes.avanzar(a, 2000)
  verdad(d.hecho)
  igual(#a.ordenes, 0)
  verdad(table.concat(a.impresos, "|"):find("command.add_principal", 1, true))
end)

local function avisosEnviados(a)
  local r = {}
  for _, p in ipairs(a.peticiones) do
    for _, x in ipairs(p.cuerpo.avisos or {}) do r[#r + 1] = x end
  end
  return r
end

local function movimientosEnviados(a)
  local r, lotes = {}, 0
  for _, p in ipairs(a.peticiones) do
    if p.cuerpo.movimientos then lotes = lotes + 1 end
    for _, x in ipairs(p.cuerpo.movimientos or {}) do r[#r + 1] = x end
  end
  return r, lotes
end

prueba("txAdmin: los avisos van en el lote con su tipo, recortados y sin aceptar eventos de clientes", function()
  local a = montar(responder(function() return { v = 1, ajustes = { registros = true }, entradas = {}, registros = "ok" } end), { huddle_clave = CLAVE, huddle_url = "https://huddlegamers.com", huddle_idioma = "en" })
  Arnes.avanzar(a, 1500)
  a.jugadores[7] = { ids = {}, vivo = true, nombre = "Pepe" }
  Arnes.disparar(a, "txAdmin:events:announcement", "", { author = "Admin", message = "Evento en la playa a las 22:00" })
  Arnes.disparar(a, "txAdmin:events:playerBanned", "", { author = "Mod", reason = "Trampas", targetName = "Luis", targetNetId = 3 })
  Arnes.disparar(a, "txAdmin:events:playerKicked", "", { author = "Mod", reason = "Reinicio", target = -1 })
  Arnes.disparar(a, "txAdmin:events:playerWarned", "", { author = "Mod", reason = "Conduce mejor", targetNetId = 7 })
  Arnes.disparar(a, "txAdmin:events:serverShuttingDown", "", { author = "txAdmin", delay = 120000, message = string.rep("ñ", 400) })
  Arnes.disparar(a, "txAdmin:events:announcement", 12, { author = "Tramposo", message = "falso" })
  Arnes.avanzar(a, 1500)
  local v = avisosEnviados(a)
  igual(#v, 5, "avisos")
  igual(v[1].t, "anuncio")
  igual(v[1].texto, "Evento en la playa a las 22:00")
  igual(v[2].t, "sancion")
  igual(v[2].objetivo, "Luis")
  igual(v[3].objetivo, "*", "expulsión de todos")
  igual(v[4].objetivo, "Pepe", "aviso por netid")
  igual(v[5].s, 120)
  igual(utf8.len(v[5].texto), 300, "recorte por caracteres")
  for _, x in ipairs(v) do verdad(x.autor ~= "Tramposo", "un cliente no publica") end
  local con = nil
  for _, p in ipairs(a.peticiones) do if p.cuerpo.avisos then con = p.cuerpo end end
  igual(con.idioma, "en")
end)

prueba("txAdmin: el reinicio se avisa una vez por reinicio aunque txAdmin repita la cuenta atrás", function()
  local a = montar(responder(function() return { v = 1, ajustes = { registros = true }, entradas = {} } end))
  Arnes.avanzar(a, 1500)
  Arnes.disparar(a, "txAdmin:events:scheduledRestart", "", { secondsRemaining = 1800 })
  Arnes.avanzar(a, 600000)
  Arnes.disparar(a, "txAdmin:events:scheduledRestart", "", { secondsRemaining = 1200 })
  Arnes.avanzar(a, 1500)
  Arnes.disparar(a, "txAdmin:events:scheduledRestartSkipped", "", { author = "Ana" })
  Arnes.disparar(a, "txAdmin:events:scheduledRestart", "", { secondsRemaining = 900 })
  Arnes.avanzar(a, 1500)
  local tipos = {}
  for _, x in ipairs(avisosEnviados(a)) do tipos[#tipos + 1] = x.t end
  igual(table.concat(tipos, ","), "reinicio,reinicio_saltado,reinicio")
end)

prueba("avisos: como mucho 16 en espera y 8 por lote", function()
  local a = montar(function() return nil end)
  Arnes.avanzar(a, 1500)
  for i = 1, 20 do Arnes.disparar(a, "txAdmin:events:announcement", "", { author = "A", message = "n" .. i }) end
  igual(#Huddle.estado.avisos, 16)
  Huddle.estado.enEnvio = nil
  local antes = #a.peticiones
  Arnes.paso(a, 1000)
  local ultimo = a.peticiones[#a.peticiones].cuerpo
  verdad(#a.peticiones > antes)
  igual(#ultimo.avisos, 8)
  igual(#Huddle.estado.avisos, 8)
end)

prueba("entradas y salidas: se agrupan en un lote cada dos minutos y llevan la cuenta de Huddle si la hay", function()
  local a = montar(responder(function(c)
    return { v = 1, ajustes = { registros = true }, entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = e.licencia == LIC_A and "01JUSUARIO0005" or nil, grupos = {} } end) }
  end))
  local d1 = Arnes.conectar(a, 70020, { license = LIC_A })
  local d2 = Arnes.conectar(a, 70021, { license = LIC_B })
  Arnes.avanzar(a, 2000)
  verdad(d1.hecho and d2.hecho)
  Arnes.unir(a, 70020, 21)
  Arnes.unir(a, 70021, 22)
  Arnes.avanzar(a, 30000)
  Arnes.irse(a, 21)
  Arnes.avanzar(a, 30000)
  local _, lotes = movimientosEnviados(a)
  igual(lotes, 0, "todavía agrupando")
  Arnes.avanzar(a, 65000)
  local m, l2 = movimientosEnviados(a)
  igual(l2, 1)
  igual(#m, 3)
  igual(m[1].t, "e")
  igual(m[1].u, "01JUSUARIO0005")
  igual(m[2].u, nil, "sin cuenta")
  igual(m[3].t, "s")
  igual(m[3].u, "01JUSUARIO0005")
end)

prueba("registros apagados: se vacía la cola y no se anota nada más", function()
  local a = montar(responder(function() return { v = 1, ajustes = { registros = false }, entradas = {} } end))
  Arnes.disparar(a, "txAdmin:events:announcement", "", { author = "A", message = "antes" })
  Arnes.avanzar(a, 1500)
  Arnes.disparar(a, "txAdmin:events:announcement", "", { author = "A", message = "después" })
  Arnes.avanzar(a, 1500)
  igual(#Huddle.estado.avisos, 0)
  for _, x in ipairs(avisosEnviados(a)) do verdad(x.texto ~= "después") end
end)

prueba("sin Huddle RP instalado avisa una vez en la consola", function()
  local a = montar(responder(function() return { v = 1, ajustes = { registros = true }, entradas = {}, registros = "sin_ayudante" } end))
  Arnes.disparar(a, "txAdmin:events:announcement", "", { author = "A", message = "uno" })
  Arnes.avanzar(a, 1500)
  Arnes.disparar(a, "txAdmin:events:announcement", "", { author = "A", message = "dos" })
  Arnes.avanzar(a, 1500)
  local n = 0
  for _, x in ipairs(a.impresos) do if x:find("Huddle RP", 1, true) then n = n + 1 end end
  igual(n, 1)
end)

local function esxFalso()
  local esx = { jugadores = {}, cambios = {} }
  function esx.GetPlayerFromId(f) return esx.jugadores[f] end
  function esx.cargar(f, grupo)
    local x = { grupo = grupo }
    x.getGroup = function() return x.grupo end
    x.setGroup = function(g)
      x.grupo = g
      esx.cambios[#esx.cambios + 1] = f .. ":" .. g
    end
    esx.jugadores[f] = x
    return x
  end
  return esx
end

local function conGrupos(usuario, grupos)
  return responder(function(c)
    local r = { v = 1, ajustes = {}, entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = usuario, grupos = grupos() } end) }
    if c.latido and c.latido.jugadores then
      r.grupos = {}
      for _, j in ipairs(c.latido.jugadores) do r.grupos[j[2]] = { g = grupos(), s = false, p = 0 } end
    end
    return r
  end)
end

local function ordenesCon(a, texto)
  local n = 0
  for _, o in ipairs(a.ordenes) do if o:find(texto, 1, true) then n = n + 1 end end
  return n
end

prueba("ESX: el grupo se pone cuando ESX carga al jugador, después de entrar, aunque Huddle no cambie los grupos", function()
  local esx = esxFalso()
  local a = montar(conGrupos("01JUSUARIO0005", function() return { "admin" } end), nil, { exports = { es_extended = { getSharedObject = function() return esx end } }, estados = { es_extended = "started" } })
  local d = Arnes.conectar(a, 70020, { license = LIC_A })
  Arnes.avanzar(a, 2000)
  verdad(d.hecho, "entró")
  Arnes.unir(a, 70020, 11)
  Arnes.avanzar(a, 11000)
  igual(#esx.cambios, 0, "ESX aún no tiene al jugador")
  local x = esx.cargar(11, "user")
  Arnes.disparar(a, "esx:playerLoaded", "", 11, x, false)
  igual(x.grupo, "admin", "grupo al cargar")
  Arnes.avanzar(a, 11000)
  igual(#esx.cambios, 1, "una sola vez")
  local otro = esx.cargar(12, "user")
  Arnes.disparar(a, "esx:playerLoaded", "", 12, otro, false)
  igual(otro.grupo, "user", "quien no pasó por Huddle no cambia")
end)

prueba("playerJoining con el id temporal de otro jugador no le quita sus datos ni sus grupos", function()
  local esx = esxFalso()
  local a = montar(conGrupos("01JUSUARIO0005", function() return { "admin" } end), nil, { exports = { es_extended = { getSharedObject = function() return esx end } }, estados = { es_extended = "started" } })
  local d = Arnes.conectar(a, 70030, { license = LIC_A })
  Arnes.avanzar(a, 2000)
  verdad(d.hecho, "la víctima pasó la cola")
  a.jugadores[77] = { ids = { license = LIC_B }, vivo = true, nombre = "Otro" }
  a.dentro[77] = true
  Arnes.disparar(a, "playerJoining", 77, "70030")
  local x = esx.cargar(77, "user")
  Arnes.disparar(a, "esx:playerLoaded", "", 77, x, false)
  Arnes.avanzar(a, 11000)
  igual(x.grupo, "user", "quien suplanta no hereda el grupo de ESX")
  igual(ordenesCon(a, "add_principal identifier." .. LIC_B), 0, "ni grupos ACE")
  Arnes.unir(a, 70030, 31)
  local v = esx.cargar(31, "user")
  Arnes.disparar(a, "esx:playerLoaded", "", 31, v, false)
  igual(v.grupo, "admin", "la víctima entra con sus datos")
end)

prueba("ESX: si el aviso de carga no llega, el siguiente latido lo reintenta", function()
  local esx = esxFalso()
  local a = montar(conGrupos("01JUSUARIO0005", function() return { "admin" } end), nil, { exports = { es_extended = { getSharedObject = function() return esx end } }, estados = { es_extended = "started" } })
  local d = Arnes.conectar(a, 70021, { license = LIC_A })
  Arnes.avanzar(a, 2000)
  verdad(d.hecho)
  Arnes.unir(a, 70021, 13)
  local x = esx.cargar(13, "user")
  Arnes.avanzar(a, 11000)
  igual(x.grupo, "admin")
end)

prueba("QBCore: refresca los comandos cuando QBCore carga al jugador", function()
  local refrescos = {}
  local qb = { Functions = {}, Commands = {}, jugadores = {} }
  qb.Functions.GetPlayer = function(f) return qb.jugadores[f] end
  qb.Commands.Refresh = function(f) refrescos[#refrescos + 1] = f end
  local a = montar(conGrupos("01JUSUARIO0007", function() return { "hg_policia" } end), nil, { exports = { ["qb-core"] = { GetCoreObject = function() return qb end } }, estados = { ["qb-core"] = "started" } })
  local d = Arnes.conectar(a, 70022, { license = LIC_B })
  Arnes.avanzar(a, 2000)
  verdad(d.hecho)
  Arnes.unir(a, 70022, 14)
  igual(#refrescos, 0, "sin jugador de QBCore no refresca")
  qb.jugadores[14] = { PlayerData = { source = 14 } }
  Arnes.disparar(a, "QBCore:Server:PlayerLoaded", "", qb.jugadores[14])
  igual(refrescos[1], 14)
end)

prueba("si Huddle cae con la tarjeta del código a la vista, decide con la lista guardada sin esperar diez minutos", function()
  local caido = false
  local a = montar(function(p)
    if caido then return nil end
    return 200, Arnes.json.encode({ v = 1, ajustes = {}, entradas = entradaDe(p.cuerpo, function(e) return { f = e.f, t = "codigo", codigo = "ABCD-EFGH", caducaMs = 600000, opcional = false } end) })
  end)
  a.ficheros["cache-lista.json"] = Arnes.json.encode(listaVector())
  Huddle = nil
  Arnes.cargar(a, RAIZ)
  a.epoca = 1765900000 + 60
  local d = Arnes.conectar(a, 70023, { license = LIC_A })
  local e = Arnes.conectar(a, 70024, { license = LIC_C })
  Arnes.avanzar(a, 3000)
  verdad(#d.tarjetas > 0 and not d.hecho, "enseña el código")
  caido = true
  Arnes.avanzar(a, 60000)
  verdad(d.hecho, "no espera diez minutos")
  igual(d.motivo, nil, "estaba en la lista guardada")
  verdad(e.hecho and e.motivo and e.motivo:find("no responde", 1, true), tostring(e.motivo))
end)

prueba("tras reiniciar el recurso se quitan los grupos ACE que puso y vuelven a quien sigue dentro", function()
  local a = montar(conGrupos("01JUSUARIO0006", function() return { "policia" } end))
  local d = Arnes.conectar(a, 70025, { license = LIC_A })
  local e = Arnes.conectar(a, 70026, { license = LIC_B })
  Arnes.avanzar(a, 2000)
  verdad(d.hecho and e.hecho)
  Arnes.unir(a, 70025, 21)
  Arnes.unir(a, 70026, 22)
  a.jugadores[21] = a.jugadores[70025]
  a.jugadores[22] = nil
  a.ordenes = {}
  Arnes.reiniciar(a, RAIZ, true)
  igual(ordenesCon(a, "remove_principal identifier." .. LIC_A .. " group.policia"), 1, table.concat(a.ordenes, "|"))
  igual(ordenesCon(a, "remove_principal identifier." .. LIC_B .. " group.policia"), 1, "también la de quien ya no está")
  Arnes.avanzar(a, 2000)
  igual(ordenesCon(a, "add_principal identifier." .. LIC_A .. " group.policia"), 1, "vuelve a quien sigue dentro")
  igual(ordenesCon(a, "add_principal identifier." .. LIC_B), 0, "no a quien se fue")
  a.ordenes = {}
  Arnes.reiniciar(a, RAIZ, false)
  igual(ordenesCon(a, "remove_principal identifier." .. LIC_A .. " group.policia"), 1, "al parar los quita una vez")
  Arnes.avanzar(a, 2000)
  igual(ordenesCon(a, "add_principal identifier." .. LIC_A .. " group.policia"), 1, "y los vuelve a dar")
  Arnes.irse(a, 21)
  igual(a.kvp["huddle:estado"], nil, "sin nadie dentro no queda nada guardado")
end)

local TESTIGO = "hgv-ABCD-EFGH-JKMN-PQRS-TUVW"

local function impresosCon(a, texto)
  local n = 0
  for _, l in ipairs(a.impresos) do
    if l:find(texto, 1, true) then n = n + 1 end
  end
  return n
end

prueba("el latido manda el testigo de huddle_verificacion por el enlace firmado y nada si falta o es raro", function()
  local cuerpos = {}
  local servidor = responder(function(c)
    cuerpos[#cuerpos + 1] = c
    return { v = 1, verificacion = "verificado", ajustes = {}, entradas = {} }
  end)
  local a = montar(servidor, { huddle_clave = CLAVE, huddle_url = "https://huddlegamers.com", sv_maxclients = "2", huddle_verificacion = "  " .. TESTIGO .. " " })
  Arnes.avanzar(a, 1500)
  verdad(#cuerpos >= 1, "hubo latido")
  igual(cuerpos[1].testigo, TESTIGO, "testigo limpio")
  verdad(cuerpos[1].latido ~= nil, "va con el latido")
  local otros = {}
  local b = montar(responder(function(c)
    otros[#otros + 1] = c
    return { v = 1, ajustes = {}, entradas = {} }
  end), { huddle_clave = CLAVE, huddle_url = "https://huddlegamers.com", sv_maxclients = "2", huddle_verificacion = "hola; rm" })
  Arnes.avanzar(b, 1500)
  igual(otros[1].testigo, nil, "un valor raro no sale")
end)

prueba("sin verificar, el recurso avisa una vez en la consola y deja entrar a todos sin esperar", function()
  local a = montar(responder(function() return { v = 1, verificacion = "pendiente", entradas = {} } end))
  Arnes.avanzar(a, 1500)
  igual(impresosCon(a, "aún no está verificado"), 1, table.concat(a.impresos, "|"))
  local d = Arnes.conectar(a, 70100, { license = LIC_A })
  Arnes.avanzar(a, 300)
  verdad(d.hecho, "entra al momento")
  igual(d.motivo, nil, "sin motivo de rechazo")
  Arnes.avanzar(a, 30000)
  igual(impresosCon(a, "aún no está verificado"), 1, "no repite el aviso")
end)

prueba("con la clave quitada (410) escribe el aviso, deja de mandar y deja entrar", function()
  local veces = 0
  local a = montar(function()
    veces = veces + 1
    return 410, "", {}
  end)
  Arnes.avanzar(a, 1500)
  igual(impresosCon(a, "ya no está en ninguna comunidad de Huddle"), 1, table.concat(a.impresos, "|"))
  local antes = veces
  Arnes.avanzar(a, 60000)
  igual(veces, antes, "no vuelve a llamar")
  local d = Arnes.conectar(a, 70101, { license = LIC_B })
  Arnes.avanzar(a, 300)
  verdad(d.hecho and d.motivo == nil, "entra")
end)

prueba("al verificarse vuelve a comprobar las cuentas como siempre", function()
  local verificado = false
  local a = montar(responder(function(c)
    if not verificado then return { v = 1, verificacion = "pendiente", entradas = {} } end
    return { v = 1, verificacion = "verificado", ajustes = { exigir = true }, entradas = entradaDe(c, function(e) return { f = e.f, t = "fuera", motivo = "no_miembro" } end) }
  end))
  Arnes.avanzar(a, 1500)
  verificado = true
  Arnes.avanzar(a, 11000)
  local d = Arnes.conectar(a, 70102, { license = LIC_C })
  Arnes.avanzar(a, 3000)
  verdad(d.hecho and d.motivo and d.motivo:find("comunidad", 1, true), tostring(d.motivo))
end)

io.write(string.format("\n%d pruebas, %d fallos\n", total, fallos))
os.exit(fallos == 0 and 0 or 1)
