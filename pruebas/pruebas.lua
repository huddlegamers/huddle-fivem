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

prueba("T-250: con número, la tarjeta enseña el número grande y el código debajo; sin número o con uno raro, la de siempre", function()
  local numero = 42
  local a = montar(responder(function(c)
    return { v = 1, comunidad = "Los Santos RP", ajustes = { exigir = true }, entradas = entradaDe(c, function(e) return { f = e.f, t = "codigo", codigo = "ABCD-EFGH", caducaMs = 600000, opcional = false, numero = numero } end) }
  end))
  local d = Arnes.conectar(a, 70101, { license = LIC_B })
  Arnes.avanzar(a, 2000)
  local pedida = nil
  for _, p in ipairs(a.peticiones) do pedida = pedida or p.cuerpo.entradas and p.cuerpo.entradas[1] end
  igual(pedida.numero, true, "dice que sabe enseñar números")
  igual(pedida.rechaza, nil)
  igual(pedida.confirma, nil)
  local t = d.tarjetas[#d.tarjetas]
  igual(t.body[3].text, "42")
  igual(t.body[3].size, "ExtraLarge")
  verdad(t.body[5].text:find("¿No te sale en Huddle?", 1, true), "el código sigue debajo")
  igual(t.body[7].text, "ABCD-EFGH")
  for _, raro in ipairs({ 7, 100, "42", 42.5 }) do
    numero = raro
    Arnes.avanzar(a, 6000)
    igual(d.tarjetas[#d.tarjetas].body[3].text, "ABCD-EFGH", tostring(raro))
  end
end)

local function conPropuesta(opciones)
  local m = { vinculado = false, propuesta = "propuestaAAA", vistas = {}, exigir = true, caido = false }
  for k, v in pairs(opciones or {}) do m[k] = v end
  m.a = montar(function(p)
    if m.caido then return 0, "", {} end
    return responder(function(c)
      return { v = 1, ajustes = { exigir = m.exigir }, entradas = entradaDe(c, function(e)
        m.vistas[#m.vistas + 1] = e
        if e.desvincula then
          local habia = m.vinculado
          m.vinculado = false
          return { f = e.f, t = "desvinculado", r = habia and "hecho" or "nada" }
        end
        if e.rechaza then
          if e.rechaza == m.propuesta then m.propuesta = nil end
          if not e.codigo then return { f = e.f, t = "retirada" } end
        end
        if e.confirma and e.confirma == m.propuesta then
          m.propuesta = nil
          m.vinculado = true
          if m.pierde then
            m.pierde = false
            m.caido = true
          end
        end
        if m.vinculado then return { f = e.f, t = "dentro", usuario = "01JUSUARIO0002", grupos = { "hg_mod" }, staff = true } end
        if m.propuesta then return { f = e.f, t = "confirmar", propuesta = m.propuesta, nombre = "Ana", codigo = "ABCD-EFGH", caducaMs = 600000, opcional = not m.exigir } end
        return { f = e.f, t = "codigo", codigo = "ABCD-EFGH", caducaMs = 600000, opcional = not m.exigir }
      end) }
    end)(p)
  end)
  function m.con(campo)
    local n = 0
    for _, e in ipairs(m.vistas) do if e[campo] then n = n + 1 end end
    return n
  end
  return m
end

prueba("T-250: «Vas a entrar como…» no sigue sola; solo «Sí, soy yo» confirma, y con esa propuesta", function()
  local m = conPropuesta()
  local d = Arnes.conectar(m.a, 70102, { license = LIC_B })
  Arnes.avanzar(m.a, 60000)
  igual(#d.tarjetas, 1, "no se repinta mientras espera")
  local t = d.tarjetas[1]
  verdad(t.body[2].text:find("Vas a entrar como Ana en Huddle Gamers", 1, true), "dice el nombre")
  igual(t.actions[1].title, "Sí, soy yo")
  igual(t.actions[2].title, "No soy yo")
  verdad(not d.hecho, "un minuto después sigue esperando")
  igual(m.vinculado, false)
  igual(m.con("confirma"), 0)
  d.responder({ accion = "confirmar" })
  Arnes.avanzar(m.a, 2000)
  verdad(d.hecho, "entra")
  igual(d.motivo, nil)
  igual(m.con("confirma"), 1)
  verdad(#m.a.ordenes > 0, "recibe sus grupos")
end)

prueba("T-250: «No soy yo» retira la propuesta y vuelve al código, con «Entrar sin vincular» si se puede", function()
  for _, exigir in ipairs({ true, false }) do
    local m = conPropuesta({ exigir = exigir })
    local d = Arnes.conectar(m.a, 70103, { license = LIC_B })
    Arnes.avanzar(m.a, 2000)
    d.responder({ accion = "rechazar" })
    Arnes.avanzar(m.a, 2000)
    igual(m.con("rechaza"), 1)
    igual(m.vinculado, false)
    verdad(not d.hecho, "no entra con la cuenta de otra persona")
    local t = d.tarjetas[#d.tarjetas]
    igual(t.body[3].text, "ABCD-EFGH")
    igual(#t.actions, exigir and 1 or 2)
    if not exigir then
      d.responder({ accion = "saltar" })
      Arnes.avanzar(m.a, 1000)
      verdad(d.hecho, "entra sin vincular")
      igual(d.motivo, nil)
    end
  end
end)

prueba("T-250: si se desconecta o se le pasa el tiempo sin contestar, la propuesta se retira y no se vincula", function()
  local m = conPropuesta()
  Arnes.conectar(m.a, 70104, { license = LIC_B })
  Arnes.avanzar(m.a, 2000)
  m.a.jugadores[70104].vivo = false
  Arnes.avanzar(m.a, 3000)
  igual(m.con("rechaza"), 1)
  igual(m.vistas[#m.vistas].codigo, nil, "sin código: no toca el de una conexión nueva")
  igual(m.con("confirma"), 0)
  local n = conPropuesta()
  local d = Arnes.conectar(n.a, 70105, { license = LIC_B })
  Arnes.avanzar(n.a, 620000)
  verdad(d.hecho, "termina")
  verdad(d.motivo:find("ha caducado", 1, true), "lo explica")
  igual(n.con("rechaza"), 1)
  igual(n.vinculado, false)
end)

prueba("T-250: si Huddle no contesta al confirmar se dice y se puede repetir; si sigue caído no entra", function()
  local m = conPropuesta()
  local d = Arnes.conectar(m.a, 70106, { license = LIC_B })
  Arnes.avanzar(m.a, 2000)
  m.caido = true
  d.responder({ accion = "confirmar" })
  Arnes.avanzar(m.a, 1500)
  verdad(not d.hecho, "no entra")
  verdad(d.tarjetas[#d.tarjetas].body[4].text:find("no responde", 1, true), "lo explica")
  m.caido = false
  d.responder({ accion = "confirmar" })
  Arnes.avanzar(m.a, 2000)
  verdad(d.hecho, "entra al repetir")
  igual(d.motivo, nil)
  local n = conPropuesta()
  local e = Arnes.conectar(n.a, 70107, { license = LIC_B })
  Arnes.avanzar(n.a, 2000)
  n.caido = true
  e.responder({ accion = "confirmar" })
  Arnes.avanzar(n.a, 20000)
  verdad(e.hecho, "acaba")
  verdad(e.motivo:find("no responde", 1, true), "lo explica al salir")
  igual(n.vinculado, false)
end)

prueba("T-250: si la confirmación llegó pero se perdió la respuesta y luego dice que no, se deshace", function()
  local m = conPropuesta({ pierde = true })
  local real = m.a.servidor
  m.a.servidor = function(p)
    local perdia = m.pierde
    local c, t, x = real(p)
    if perdia and not m.pierde then return 0, "", {} end
    return c, t, x
  end
  local d = Arnes.conectar(m.a, 70108, { license = LIC_B })
  Arnes.avanzar(m.a, 2000)
  d.responder({ accion = "confirmar" })
  Arnes.avanzar(m.a, 1500)
  igual(m.vinculado, true, "Huddle sí lo apuntó")
  verdad(not d.hecho)
  m.caido = false
  d.responder({ accion = "rechazar" })
  Arnes.avanzar(m.a, 4000)
  igual(m.vinculado, false)
  verdad(not d.hecho, "vuelve al código")
  igual(d.tarjetas[#d.tarjetas].body[3].text, "ABCD-EFGH")
end)

prueba("T-250: si la propuesta se cancela en Huddle, vuelve al código y dice por qué", function()
  local m = conPropuesta()
  local d = Arnes.conectar(m.a, 70109, { license = LIC_B })
  Arnes.avanzar(m.a, 2000)
  m.propuesta = nil
  Arnes.avanzar(m.a, 12000)
  verdad(d.tarjetas[#d.tarjetas].body[2].text:find("No hemos vinculado nada", 1, true), "sigue diciéndolo tras repasar")
  igual(d.tarjetas[#d.tarjetas].body[4].text, "ABCD-EFGH")
end)

prueba("T-250: /huddle desvincular quita solo el vínculo de quien lo escribe, a cualquier hora, y sus permisos", function()
  local m = conPropuesta({ vinculado = true })
  local d = Arnes.conectar(m.a, 70110, { license = LIC_B })
  Arnes.avanzar(m.a, 2000)
  verdad(d.hecho)
  Arnes.unir(m.a, 70110, 12)
  Arnes.avanzar(m.a, 3600000)
  igual(Huddle.estado.jugadores[12].usuario, "01JUSUARIO0002")
  Arnes.comando(m.a, "huddle", 12, {})
  verdad(m.a.cliente[#m.a.cliente].args[1].args[2]:find("/huddle desvincular", 1, true), "sin nada, lo explica")
  Arnes.comando(m.a, "huddle", 0, { "desvincular" })
  Arnes.avanzar(m.a, 1500)
  igual(m.con("desvincula"), 0, "la consola no desvincula a nadie")
  Arnes.comando(m.a, "huddle", 12, { "desvincular", LIC_A, "1" })
  Arnes.avanzar(m.a, 2000)
  igual(m.con("desvincula"), 1)
  local pedida = nil
  for _, e in ipairs(m.vistas) do if e.desvincula then pedida = e end end
  igual(pedida.licencia, LIC_B, "la licencia es la de quien escribe, no la que pida")
  igual(Huddle.estado.jugadores[12].usuario, nil)
  igual(Huddle.estado.jugadores[12].staff, false)
  igual(Huddle.estado.aplicados[LIC_B], nil, "sin grupos")
  verdad(m.a.cliente[#m.a.cliente].args[1].args[2]:find("ya no está vinculado", 1, true))
  Arnes.comando(m.a, "huddle", 12, { "unlink" })
  verdad(m.a.cliente[#m.a.cliente].args[1].args[2]:find("Espera", 1, true), "con freno")
  Arnes.avanzar(m.a, 11000)
  Arnes.comando(m.a, "huddle", 12, { "unlink" })
  Arnes.avanzar(m.a, 2000)
  verdad(m.a.cliente[#m.a.cliente].args[1].args[2]:find("no está vinculado con ninguna", 1, true))
end)

prueba("T-250: con permisos nuevos y vínculo de un toque, la tarjeta dice por qué y dentro se avisa una sola vez", function()
  local poder = false
  local a = montar(responder(function(c)
    local r = { v = 1, ajustes = { exigir = false }, entradas = entradaDe(c, function(e)
      if poder then return { f = e.f, t = "codigo", codigo = "ABCD-EFGH", caducaMs = 600000, opcional = true, motivo = "permisos" } end
      return { f = e.f, t = "dentro", usuario = "01JUSUARIO0002", grupos = {}, debil = true }
    end) }
    if c.latido then r.grupos = { ["01JUSUARIO0002"] = poder and { g = { "hg_mod" }, s = true, p = 0 } or { g = {}, s = false, p = 0 } } end
    return r
  end))
  Arnes.conectar(a, 70111, { license = LIC_B })
  Arnes.avanzar(a, 2000)
  Arnes.unir(a, 70111, 13)
  Arnes.avanzar(a, 20000)
  local antes = #a.cliente
  poder = true
  Arnes.avanzar(a, 60000)
  igual(#a.cliente, antes + 1, "un solo aviso")
  verdad(a.cliente[#a.cliente].args[1].args[2]:find("Ahora tienes permisos en este servidor", 1, true))
  igual(a.cliente[#a.cliente].f, 13)
  igual(Huddle.estado.jugadores[13].staff, false, "sin permisos aunque otra licencia suya los tenga")
  igual(Huddle.estado.aplicados[LIC_B], nil)
  Arnes.reiniciar(a, RAIZ)
  Arnes.avanzar(a, 30000)
  igual(#a.cliente, antes + 1, "ni al reiniciar el recurso")
  local d = Arnes.conectar(a, 70112, { license = LIC_B })
  Arnes.avanzar(a, 8000)
  local t = d.tarjetas[#d.tarjetas]
  verdad(t.body[2].text:find("Ahora tienes permisos en este servidor: confirma que eres tú", 1, true))
  igual(t.body[4].text, "ABCD-EFGH")
end)

prueba("T-250: si Huddle ya no manda los permisos sino que falta confirmarlos, avisa una vez", function()
  local falta = false
  local a = montar(responder(function(c)
    local r = { v = 1, ajustes = { exigir = false }, entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIO0002", grupos = {}, debil = true } end) }
    if c.latido then r.grupos = { ["01JUSUARIO0002"] = { g = {}, s = false, p = 0, c = falta or nil } } end
    return r
  end))
  Arnes.conectar(a, 70113, { license = LIC_B })
  Arnes.avanzar(a, 2000)
  Arnes.unir(a, 70113, 14)
  Arnes.avanzar(a, 20000)
  local antes = #a.cliente
  falta = true
  Arnes.avanzar(a, 60000)
  igual(#a.cliente, antes + 1)
  verdad(a.cliente[#a.cliente].args[1].args[2]:find("Ahora tienes permisos en este servidor", 1, true))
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

prueba("el latido dice si el ayudante está en marcha, y solo con el latido", function()
  local cuerpos = {}
  local a = montar(responder(function(c)
    cuerpos[#cuerpos + 1] = c
    return { v = 1, verificacion = "verificado", ajustes = {}, entradas = {} }
  end))
  Arnes.avanzar(a, 1500)
  igual(cuerpos[1].ayudante, false, "sin la carpeta")
  for estado, dice in pairs({ started = true, stopped = false, starting = false }) do
    a.estados.huddle_actualizador = estado
    local n = #cuerpos
    Arnes.avanzar(a, 130000)
    local ultimo
    for i = n + 1, #cuerpos do
      if cuerpos[i].latido then ultimo = cuerpos[i] else igual(cuerpos[i].ayudante, nil, "sin latido no va") end
    end
    igual(ultimo and ultimo.ayudante, dice, estado)
  end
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

prueba("T-247: dice en una línea que está verificado y con el enlace abierto, una sola vez", function()
  local a = montar(responder(function() return { v = 1, verificacion = "verificado", ajustes = {}, entradas = {} } end))
  Arnes.avanzar(a, 5000)
  igual(impresosCon(a, "Servidor verificado"), 0, "todavía no se ha abierto el enlace")
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  Arnes.avanzar(a, 3000)
  igual(impresosCon(a, "Servidor verificado y enlace con Huddle Gamers abierto"), 1, table.concat(a.impresos, "|"))
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado")
  Arnes.avanzar(a, 200000)
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  Arnes.avanzar(a, 3000)
  igual(impresosCon(a, "Servidor verificado"), 1, "un corte no lo repite")
end)

prueba("T-247: si el enlace no se abre o está apagado, dice que va por HTTPS; si luego se abre, lo dice", function()
  local bien = responder(function() return { v = 1, verificacion = "verificado", ajustes = {}, entradas = {} } end)
  local a = montar(bien)
  Arnes.avanzar(a, 100000)
  igual(impresosCon(a, "por HTTPS, sin el enlace"), 0, "se da tiempo")
  Arnes.avanzar(a, 40000)
  igual(impresosCon(a, "por HTTPS, sin el enlace"), 1)
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  Arnes.avanzar(a, 3000)
  igual(impresosCon(a, "enlace con Huddle Gamers abierto"), 1)
  a = montar(bien, { huddle_clave = CLAVE, huddle_enlace = "http" })
  Arnes.avanzar(a, 5000)
  igual(impresosCon(a, "por HTTPS, sin el enlace"), 1, "con huddle_enlace en http lo dice ya")
end)

prueba("T-247: avisa una vez si no llega a Huddle y una cuando vuelve, y no repite con cortes seguidos", function()
  local codigo = 0
  local a = montar(function()
    if codigo ~= 200 then return codigo, "" end
    return 200, Arnes.json.encode({ v = 1, verificacion = "verificado", ajustes = {}, entradas = {} })
  end)
  Arnes.avanzar(a, 15000)
  igual(impresosCon(a, "no llega a Huddle"), 0, "un fallo suelto no se cuenta")
  Arnes.avanzar(a, 300000)
  igual(impresosCon(a, "no llega a Huddle Gamers (https://huddlegamers.com)"), 1, table.concat(a.impresos, "|"))
  codigo = 200
  Arnes.avanzar(a, 20000)
  igual(impresosCon(a, "vuelve a responder"), 1)
  codigo = 0
  Arnes.avanzar(a, 300000)
  codigo = 200
  Arnes.avanzar(a, 20000)
  igual(impresosCon(a, "no llega a Huddle"), 1, "otro corte a los pocos minutos no lo repite")
  igual(impresosCon(a, "vuelve a responder"), 1)
  codigo = 0
  Arnes.avanzar(a, 1900000)
  igual(impresosCon(a, "no llega a Huddle"), 2, "media hora después sí")
  Arnes.avanzar(a, 4000000)
  igual(impresosCon(a, "no llega a Huddle"), 2, "un corte de una hora no lo repite")
end)

prueba("T-247: si Huddle contesta con un error suyo dice que el fallo es de Huddle, una vez, y no que el servidor no llega", function()
  local codigo, texto = 503, nil
  local bueno = Arnes.json.encode({ v = 1, verificacion = "verificado", ajustes = {}, entradas = {} })
  local a = montar(function() return codigo, codigo == 200 and (texto or bueno) or "" end)
  Arnes.avanzar(a, 15000)
  igual(impresosCon(a, "error suyo"), 0, "un fallo suelto no se cuenta")
  Arnes.avanzar(a, 1500000)
  igual(impresosCon(a, "Huddle Gamers (https://huddlegamers.com) contesta, pero con un error suyo. El fallo es de Huddle"), 1, table.concat(a.impresos, "|"))
  igual(impresosCon(a, "no llega a Huddle"), 0)
  codigo = 0
  Arnes.avanzar(a, 300000)
  igual(impresosCon(a, "no llega a Huddle"), 1, "si además deja de contestar, eso es otra cosa")
  codigo = 502
  Arnes.avanzar(a, 1900000)
  igual(impresosCon(a, "error suyo"), 1, "en el mismo corte no se repite ninguno")
  igual(impresosCon(a, "no llega a Huddle"), 1)
  codigo = 200
  Arnes.avanzar(a, 20000)
  igual(impresosCon(a, "vuelve a responder"), 1)
  texto = "<html>"
  Arnes.avanzar(a, 300000)
  igual(impresosCon(a, "error suyo"), 2, "una respuesta que no se entiende también es de Huddle")
  igual(impresosCon(a, "no llega a Huddle"), 1)
end)

prueba("T-257: con 403, 404 o 407 no culpa a Huddle: dice el código y qué mirar, una vez", function()
  local bueno = Arnes.json.encode({ v = 1, verificacion = "verificado", ajustes = {}, entradas = {} })
  for _, c in ipairs({ 400, 403, 404, 407, 499 }) do
    local codigo = c
    local a = montar(function() return codigo, codigo == 200 and bueno or "" end)
    Arnes.avanzar(a, 15000)
    igual(impresosCon(a, "contestado con el código"), 0, "un fallo suelto no se cuenta")
    Arnes.avanzar(a, 1500000)
    igual(impresosCon(a, "(https://huddlegamers.com), alguien ha contestado con el código " .. c .. ". Puede que huddle_url esté mal puesta o que haya un cortafuegos o un proxy en medio."), 1, table.concat(a.impresos, "|"))
    igual(impresosCon(a, "error suyo"), 0, "no es de Huddle")
    igual(impresosCon(a, "no llega a Huddle"), 0)
    codigo = 200
    Arnes.avanzar(a, 20000)
    igual(impresosCon(a, "vuelve a responder"), 1)
    codigo = c
    Arnes.avanzar(a, 100000)
    igual(impresosCon(a, "contestado con el código"), 1, "otro corte a los pocos minutos no lo repite")
    Arnes.avanzar(a, 1900000)
    igual(impresosCon(a, "contestado con el código"), 2, "media hora después sí")
  end
  for _, c in ipairs({ 500, 502, 599 }) do
    local a = montar(function() return c, "" end)
    Arnes.avanzar(a, 300000)
    igual(impresosCon(a, "error suyo"), 1, "del 500 en adelante sí es de Huddle")
    igual(impresosCon(a, "contestado con el código"), 0)
  end
end)

prueba("T-257: un 200 que es JSON pero no una respuesta también es ilegible", function()
  for _, texto in ipairs({ "123", '"hola"', "true" }) do
    local a = montar(function() return 200, texto end)
    Arnes.avanzar(a, 300000)
    igual(impresosCon(a, "error suyo"), 1, texto)
    igual(impresosCon(a, "contestado con el código"), 0)
  end
end)

prueba("T-247: si no puede escribir cache-lista.json lo dice una vez y usa la lista igual", function()
  local a = montar(responder(function(c) return { v = 1, verificacion = "verificado", ajustes = {}, entradas = {}, lista = c.lista and listaVector() or nil } end))
  _G.SaveResourceFile = function() return false end
  Arnes.avanzar(a, 1300000)
  igual(impresosCon(a, "No se puede escribir cache-lista.json"), 1, table.concat(a.impresos, "|"))
  verdad(Huddle.estado.lista ~= nil, "la lista vale en memoria")
  _G.SaveResourceFile = function(_, nombre, datos) a.ficheros[nombre] = datos return true end
  Arnes.avanzar(a, 700000)
  igual(impresosCon(a, "No se puede escribir"), 1)
  verdad(a.ficheros["cache-lista.json"])
  a.ficheros["cache-lista.json"] = nil
  _G.SaveResourceFile = function() return true end
  Arnes.avanzar(a, 700000)
  igual(impresosCon(a, "No se puede escribir"), 2, "si dice que sí pero no está escrito, también avisa")
end)

prueba("T-247: avisa una vez de cada cola que choca, también si arranca después, y calla si no hay ninguna", function()
  local bien = responder(function() return { v = 1, verificacion = "verificado", ajustes = {}, entradas = {} } end)
  local a = montar(bien, { huddle_clave = CLAVE }, { estados = { hardcap = "started", connectqueue = "stopped", qbx_core = "started" } })
  Arnes.avanzar(a, 60000)
  igual(impresosCon(a, "El recurso hardcap está en marcha"), 1, table.concat(a.impresos, "|"))
  igual(impresosCon(a, "El recurso connectqueue"), 0)
  igual(impresosCon(a, 'Pon set qbx:enableQueue "false" en server.cfg antes de ensure qbx_core (si la línea ya está, cambia true por false) y reinicia el servidor.'), 1)
  a.estados.connectqueue = "started"
  Arnes.disparar(a, "onResourceStart", nil, "connectqueue")
  Arnes.avanzar(a, 5000)
  Arnes.disparar(a, "onResourceStart", nil, "hardcap")
  Arnes.avanzar(a, 5000)
  igual(impresosCon(a, "El recurso connectqueue está en marcha"), 1)
  igual(impresosCon(a, "El recurso hardcap"), 1, "sin repetir")
  a = montar(bien, { huddle_clave = CLAVE, ["qbx:enableQueue"] = "false" }, { estados = { hardcap = "stopped", qbx_core = "started" } })
  Arnes.avanzar(a, 60000)
  igual(impresosCon(a, "choca con la cola"), 0, table.concat(a.impresos, "|"))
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


local ORDEN_PING = { id = "0123456789abcdef", tipo = "ping", d = "{}", e = 1765900000000, c = 1765900030000, firma = "a67d28550dc62fe8c51a435021455a0ddc6ede583043f64d38a73aa7acf9f0ab" }
local ORDEN_ESTADO = { id = "fedcba9876543210", tipo = "estado", f = 7, hl = "6b561c5c", d = "{\"x\":1}", e = 1765900000000, c = 1765900030000, firma = "cef83d37c17e4baeebc3ab8df40dfabf9113c7adaeca4d31112893d1d0fddcaf" }

local function copia(t)
  local r = {}
  for k, v in pairs(t) do r[k] = v end
  return r
end

prueba("órdenes: la firma coincide con la del servidor y se rechazan las tocadas, repetidas, caducadas o de otro tipo", function()
  dofile(RAIZ .. "/nucleo/sha256.lua")
  dofile(RAIZ .. "/nucleo/ordenes.lua")
  local ahora = 1765900005000
  local vistas = {}
  local lic = function(f) return f == 7 and LIC_A or LIC_B end
  igual(Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, ORDEN_PING, ahora, vistas, lic), "valida", "ping")
  igual(select(2, Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, ORDEN_PING, ahora, vistas, lic)), "repetida")
  igual(Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, ORDEN_ESTADO, ahora, vistas, lic), "valida", "con objetivo")
  igual(Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, ORDEN_ESTADO, ahora, {}, function() return LIC_B end), "objetivo_cambiado", "PS-04")
  local tocada = copia(ORDEN_PING)
  tocada.d = "{\"y\":2}"
  igual(select(2, Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, tocada, ahora, {}, lic)), "firma", "datos tocados")
  igual(select(2, Huddle.ordenes.comprobar("OtroServidor", VECTOR.hc, ORDEN_PING, ahora, {}, lic)), "firma", "otro servidor")
  igual(Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, ORDEN_PING, 1765900030001, {}, lic), "caducada", "PS-03 con más de 30 s")
  local larga = copia(ORDEN_PING)
  larga.id = "1111111111111111"
  larga.c = larga.e + 3600000
  larga.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", larga))
  igual(Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, larga, ahora, {}, lic), "caducada", "vida de más de 30 s")
  local rara = copia(ORDEN_PING)
  rara.id = "2222222222222222"
  rara.tipo = "expulsar_todos"
  rara.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", rara))
  igual(select(2, Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, rara, ahora, {}, lic)), "tipo", "PS-05 aunque venga firmada")
  local vieja = { ["3333333333333333"] = ahora - 1 }
  Huddle.ordenes.comprobar("AbCdEfGhIjKl", VECTOR.hc, ORDEN_PING, ahora, vieja, lic)
  igual(vieja["3333333333333333"], nil, "las vistas de más de 2 min se olvidan")
end)

local BILLETE = "AbCdEfGhIjKl.1765900030000." .. string.rep("b", 43) .. "." .. string.rep("c", 43)

local function servidorEnlace(extra)
  extra = extra or {}
  return function(p)
    if p.url:find("/v2/billete", 1, true) then
      if extra.billete then return extra.billete(p) end
      return 200, Arnes.json.encode({ v = 1, billete = BILLETE, ruta = "/api/fivem/recurso/v2/enlace", modo = "normal" })
    end
    if extra.lote then return extra.lote(p) end
    return 200, Arnes.json.encode({ v = 1, verificacion = "verificado", ajustes = { exigir = false }, entradas = entradaDe(p.cuerpo, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIOAAAA", staff = false, prioridad = 0, grupos = {} } end) })
  end
end

local function engancharEnlace(en)
  AddEventHandler("huddle:enlace:abrir", function(url, billete)
    en.urls[#en.urls + 1] = url
    en.billetes[#en.billetes + 1] = billete
  end)
  AddEventHandler("huddle:enlace:enviar", function(t) en.enviados[#en.enviados + 1] = Arnes.json.decode(t) end)
  AddEventHandler("huddle:enlace:esperar", function(ms) en.esperas[#en.esperas + 1] = ms end)
  AddEventHandler("huddle:enlace:caido", function() en.caidos = en.caidos + 1 end)
end

local function montarEnlace(extra, convars)
  local a = montar(servidorEnlace(extra), convars)
  local en = { urls = {}, billetes = {}, enviados = {}, esperas = {}, caidos = 0 }
  engancharEnlace(en)
  return a, en
end

local function abrirEnlace(a, en, sinClave)
  Arnes.disparar(a, "huddle:enlace:billete", nil)
  Arnes.avanzar(a, 100)
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  if not sinClave then Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "clave", k = VECTOR.hc })) end
end

local function lotes(en)
  local r = {}
  for _, m in ipairs(en.enviados) do
    if m.t == "lote" then r[#r + 1] = m end
  end
  return r
end

local function contestar(a, en, desde, fn)
  local l = lotes(en)
  for i = desde, #l do
    local c = fn and fn(l[i].c) or { v = 1, verificacion = "verificado", ajustes = { exigir = false }, entradas = entradaDe(l[i].c, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIOAAAA", staff = false, prioridad = 0, grupos = {} } end) }
    Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "r", n = l[i].n, c = c }))
  end
  return #l
end

local function peticionesA(a, trozo)
  local n = 0
  for _, p in ipairs(a.peticiones) do
    if p.url:find(trozo, 1, true) then n = n + 1 end
  end
  return n
end

prueba("T-257: un error que llega por el enlace no dice que el servidor no llega a Huddle", function()
  for motivo, aviso in pairs({ fallo = "error suyo", datos_invalidos = "error suyo" }) do
    local a, en = montarEnlace()
    abrirEnlace(a, en)
    local vistos = #lotes(en)
    for _ = 1, 600 do
      Arnes.avanzar(a, 500)
      local l = lotes(en)
      for i = vistos + 1, #l do Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "r", n = l[i].n, e = motivo })) end
      vistos = #l
    end
    igual(impresosCon(a, aviso), 1, motivo .. " con " .. vistos .. " lotes: " .. table.concat(a.impresos, "|"))
    igual(impresosCon(a, "no llega a Huddle"), 0, motivo)
  end
end)

prueba("enlace: pide el billete con la clave y abre el WebSocket con el billete, nunca con la clave", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  igual(peticionesA(a, "/v2/billete"), 1, "billete")
  igual(a.peticiones[1].cabeceras["Authorization"], "Bearer " .. CLAVE, "clave en la cabecera")
  igual(en.urls[1], "wss://huddlegamers.com/api/fivem/recurso/v2/enlace", "sin billete en la dirección")
  igual(en.billetes[1], BILLETE, "el billete va aparte, para la cabecera del enlace")
  verdad(not en.urls[1]:find(CLAVE, 1, true), "la clave no va en la dirección")
end)

prueba("enlace: contra un Huddle sin enlace (404) espera 5, 10, 20, 40 y 60 min, y vuelve a 5 min al abrir", function()
  local codigo = 404
  local a, en = montarEnlace({ billete = function()
    if codigo == 404 then return 404, Arnes.json.encode({ error = "no_existe" }) end
    return 200, Arnes.json.encode({ v = 1, billete = BILLETE, ruta = "/api/fivem/recurso/v2/enlace", modo = "normal" })
  end })
  for _ = 1, 6 do
    Arnes.disparar(a, "huddle:enlace:billete", nil)
    Arnes.avanzar(a, 100)
  end
  igual(table.concat(en.esperas, ","), "300000,600000,1200000,2400000,3600000,3600000")
  codigo = 200
  Arnes.disparar(a, "huddle:enlace:billete", nil)
  Arnes.avanzar(a, 100)
  igual(#en.urls, 1, "abre al volver el enlace")
  codigo = 404
  Arnes.disparar(a, "huddle:enlace:billete", nil)
  Arnes.avanzar(a, 100)
  igual(en.esperas[#en.esperas], 300000, "la cuenta vuelve a empezar")
end)

prueba("enlace: un billete con forma rara no abre nada", function()
  local a, en = montarEnlace({ billete = function() return 200, Arnes.json.encode({ v = 1, billete = "AbCdEfGhIjKl." .. string.rep("b", 43), ruta = "/api/fivem/recurso/v2/enlace" }) end })
  Arnes.disparar(a, "huddle:enlace:billete", nil)
  Arnes.avanzar(a, 100)
  igual(#en.urls, 0)
end)

prueba("enlace: la espera de Huddle por ritmo vuelve a mandar las entradas más tarde, sin cerrar el enlace", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  Arnes.avanzar(a, 1500)
  local l = lotes(en)
  igual(#l, 1, "primer latido")
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "r", n = l[1].n, e = "espera", s = 5 }))
  local d = Arnes.conectar(a, 5, { license = LIC_A })
  Arnes.avanzar(a, 3000)
  igual(#lotes(en), 1, "nada durante la espera")
  Arnes.avanzar(a, 9000)
  igual(en.caidos, 0, "el enlace sigue")
  verdad(#lotes(en) >= 2, "la entrada sale tras la espera")
  igual(lotes(en)[#lotes(en)].c.entradas[1].licencia, LIC_A)
  verdad(d ~= nil, "conexión en curso")
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "espera", s = 5 }))
  igual(en.caidos, 0, "sigue tras la espera suelta")
end)

prueba("enlace: entradas al momento, latido a los 60 s solo si cambió, repaso a los 2 min y nada por HTTPS", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  local antes = peticionesA(a, "/v1/lote")
  Arnes.avanzar(a, 1500)
  igual(#lotes(en), 1, "primer latido al abrir")
  verdad(lotes(en)[1].c.latido ~= nil, "lleva latido")
  local hechos = contestar(a, en, 1)
  Arnes.avanzar(a, 30000)
  igual(#lotes(en), hechos, "sin cambios no manda nada")
  local d = Arnes.conectar(a, 5, { license = LIC_A })
  Arnes.avanzar(a, 1100)
  local l = lotes(en)
  igual(#l, hechos + 1, "la entrada va al momento")
  igual(l[#l].c.entradas[1].licencia, LIC_A)
  verdad(l[#l].c.latido == nil, "la entrada no arrastra el latido")
  hechos = contestar(a, en, hechos + 1)
  Arnes.avanzar(a, 1000)
  verdad(d.hecho and d.motivo == nil, "entra")
  Arnes.unir(a, 5, 5)
  Arnes.avanzar(a, 20000)
  igual(#lotes(en), hechos, "el cambio espera a los 60 s")
  Arnes.avanzar(a, 10000)
  l = lotes(en)
  igual(#l, hechos + 1, "latido con el cambio")
  igual(l[#l].c.latido.jugadores[1][2], "01JUSUARIOAAAA")
  hechos = contestar(a, en, hechos + 1)
  Arnes.avanzar(a, 100000)
  igual(#lotes(en), hechos, "sin cambios no hay latido antes del repaso")
  Arnes.avanzar(a, 25000)
  igual(#lotes(en), hechos + 1, "repaso a los 2 min")
  igual(peticionesA(a, "/v1/lote"), antes, "nada por HTTPS con el enlace abierto")
end)

prueba("enlace: si no responde en 8 s vuelve solo a HTTPS antes de 15 s y la entrada pasa (PS-02)", function()
  local https = 0
  local a, en = montarEnlace({ lote = function(p)
    https = https + 1
    return 200, Arnes.json.encode({ v = 1, verificacion = "verificado", ajustes = { exigir = false }, entradas = entradaDe(p.cuerpo, function(e) return { f = e.f, t = "dentro", usuario = nil, staff = false, prioridad = 0, grupos = {} } end) })
  end })
  abrirEnlace(a, en)
  Arnes.avanzar(a, 1500)
  contestar(a, en, 1)
  https = 0
  local d = Arnes.conectar(a, 6, { license = LIC_B })
  Arnes.avanzar(a, 9000)
  igual(en.caidos, 1, "avisa al enlace de que se cae")
  igual(https, 0, "aún no")
  Arnes.avanzar(a, 3000)
  verdad(https >= 1, "pasa a HTTPS")
  verdad(d.hecho and d.motivo == nil, "la entrada pasa por HTTPS sin esperar más")
  Arnes.avanzar(a, 11000)
  verdad(https >= 2, "y sigue con el latido de 10 s")
end)

local function gentes(en)
  local r = {}
  for _, m in ipairs(en.enviados) do
    if m.t == "gente" then r[#r + 1] = m.n .. "/" .. m.m end
  end
  return r
end

local function correr(a, en, ms)
  while ms > 0 do
    Arnes.avanzar(a, math.min(ms, 500))
    en.hechos = contestar(a, en, (en.hechos or 0) + 1)
    ms = ms - 500
  end
end

prueba("T-254 gente: al abrir y a los pocos segundos de entrar o salir alguien manda cuántos hay, sin decir quiénes", function()
  local a, en = montarEnlace()
  Arnes.avanzar(a, 5000)
  igual(#gentes(en), 0, "sin enlace no manda nada")
  abrirEnlace(a, en)
  correr(a, en, 1100)
  igual(table.concat(gentes(en), " "), "0/2")
  Arnes.unir(a, 8, 8)
  correr(a, en, 6100)
  igual(table.concat(gentes(en), " "), "0/2 1/2")
  Arnes.irse(a, 8)
  correr(a, en, 6100)
  igual(table.concat(gentes(en), " "), "0/2 1/2 0/2")
  for _, m in ipairs(en.enviados) do
    if m.t == "gente" then for k in pairs(m) do verdad(k == "t" or k == "n" or k == "m", "solo la cuenta") end end
  end
end)

prueba("T-254 gente: muchos cambios seguidos se juntan en uno cada 5 s, y sin cambios repite una vez por minuto", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  correr(a, en, 1100)
  for i = 1, 20 do
    a.dentro[100 + i] = { nombre = "x" .. i }
    correr(a, en, 500)
  end
  correr(a, en, 5100)
  local g = gentes(en)
  verdad(#g <= 5, "como mucho uno cada 5 s: " .. #g)
  igual(g[#g], "20/2")
  local antes = #g
  correr(a, en, 50000)
  igual(#gentes(en), antes, "nada nuevo que decir")
  correr(a, en, 11000)
  igual(#gentes(en), antes + 1, "el repaso de cada minuto")
end)

prueba("T-254 gente: en ahorro espera un minuto, y con freno se calla y luego lo repite", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  correr(a, en, 1100)
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "modo", m = "ahorro", lote = 300000, refresco = 600000 }))
  a.dentro[8] = { nombre = "x" }
  correr(a, en, 50000)
  igual(#gentes(en), 1)
  correr(a, en, 11000)
  igual(gentes(en)[2], "1/2")
  correr(a, en, 200000)
  igual(#gentes(en), 2, "en ahorro no repasa cada minuto")
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "modo", m = "normal", lote = 60000, refresco = 120000 }))
  correr(a, en, 1100)
  local antes = #gentes(en)
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "espera", s = 30 }))
  correr(a, en, 29000)
  igual(#gentes(en), antes)
  correr(a, en, 3000)
  igual(#gentes(en), antes + 1, "lo que no se atendió se repite")
end)

prueba("enlace: el modo ahorro de Huddle alarga el latido a 5 min", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  Arnes.avanzar(a, 1500)
  local hechos = contestar(a, en, 1)
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "modo", m = "ahorro", lote = 300000, refresco = 600000 }))
  Arnes.disparar(a, "txAdmin:events:announcement", "", { author = "txAdmin", message = "hola" })
  Arnes.avanzar(a, 1100)
  hechos = contestar(a, en, hechos + 1)
  Arnes.conectar(a, 8, { license = LIC_C })
  Arnes.avanzar(a, 1100)
  hechos = contestar(a, en, hechos + 1)
  Arnes.avanzar(a, 1000)
  Arnes.unir(a, 8, 8)
  Arnes.avanzar(a, 200000)
  igual(#lotes(en), hechos, "nada antes de los 5 min")
  Arnes.avanzar(a, 110000)
  igual(#lotes(en), hechos + 1, "latido a los 5 min")
end)

prueba("enlace: la orden ping responde hecho, la tocada se rechaza y se apunta en la consola", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "orden", o = ORDEN_PING }))
  local function resultados()
    local r = {}
    for _, m in ipairs(en.enviados) do
      if m.t == "resultado" then r[#r + 1] = m end
    end
    return r
  end
  igual(resultados()[1].estado, "hecho")
  igual(resultados()[1].detalle, "pong")
  local tocada = copia(ORDEN_PING)
  tocada.id = "9999999999999999"
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "orden", o = tocada }))
  igual(resultados()[2].estado, "rechazada")
  local visto = false
  for _, l in ipairs(a.impresos) do
    if l:find("Orden de Huddle rechazada", 1, true) then visto = true end
  end
  verdad(visto, "consola")
  a.jugadores[7] = { ids = { license = LIC_B }, vivo = true }
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "orden", o = ORDEN_ESTADO }))
  igual(resultados()[3].estado, "objetivo_cambiado", "PS-04")
end)

prueba("enlace: otro recurso no puede meter respuestas ni órdenes, y con huddle_enlace http no se pide billete", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  a.invocador = "otro"
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode({ t = "orden", o = ORDEN_PING }))
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado")
  a.invocador = nil
  igual(#en.enviados, 0, "sin resultado")
  local b = montarEnlace(nil, { huddle_clave = CLAVE, huddle_url = "https://huddlegamers.com", sv_maxclients = "2", huddle_enlace = "http" })
  Arnes.disparar(b, "huddle:enlace:billete", nil)
  igual(peticionesA(b, "/v2/billete"), 0, "con http no hay billete")
end)

prueba("enlace: sin verificar o con la clave rechazada no pide billete y espera 5 min", function()
  local a, en = montarEnlace({ billete = function() return 409, Arnes.json.encode({ error = "sin_verificar" }) end })
  Arnes.disparar(a, "huddle:enlace:billete", nil)
  Arnes.avanzar(a, 100)
  igual(en.esperas[1], 300000)
  igual(#en.urls, 0)
end)

local SAL = string.rep("s", 43)

local function deTipo(en, t)
  local r = {}
  for _, m in ipairs(en.enviados) do
    if m.t == t then r[#r + 1] = m end
  end
  return r
end

local function recibir(a, m)
  Arnes.disparar(a, "huddle:enlace:recibido", nil, Arnes.json.encode(m))
end

local function conStaff(conPanel)
  local a, en = montarEnlace()
  abrirEnlace(a, en)
  recibir(a, { t = "permisos", panel = conPanel ~= false, ordenes = conPanel ~= false, nombre = "Bahía Cobalto" })
  recibir(a, { t = "sal", s = SAL })
  Arnes.avanzar(a, 1100)
  contestar(a, en, 1)
  return a, en
end

local function entrar(a, en, f, ids, tokens)
  local d = Arnes.conectar(a, f, ids, tokens)
  Arnes.avanzar(a, 1100)
  contestar(a, en, 1)
  for _ = 1, 30 do
    Arnes.avanzar(a, 250)
    if d.responder and not d.hecho then
      d.responder({ accion = "entendido" })
      d.responder = nil
    end
    if d.hecho then break end
  end
  Arnes.unir(a, f, f)
  return d
end

prueba("staff: con el panel, todo el que entra manda su ficha con huellas con sal y nunca la licencia ni los tokens en claro (FS-30, PS-18)", function()
  local a, en = conStaff()
  entrar(a, en, 5, { license = LIC_A, license2 = "license2:" .. string.rep("9", 40), discord = "discord:123456", fivem = "fivem:77", steam = "steam:1100001", ip = "ip:203.0.113.7" }, { "3:tokenuno", "4:tokendos" })
  Arnes.avanzar(a, 1100)
  local f = deTipo(en, "fichas")
  igual(#f, 1, "una ficha")
  local e = f[1].e[1]
  igual(e.f, 5)
  igual(#e.i, 6, "cinco identificadores y la cuenta de Huddle, sin la IP")
  igual(#e.k, 2, "dos tokens")
  igual(e.i[1].h, Huddle.sha256(SAL .. "license:" .. LIC_A):sub(1, 32), "huella con sal de 16 bytes")
  local texto = Arnes.json.encode(f[1])
  verdad(not texto:find(LIC_A, 1, true) and not texto:find("tokenuno", 1, true) and not texto:find("203.0.113.7", 1, true) and not texto:find("123456", 1, true), "nada en claro")
  recibir(a, { t = "rf", n = f[1].n, r = { { f = 5, r = "J-ABCDEF", m = 1 } } })
  igual(Huddle.estado.staff.refs[5].r, "J-ABCDEF")
end)

prueba("staff: sin el panel no se manda ninguna ficha ni lista", function()
  local a, en = conStaff(false)
  entrar(a, en, 6, { license = LIC_B })
  Arnes.avanzar(a, 3000)
  igual(#deTipo(en, "fichas"), 0)
  recibir(a, { t = "mira", cada = 2000 })
  Arnes.avanzar(a, 3000)
  igual(#deTipo(en, "paquete"), 0)
end)

prueba("staff: con alguien mirando, lista completa y luego solo cambios; al dejar de mirar, nada (PS-01)", function()
  local a, en = conStaff()
  entrar(a, en, 5, { license = LIC_A })
  entrar(a, en, 8, { license = LIC_B })
  Arnes.avanzar(a, 5000)
  igual(#deTipo(en, "paquete"), 0, "nadie mira")
  recibir(a, { t = "mira", cada = 2000 })
  Arnes.avanzar(a, 1100)
  local p = deTipo(en, "paquete")
  igual(#p, 1)
  verdad(p[1].c == true, "completa")
  igual(#p[1].j, 2)
  igual(p[1].j[1][1], 5)
  igual(p[1].j[1][5], Huddle.sha256(LIC_A):sub(1, 8), "hl")
  igual(p[1].max, 2)
  Arnes.avanzar(a, 4000)
  igual(#deTipo(en, "paquete"), 1, "sin cambios no manda nada")
  a.jugadores[5].ping = 60
  Arnes.avanzar(a, 2000)
  igual(#deTipo(en, "paquete"), 1, "20 ms no es cambio")
  a.jugadores[5].ping = 90
  Arnes.avanzar(a, 2000)
  p = deTipo(en, "paquete")
  igual(#p, 2, "más de 30 ms sí")
  igual(#p[2].j, 1)
  Arnes.irse(a, 8)
  Arnes.avanzar(a, 2000)
  p = deTipo(en, "paquete")
  igual(p[#p].x[1], 8, "salida")
  recibir(a, { t = "deja" })
  local n = #deTipo(en, "paquete")
  a.jugadores[5].ping = 300
  Arnes.avanzar(a, 10000)
  igual(#deTipo(en, "paquete"), n, "nadie mira: nada")
  recibir(a, { t = "mira", cada = 0, una = true })
  Arnes.avanzar(a, 1100)
  igual(#deTipo(en, "paquete"), n + 1, "modo mínimo: una sola vez")
  Arnes.avanzar(a, 5000)
  igual(#deTipo(en, "paquete"), n + 1)
end)

local function ordenStaff(tipo, f, d, id)
  local o = { id = id, tipo = tipo, f = f, hl = Huddle.sha256(LIC_A):sub(1, 8), d = d or "{}", e = 1765900000000, c = 1765900030000 }
  o.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", o))
  return o
end

prueba("órdenes del staff: mensaje, aviso, expulsión, revivir sin marco y congelar con OneSync, con la línea en la consola", function()
  local a, en = conStaff()
  a.convars.onesync = "on"
  entrar(a, en, 5, { license = LIC_A })
  a.epoca = 1765900000
  a.reloj = 5000
  local function resultado(id)
    for _, m in ipairs(en.enviados) do
      if m.t == "resultado" and m.id == id then return m end
    end
  end
  recibir(a, { t = "orden", o = ordenStaff("mensaje", 5, Arnes.json.encode({ texto = "Hola", por = "Rafa" }), "1000000000000001") })
  igual(resultado("1000000000000001").estado, "hecho")
  igual(a.cliente[#a.cliente - 1].nombre, "huddle:mensaje")
  recibir(a, { t = "orden", o = ordenStaff("avisar", 5, Arnes.json.encode({ texto = "No corras", por = "Rafa" }), "1000000000000002") })
  igual(resultado("1000000000000002").estado, "hecho")
  local aviso = nil
  for _, c in ipairs(a.cliente) do
    if c.nombre == "huddle:aviso" then aviso = c end
  end
  igual(aviso.args[1], "1000000000000002")
  recibir(a, { t = "orden", o = ordenStaff("revivir", 5, "{}", "1000000000000003") })
  igual(resultado("1000000000000003").estado, "sin_permiso_local")
  igual(resultado("1000000000000003").detalle, "sin_marco")
  recibir(a, { t = "orden", o = ordenStaff("congelar", 5, "{}", "1000000000000004") })
  igual(resultado("1000000000000004").estado, "hecho")
  igual(a.congelados[1].activo, true)
  igual(a.congelados[1].ped, 1005)
  igual(resultado("1000000000000001").r, nil, "sin ficha no manda referencia")
  recibir(a, { t = "rf", n = deTipo(en, "fichas")[1].n, r = { { f = 5, r = "J-ABCDEF", m = 0 } } })
  recibir(a, { t = "orden", o = ordenStaff("expulsar", 5, Arnes.json.encode({ texto = "Conducción temeraria", por = "Rafa" }), "1000000000000005") })
  igual(resultado("1000000000000005").estado, "hecho")
  igual(resultado("1000000000000005").r, "J-ABCDEF", "la ficha sale del objetivo, no de quien manda la orden")
  verdad(a.expulsados[1].motivo:find("Conducción temeraria", 1, true), "motivo")
  local linea = false
  for _, l in ipairs(a.impresos) do
    if l:find("[huddle] Rafa", 1, true) and l:find("#5", 1, true) then linea = true end
  end
  verdad(linea, "consola")
  recibir(a, { t = "permisos", panel = true, ordenes = false })
  recibir(a, { t = "orden", o = ordenStaff("mensaje", 5, Arnes.json.encode({ texto = "x" }), "1000000000000006") })
  igual(resultado("1000000000000006").estado, "sin_permiso_local")
end)

prueba("órdenes: sin la clave de órdenes del enlace, todo se rechaza aunque venga firmado con la huella de la clave", function()
  local a, en = montarEnlace()
  abrirEnlace(a, en, true)
  recibir(a, { t = "orden", o = ORDEN_PING })
  local r = deTipo(en, "resultado")
  igual(r[1].estado, "rechazada")
end)

prueba("aviso al entrar: sale una vez por persona, con Entendido, y vuelve a salir al cambiar el texto (PS-22)", function()
  local a, en = conStaff()
  local d = entrar(a, en, 5, { license = LIC_A })
  igual(#d.tarjetas, 1, "una tarjeta")
  verdad(Arnes.json.encode(d.tarjetas[1]):find("Bahía Cobalto usa Huddle Gamers", 1, true), "texto con el servidor")
  verdad(d.hecho, "entra tras Entendido")
  Arnes.irse(a, 5)
  local d2 = entrar(a, en, 6, { license = LIC_A })
  igual(#d2.tarjetas, 0, "no vuelve a salir")
  recibir(a, { t = "permisos", panel = true, ordenes = true, nombre = "Otro nombre" })
  Arnes.irse(a, 6)
  local d3 = entrar(a, en, 7, { license = LIC_A })
  igual(#d3.tarjetas, 1, "al cambiar el texto vuelve a salir")
end)

prueba("aviso al entrar: con huddle_mapa 1 dice que el staff ve la posición, y sale otra vez a quien ya había visto el de antes", function()
  local a, en = conStaff()
  local d = entrar(a, en, 5, { license = LIC_A })
  igual(#d.tarjetas, 1, "la primera vez")
  verdad(not Arnes.json.encode(d.tarjetas[1]):find("mapa", 1, true), "sin mapa no lo nombra")
  Arnes.irse(a, 5)
  a.convars.huddle_mapa = "1"
  local d2 = entrar(a, en, 6, { license = LIC_A })
  igual(#d2.tarjetas, 1, "vuelve a salir")
  verdad(Arnes.json.encode(d2.tarjetas[1]):find("tiempo conectado, y tu posición en el mapa; eso no se guarda", 1, true), "lo dice")
end)

prueba("aviso al entrar: si no pulsa Entendido, a los 20 s sigue solo y no se da por visto", function()
  local a, en = conStaff()
  local d = Arnes.conectar(a, 5, { license = LIC_A })
  Arnes.avanzar(a, 1100)
  contestar(a, en, 1)
  Arnes.avanzar(a, 21000)
  verdad(d.hecho, "entra solo")
  igual(#d.tarjetas, 1)
  Arnes.unir(a, 5, 5)
  Arnes.irse(a, 5)
  local d2 = Arnes.conectar(a, 6, { license = LIC_A })
  Arnes.avanzar(a, 1100)
  contestar(a, en, 1)
  Arnes.avanzar(a, 1000)
  igual(#d2.tarjetas, 1, "vuelve a salir")
end)

prueba("aviso al entrar: lo visto caduca a los 365 días, se renueva al volver y no crece sin fin (P4)", function()
  local a, en = conStaff()
  entrar(a, en, 5, { license = LIC_A })
  local clave = "huddle:av:" .. Huddle.sha256(LIC_A):sub(1, 16)
  local version, dia = a.kvp[clave]:match("^(%x+):(%d+)$")
  verdad(version and dia, "versión y día")
  local hoy = os.time() // 86400
  igual(math.tointeger(tonumber(dia)), hoy)
  a.kvp[clave] = version .. ":" .. (hoy - 40)
  Arnes.irse(a, 5)
  local d = entrar(a, en, 6, { license = LIC_A })
  igual(#d.tarjetas, 0, "no vuelve a salir")
  igual(a.kvp[clave], version .. ":" .. hoy, "se renueva al volver tras 30 días")
  a.kvp["huddle:av:viejo000000000000"] = "abcd1234:" .. (hoy - 366)
  a.kvp["huddle:av:roto0000000000000"] = "abcd1234"
  a.kvp["huddle:av:reciente000000000"] = "abcd1234:" .. (hoy - 364)
  a.kvp["huddle:staff"] = "{}"
  Arnes.reiniciar(a, RAIZ, false)
  igual(a.kvp["huddle:av:viejo000000000000"], nil, "borra lo de hace más de un año")
  igual(a.kvp["huddle:av:roto0000000000000"], nil, "borra lo que no tiene fecha")
  igual(a.kvp["huddle:av:reciente000000000"], "abcd1234:" .. (hoy - 364), "deja lo reciente")
  verdad(a.kvp[clave] ~= nil, "deja lo de hoy")
  igual(a.kvp["huddle:staff"], "{}", "no toca otras claves")
end)

prueba("/privacidad enseña el aviso y /privacidad borrar pide el código con la huella de la licencia, una vez por minuto", function()
  local a, en = conStaff()
  entrar(a, en, 5, { license = LIC_A })
  Arnes.comando(a, "privacidad", 5, {})
  verdad(a.cliente[#a.cliente - 1].args[1].args[2]:find("usa Huddle Gamers", 1, true), "aviso")
  Arnes.comando(a, "privacidad", 5, { "borrar" })
  local b = deTipo(en, "borrar")
  igual(#b, 1)
  igual(b[1].h, Huddle.sha256(SAL .. "license:" .. LIC_A):sub(1, 32))
  Arnes.comando(a, "privacy", 5, { "delete" })
  igual(#deTipo(en, "borrar"), 1, "una por minuto")
  recibir(a, { t = "codigo", f = 5, c = "ABCD-EFGH" })
  verdad(a.cliente[#a.cliente].args[1].args[2]:find("ABCD-EFGH", 1, true), "código en el chat")
  recibir(a, { t = "codigo", f = 5, e = "sin_ficha" })
  verdad(a.cliente[#a.cliente].args[1].args[2]:find("ninguna ficha", 1, true))
end)

local KO = VECTOR.hc
local SERV = "AbCdEfGhIjKl"
local SALC = Huddle.sanciones.salCorta(SAL)
local DISCORD = "discord:123456"

local function dePieza(en, tipo)
  local r, vistas = {}, {}
  for _, m in ipairs(deTipo(en, "cola")) do
    for _, x in ipairs(m.m) do
      if x.t == tipo and not vistas[x.q] then
        vistas[x.q] = true
        r[#r + 1] = x
      end
    end
  end
  return r
end

local function acusar(a, en)
  local q = {}
  for _, m in ipairs(deTipo(en, "cola")) do
    for _, x in ipairs(m.m) do q[#q + 1] = x.q end
  end
  if #q > 0 then recibir(a, { t = "colar", q = q }) end
  return #q
end

local function hs(tipo, valor)
  return Huddle.staff.huella(SAL, tipo, valor)
end

local function sancion(id, h, fin)
  local e = { i = id, f = fin or 0, z = fin and fin > 0 and "18-01-2027 22:10" or "", m = "Conducción temeraria.", h = h }
  e.x = Huddle.hmac(KO, Huddle.sanciones.texto(SERV, SALC, e))
  return e
end

local function sobre(tipo, v, x, y, quitan, entradas)
  local firmas = {}
  for i, e in ipairs(entradas) do firmas[i] = e.x end
  return Huddle.hmac(KO, table.concat({ "hgfx-sanciones-1", SERV, SALC, tipo, v, x, y, table.concat(quitan, ","), table.concat(firmas, ",") }, "\n"))
end

local function lista(v, entradas, p, de)
  p, de = p or 1, de or 1
  return { t = "san", v = v, p = p, de = de, e = #entradas > 0 and entradas or setmetatable({}, Arnes.lista), firma = sobre("lista", v, p, de, {}, entradas) }
end

local function cambio(v, entradas, quitan)
  quitan = quitan or {}
  return { t = "sanc", v = v, a = v - 1, e = #entradas > 0 and entradas or setmetatable({}, Arnes.lista), q = #quitan > 0 and quitan or setmetatable({}, Arnes.lista), firma = sobre("cambio", v, v - 1, 0, quitan, entradas) }
end

local function conSanciones(entradas, v)
  local a, en = conStaff()
  recibir(a, { t = "clave", k = KO })
  recibir(a, { t = "permisos", panel = true, ordenes = true, sanciones = true, nombre = "Bahía Cobalto" })
  recibir(a, { t = "sal", s = SAL, v = v or 7 })
  if entradas then recibir(a, lista(v or 7, entradas)) end
  Arnes.avanzar(a, 1200)
  return a, en
end

local function intentar(a, en, f, ids, tokens)
  local d = Arnes.conectar(a, f, ids, tokens)
  Arnes.avanzar(a, 1100)
  contestar(a, en, 1)
  Arnes.avanzar(a, 600)
  if not d.hecho and #deTipo(en, "apela") > 0 then Arnes.avanzar(a, 4000) end
  return d
end

prueba("sanciones: el texto firmado y las huellas son los mismos que en Huddle (vector cruzado)", function()
  igual(SALC, "d64b93c9f1b60eb3")
  local e = { i = "S-4KQ7M2", f = 1768586400000, z = "16-01-2026 19:00", m = "Conducción temeraria repetida", h = { "i" .. hs("discord", DISCORD), "k" .. hs("token", "3:tokenuno") } }
  igual(e.h[1], "if8c9895a2c5e31f4727f97b402d94aba")
  igual(e.h[2], "kd749f09250b1c5c27d909e873fd2a20e")
  e.x = "affd8ab8664d3e2eed23ce058a7239d766a2ea9d39ba9d5a15a2f992a04e9f08"
  verdad(Huddle.sanciones.verificar(SERV, SALC, "2d711642b726b04401627ca9fbac32f5c8530fb1903cc4db02258717921a4881", e), "entrada")
  verdad(Huddle.sanciones.sobreValido(SERV, SALC, "2d711642b726b04401627ca9fbac32f5c8530fb1903cc4db02258717921a4881", "lista", { v = 7, e = { e }, firma = "7179a4f7e2f1121dbb3c9e9df3ce4d970433be3607445234fef90e27ba38b886" }, 1, 1), "lista")
  verdad(Huddle.sanciones.sobreValido(SERV, SALC, "2d711642b726b04401627ca9fbac32f5c8530fb1903cc4db02258717921a4881", "cambio", { v = 8, e = { e }, q = { "S-ABCDEF" }, firma = "32fe2bf0d84829aac63aab88d0eda810878bbe3abd15fb75916fa9c64161f955" }, 7, 0), "cambio")
  e.m = e.m .. "!"
  verdad(not Huddle.sanciones.verificar(SERV, SALC, "2d711642b726b04401627ca9fbac32f5c8530fb1903cc4db02258717921a4881", e), "tocada")
end)

prueba("sanciones: al llegar la sal pide la lista con su versión, y no se la pide a un Huddle anterior", function()
  local a, en = conStaff()
  igual(#deTipo(en, "sanciones"), 0, "Huddle anterior: sin versión en la sal")
  recibir(a, { t = "sal", s = SAL, v = 7 })
  local p = deTipo(en, "sanciones")
  igual(#p, 1)
  igual(p[1].v, 0)
  igual(p[1].s, SALC)
  igual(p[1].z, "Europe/Madrid")
end)

prueba("sanciones: quien vuelve con otra licencia y el mismo Discord no entra, y sus huellas nuevas viajan a la sanción (PS-10)", function()
  local fin = (1765900000 + 86400) * 1000
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A), "i" .. hs("discord", DISCORD) }, fin) })
  local d = intentar(a, en, 5, { license = LIC_B, discord = DISCORD }, { "3:nuevo" })
  verdad(d.hecho, "respuesta")
  igual(d.motivo, "No puedes entrar en Bahía Cobalto hasta el 18-01-2027 22:10. Motivo: Conducción temeraria. Referencia: S-AAAAAA. " .. Huddle.textos("es")("ape_sin_enlace"))
  Arnes.avanzar(a, 1100)
  local m = dePieza(en, "ampliar")
  igual(#m, 1)
  igual(m[1].s, "S-AAAAAA")
  igual(#m[1].i, 2, "la nueva y la que coincide")
  igual(#m[1].k, 1)
  local texto = Arnes.json.encode(m[1])
  verdad(not texto:find(LIC_B, 1, true) and not texto:find("123456", 1, true) and not texto:find("nuevo", 1, true), "nada en claro")
  igual(#lotes(en), 1, "se comprueba antes de la lista blanca y de la cola: Huddle no recibe la entrada")
end)

local function equipoComun(n)
  return "license:" .. string.rep(tostring(n), 40)
end

prueba("sanciones: dos tokens en común bloquean y uno solo deja entrar y avisa con sus huellas, una sola vez (PS-11)", function()
  local a, en = conSanciones({ sancion("S-BBBBBB", { "i" .. hs("license", LIC_A), "k" .. hs("token", "3:uno"), "k" .. hs("token", "4:dos") }) })
  local d = intentar(a, en, 5, { license = LIC_B }, { "3:uno", "4:dos", "5:tres" })
  igual(d.motivo, "No puedes volver a entrar en Bahía Cobalto. Motivo: Conducción temeraria. Referencia: S-BBBBBB. " .. Huddle.textos("es")("ape_equipo"))
  acusar(a, en)
  local e = entrar(a, en, 6, { license = LIC_C }, { "3:uno", "9:otro" })
  verdad(e.hecho and e.motivo == nil, "entra")
  Arnes.avanzar(a, 1100)
  acusar(a, en)
  Arnes.avanzar(a, 3000)
  local p = {}
  for _, x in ipairs(dePieza(en, "posible")) do if not x.b then p[#p + 1] = x end end
  igual(#p, 1, "una sola vez")
  igual(p[1].s, "S-BBBBBB")
  igual(p[1].e.f, 6)
  igual(p[1].e.i[1].h, hs("license", LIC_C))
  igual(#p[1].e.k, 2)
end)

prueba("sanciones: quien coincide solo por equipo sigue fuera, pero sus huellas no se suman ni arrastran a nadie más (decisión 37)", function()
  local a, en = conSanciones({ sancion("S-BBBBBB", { "i" .. hs("license", LIC_A), "k" .. hs("token", "3:uno"), "k" .. hs("token", "4:dos") }) })
  local d = intentar(a, en, 5, { license = LIC_B, discord = DISCORD }, { "3:uno", "4:dos", "5:tres", "6:cuatro" })
  verdad(d.motivo and d.motivo:find("S-BBBBBB", 1, true), "bloqueado")
  Arnes.avanzar(a, 1100)
  igual(#dePieza(en, "ampliar"), 0, "no amplía")
  igual(#Huddle.estado.san.ix.porId["S-BBBBBB"].h, 3)
  entrar(a, en, 6, { license = LIC_C }, { "5:tres", "6:cuatro" })
  igual(#a.expulsados, 0)
  verdad(Huddle.estado.jugadores[6], "quien comparte equipo con el segundo entra")
  recibir(a, cambio(8, { sancion("S-CCCCCC", { "i" .. hs("license", LIC_A), "k" .. hs("token", "5:tres"), "k" .. hs("token", "6:cuatro") }) }))
  Arnes.avanzar(a, 3000)
  igual(#a.expulsados, 1, "conectado: fuera por equipo")
  Arnes.avanzar(a, 1100)
  igual(#dePieza(en, "ampliar"), 0, "tampoco amplía con los conectados")
end)

prueba("sanciones: con más de 3 personas distintas solo por equipo se las deja entrar y se avisa; la misma persona no cuenta dos veces y aguanta un reinicio (decisión 38)", function()
  local a, en = conSanciones({ sancion("S-GGGGGG", { "i" .. hs("license", LIC_A), "k" .. hs("token", "3:comun"), "k" .. hs("token", "4:comun") }) })
  local comun = { "3:comun", "4:comun" }
  for f = 11, 13 do
    local d = intentar(a, en, f, { license = equipoComun(f - 10), discord = "discord:90" .. f }, comun)
    verdad(d.motivo and d.motivo:find("S-GGGGGG", 1, true), "persona " .. (f - 10) .. " fuera")
  end
  local otra = intentar(a, en, 14, { license = equipoComun(9), discord = "discord:9011" }, comun)
  verdad(otra.motivo and otra.motivo:find("S-GGGGGG", 1, true), "otra licencia de la misma persona no suma")
  acusar(a, en)
  Arnes.reiniciar(a, RAIZ, true)
  engancharEnlace(en)
  Arnes.avanzar(a, 500)
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  Arnes.avanzar(a, 1200)
  contestar(a, en, 1)
  local cuarta = entrar(a, en, 15, { license = equipoComun(4) }, comun)
  verdad(cuarta.hecho and cuarta.motivo == nil, "la cuarta entra")
  Arnes.avanzar(a, 1100)
  acusar(a, en)
  Arnes.avanzar(a, 1100)
  local avisos = {}
  for _, x in ipairs(dePieza(en, "posible")) do if not x.b then avisos[#avisos + 1] = x end end
  igual(#avisos, 1, "aviso al staff")
  igual(avisos[1].e.i[1].h, hs("license", equipoComun(4)))
  local primera = entrar(a, en, 16, { license = equipoComun(1), discord = "discord:9011" }, comun)
  verdad(primera.hecho and primera.motivo == nil, "y desde entonces, las demás también")
  local suya = Arnes.conectar(a, 17, { license = LIC_A }, comun)
  Arnes.avanzar(a, 5100)
  verdad(suya.motivo and suya.motivo:find("S-GGGGGG", 1, true), "la persona suspendida sigue fuera")
end)

prueba("sanciones: si Huddle ya la marcó como compartida, se respeta desde la primera persona", function()
  local e = { i = "S-GGGGGG", f = 0, z = "", m = "Trampas", c = 1, h = { "i" .. hs("license", LIC_A), "k" .. hs("token", "3:comun"), "k" .. hs("token", "4:comun") } }
  e.x = Huddle.hmac(KO, Huddle.sanciones.texto(SERV, SALC, e))
  local a, en = conSanciones({ e })
  local d = entrar(a, en, 11, { license = equipoComun(1) }, { "3:comun", "4:comun" })
  verdad(d.hecho and d.motivo == nil, "entra")
  Arnes.avanzar(a, 1100)
  igual(#dePieza(en, "posible"), 1)
  e.c = nil
  verdad(not Huddle.sanciones.verificar(SERV, SALC, KO, e), "la marca va firmada")
end)

prueba("sanciones: sin enlace, lo pendiente se guarda en el KVP, aguanta un reinicio y sale al volver el enlace o por HTTPS, sin repetir (FS-T3b, 8)", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A), "i" .. hs("discord", DISCORD) }) })
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado")
  local cuerpos = {}
  local ack = false
  a.servidor = function(p)
    if not p.url:find("/v1/lote", 1, true) then return 404, "" end
    cuerpos[#cuerpos + 1] = p.cuerpo
    local q = {}
    for _, x in ipairs(p.cuerpo.cola or {}) do q[#q + 1] = x.q end
    return 200, Arnes.json.encode({ v = 1, verificacion = "verificado", entradas = setmetatable({}, Arnes.lista), cola = ack and #q > 0 and q or nil })
  end
  local d = Arnes.conectar(a, 5, { license = LIC_B, discord = DISCORD }, { "3:nuevo" })
  Arnes.avanzar(a, 1100)
  verdad(d.motivo and d.motivo:find("S-AAAAAA", 1, true))
  Arnes.disparar(a, "txAdmin:events:playerWarned", "", { author = "Ana", reason = "Calma", actionId = "W1", targetIds = { LIC_A }, targetName = "Moli" })
  igual(#Huddle.estado.san.cola, 2)
  local guardadas = 0
  for k in pairs(a.kvp) do if k:sub(1, 10) == "huddle:sc:" then guardadas = guardadas + 1 end end
  igual(guardadas, 2, "en el KVP")
  Arnes.reiniciar(a, RAIZ, true)
  engancharEnlace(en)
  Arnes.avanzar(a, 12000)
  igual(#Huddle.estado.san.cola, 2, "siguen tras reiniciar y sin acuse")
  local visto
  for _, c in ipairs(cuerpos) do if c.cola then visto = c.cola end end
  igual(#visto, 2, "van por HTTPS")
  igual(visto[1].t, "ampliar", "en orden")
  igual(visto[2].t, "tx")
  ack = true
  Arnes.avanzar(a, 12000)
  igual(#Huddle.estado.san.cola, 0, "con acuse se quitan")
  for k in pairs(a.kvp) do verdad(k:sub(1, 10) ~= "huddle:sc:", "sin restos") end
  Arnes.disparar(a, "txAdmin:events:playerWarned", "", { author = "Ana", reason = "Otra", actionId = "W2", targetIds = { LIC_A }, targetName = "Moli" })
  local n = #dePieza(en, "tx")
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  Arnes.avanzar(a, 1100)
  igual(#dePieza(en, "tx"), n + 1, "al volver el enlace")
  for i = 1, 230 do Arnes.disparar(a, "txAdmin:events:playerWarned", "", { author = "Ana", reason = "x", actionId = "T" .. i, targetIds = { LIC_A }, targetName = "Moli" }) end
  igual(#Huddle.estado.san.cola, 200, "con tope")
end)

prueba("sanciones: apagar «Jugadores conectados» no quita las sanciones; apagar «Sanciones» sí, y lo dice en la consola", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  recibir(a, { t = "permisos", panel = false, ordenes = false, sanciones = true, nombre = "Bahía Cobalto" })
  igual(Huddle.estado.san.ix.total, 1)
  local d = intentar(a, en, 5, { license = LIC_A })
  verdad(d.motivo and d.motivo:find("S-AAAAAA", 1, true), "sigue fuera")
  recibir(a, { t = "permisos", panel = true, ordenes = true, sanciones = false, nombre = "Bahía Cobalto" })
  igual(Huddle.estado.san.ix.total, 0)
  local visto = false
  for _, l in ipairs(a.impresos) do if l:find("sanciones están apagadas", 1, true) then visto = true end end
  verdad(visto, "consola")
end)

prueba("sanciones: al borrar la cuenta de Huddle el recurso olvida su huella", function()
  local a, en = conSanciones({})
  entrar(a, en, 5, { license = LIC_A })
  Huddle.estado.jugadores[5].usuario = "01JUSUARIOAAAA"
  Huddle.estado.huellas[5] = { sal = SAL, u = "01JUSUARIOAAAA", en = 0, k = {}, i = { { t = "license", h = hs("license", LIC_A) }, { t = "huddle", h = hs("huddle", "01JUSUARIOAAAA") } } }
  recibir(a, { t = "olvida", h = hs("huddle", "01JUSUARIOAAAA") })
  igual(Huddle.estado.jugadores[5].usuario, nil)
  igual(Huddle.estado.huellas[5], nil)
end)

prueba("sanciones: con Huddle caído y tras reiniciar el recurso se sigue aplicando la última lista, respetando el fin (PS-12)", function()
  local fin = (1765900000 + 3600) * 1000
  local a = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }), sancion("S-CCCCCC", { "i" .. hs("license", LIC_B) }, fin) })
  a.servidor = function() return 0, "" end
  a.convars.huddle_si_cae = "abrir"
  Arnes.reiniciar(a, RAIZ, true)
  Arnes.avanzar(a, 500)
  local d = Arnes.conectar(a, 5, { license = LIC_A })
  Arnes.avanzar(a, 600)
  verdad(d.hecho and d.motivo:find("S-AAAAAA", 1, true), "permanente")
  local e = Arnes.conectar(a, 6, { license = LIC_B })
  Arnes.avanzar(a, 600)
  verdad(e.hecho and e.motivo:find("S-CCCCCC", 1, true), "vigente")
  a.epoca = a.epoca + 3600
  local g = Arnes.conectar(a, 7, { license = LIC_B })
  Arnes.avanzar(a, 40000)
  verdad(g.hecho and g.motivo == nil, "vencida: entra")
end)

prueba("sanciones: una lista tocada, cortada o de otra sal se ignora y se conserva la última buena", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  local mala = lista(9, { sancion("S-DDDDDD", { "i" .. hs("license", LIC_C) }) })
  mala.e[1].m = "otra cosa"
  recibir(a, mala)
  Arnes.avanzar(a, 1000)
  igual(Huddle.estado.san.ix.total, 1)
  verdad(Huddle.estado.san.ix.porId["S-AAAAAA"], "la buena sigue")
  local vacia = lista(9, {})
  vacia.firma = string.rep("0", 64)
  recibir(a, vacia)
  Arnes.avanzar(a, 1000)
  igual(Huddle.estado.san.ix.total, 1, "vacía sin firma no borra nada")
  recibir(a, lista(9, { sancion("S-DDDDDD", { "i" .. hs("license", LIC_C) }) }, 1, 2))
  Arnes.avanzar(a, 1000)
  igual(Huddle.estado.san.ix.total, 1, "incompleta")
  local malo = cambio(8, {}, { "S-AAAAAA" })
  malo.firma = string.rep("0", 64)
  recibir(a, malo)
  igual(Huddle.estado.san.ix.total, 1, "cambio sin firma")
  local d = intentar(a, en, 5, { license = LIC_A })
  verdad(d.motivo:find("S-AAAAAA", 1, true), "sigue bloqueando")
  local avisado = 0
  for _, l in ipairs(a.impresos) do if l:find("no es válida", 1, true) then avisado = avisado + 1 end end
  verdad(avisado >= 2, "consola")
end)

prueba("sanciones: un cambio pone y quita sin pedir la lista entera; si falta uno, la pide", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  recibir(a, cambio(8, { sancion("S-EEEEEE", { "i" .. hs("license", LIC_B) }) }, { "S-AAAAAA" }))
  igual(Huddle.estado.san.v, 8)
  igual(Huddle.estado.san.ix.total, 1)
  local d = intentar(a, en, 5, { license = LIC_A })
  verdad(d.hecho and d.motivo == nil or #d.tarjetas > 0, "levantada: entra al momento")
  local n = #deTipo(en, "sanciones")
  recibir(a, cambio(12, { sancion("S-FFFFFF", { "i" .. hs("license", LIC_C) }) }))
  igual(#deTipo(en, "sanciones"), n + 1, "pide la lista")
  igual(Huddle.estado.san.ix.total, 1)
end)

prueba("sanciones: al suspender a quien está dentro sale con su motivo, y por equipo no se saca a un grupo entero", function()
  local a, en = conSanciones({})
  a.convars.sv_maxclients = "64"
  for f = 11, 15 do entrar(a, en, f, { license = "license:" .. string.rep(tostring(f - 10), 40) }, { "3:comun", "4:comun" }) end
  entrar(a, en, 5, { license = LIC_A }, { "3:solo" })
  recibir(a, cambio(8, { sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) }))
  Arnes.avanzar(a, 3000)
  igual(#a.expulsados, 1)
  igual(a.expulsados[1].f, 5)
  verdad(a.expulsados[1].motivo:find("S-AAAAAA", 1, true))
  recibir(a, cambio(9, { sancion("S-GGGGGG", { "i" .. hs("license", LIC_B), "k" .. hs("token", "3:comun"), "k" .. hs("token", "4:comun") }) }))
  Arnes.avanzar(a, 3000)
  igual(#a.expulsados, 1, "cinco a la vez: nadie fuera")
  local visto = false
  for _, l in ipairs(a.impresos) do if l:find("más de 3 personas", 1, true) then visto = true end end
  verdad(visto, "consola")
  local avisos, vistos = 0, {}
  for _ = 1, 3 do
    acusar(a, en)
    Arnes.avanzar(a, 1100)
  end
  for _, x in ipairs(dePieza(en, "posible")) do
    if not x.b and not vistos[x.e.f] then
      vistos[x.e.f] = true
      avisos = avisos + 1
    end
  end
  igual(avisos, 5, "avisa de las cinco")
end)

prueba("sanciones: la que llega con la persona en la pantalla de carga se aplica al entrar, por identidad y por equipo (B2)", function()
  local a, en = conSanciones({})
  local uno = intentar(a, en, 65001, { license = LIC_A }, { "3:uno" })
  local dos = intentar(a, en, 65002, { license = LIC_B }, { "3:comun", "4:comun" })
  local tres = intentar(a, en, 65003, { license = LIC_C }, { "3:otro", "4:comun" })
  for _, d in ipairs({ uno, dos, tres }) do
    for _ = 1, 30 do
      if d.hecho then break end
      if d.responder then
        d.responder({ accion = "entendido" })
        d.responder = nil
      end
      Arnes.avanzar(a, 250)
    end
    verdad(d.hecho and d.motivo == nil, "pasa la conexión")
  end
  recibir(a, cambio(8, { sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }), sancion("S-GGGGGG", { "i" .. hs("license", "license:" .. string.rep("9", 40)), "k" .. hs("token", "3:comun"), "k" .. hs("token", "4:comun") }) }))
  Arnes.avanzar(a, 3000)
  igual(#a.expulsados, 0, "aún cargando")
  Arnes.unir(a, 65001, 5)
  Arnes.unir(a, 65002, 6)
  Arnes.unir(a, 65003, 7)
  Arnes.avanzar(a, 1100)
  igual(#a.expulsados, 2)
  igual(a.expulsados[1].f, 5)
  verdad(a.expulsados[1].motivo:find("S-AAAAAA", 1, true), "por identidad")
  igual(a.expulsados[2].f, 6)
  verdad(a.expulsados[2].motivo:find("S-GGGGGG", 1, true), "por equipo")
  verdad(Huddle.estado.jugadores[7], "con una sola huella entra")
  Arnes.avanzar(a, 1100)
  local avisado = false
  for _, x in ipairs(dePieza(en, "posible")) do if x.s == "S-GGGGGG" and x.e.f == 7 and not x.b then avisado = true end end
  verdad(avisado, "y se avisa al staff")
end)

prueba("sanciones: órdenes suspender, acortar y levantar con su línea en la consola; con otra persona en el número no se saca a nadie", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  Arnes.avanzar(a, 3000)
  a.epoca = 1765900000
  a.reloj = 5000
  local function resultado(id)
    for _, m in ipairs(en.enviados) do if m.t == "resultado" and m.id == id then return m end end
  end
  a.jugadores[5] = { ids = { license = LIC_A }, vivo = true, nombre = "Moli", tokens = {} }
  Huddle.estado.jugadores[5] = { licencia = LIC_A }
  local d = Arnes.json.encode({ s = "S-AAAAAA", n = "Moli", por = "Rafa", texto = "3.2 Conducción" })
  Huddle.estado.staff.refs[5] = { r = "J-AAAAAA", m = 0 }
  recibir(a, { t = "orden", o = ordenStaff("suspender_siempre", 5, Arnes.json.encode({ s = "S-AAAAAA", n = "Moli", r = "J-BBBBBB" }), "3000000000000009") })
  igual(resultado("3000000000000009").estado, "objetivo_cambiado", "la ficha es de otra persona")
  igual(#a.expulsados, 0)
  recibir(a, { t = "orden", o = ordenStaff("suspender_siempre", 5, d, "3000000000000001") })
  igual(resultado("3000000000000001").estado, "hecho")
  igual(a.expulsados[1].f, 5)
  a.jugadores[5].ids.license = LIC_B
  recibir(a, { t = "orden", o = ordenStaff("suspender", 5, d, "3000000000000002") })
  igual(resultado("3000000000000002").estado, "objetivo_cambiado")
  igual(#a.expulsados, 1)
  recibir(a, { t = "orden", o = ordenStaff("levantar", 5, d, "3000000000000003") })
  igual(resultado("3000000000000003").estado, "objetivo_cambiado")
  local o = ordenStaff("levantar", 5, d, "3000000000000004")
  o.f, o.hl = nil, nil
  o.firma = Huddle.hmac(KO, Huddle.ordenes.texto(SERV, o))
  recibir(a, { t = "orden", o = o })
  igual(resultado("3000000000000004").estado, "fallo", "aún está en la lista")
  recibir(a, cambio(8, {}, { "S-AAAAAA" }))
  o.id = "3000000000000005"
  o.firma = Huddle.hmac(KO, Huddle.ordenes.texto(SERV, o))
  recibir(a, { t = "orden", o = o })
  igual(resultado("3000000000000005").estado, "hecho")
  verdad(a.impresos[#a.impresos]:find("Rafa · suspensión levantada · S-AAAAAA Moli", 1, true), "consola")
end)

prueba("sanciones: la cuenta de Huddle también reconoce a quien vuelve con otra licencia", function()
  local a, en = conSanciones({ sancion("S-HHHHHH", { "i" .. hs("license", LIC_C), "i" .. hs("huddle", "01JUSUARIOAAAA") }) })
  local d = intentar(a, en, 5, { license = LIC_A })
  verdad(d.hecho and d.motivo and d.motivo:find("S-HHHHHH", 1, true), "bloqueada por la cuenta")
end)

prueba("sanciones: un fallo al comprobar no deja fuera a nadie, y sin puesto de staff no se aplica ni se guarda nada", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  Huddle.estado.san.ix.ids = nil
  local d = entrar(a, en, 5, { license = LIC_B })
  verdad(d.hecho and d.motivo == nil, "entra")
  recibir(a, { t = "permisos", panel = false, ordenes = false, nombre = "Bahía Cobalto" })
  igual(Huddle.estado.san.ix.total, 0)
  for k in pairs(a.kvp) do verdad(k:sub(1, 10) ~= "huddle:sa:", "sin restos") end
  local e = intentar(a, en, 6, { license = LIC_A })
  verdad(e.hecho and e.motivo == nil, "entra")
end)

prueba("sanciones: por HTTPS la lista llega con la clave y la sal, y solo se pide con el puesto encendido", function()
  local pedidas = {}
  local parte
  local a = montar(function(p)
    if not p.url:find("/v1/lote", 1, true) then return 404, "" end
    if p.cuerpo.sanciones then pedidas[#pedidas + 1] = p.cuerpo end
    return 200, Arnes.json.encode({ v = 1, verificacion = "verificado", entradas = setmetatable({}, Arnes.lista), sanciones = p.cuerpo.sanciones and { k = KO, sal = SAL, v = 4, partes = { parte } } or nil })
  end)
  parte = lista(4, { sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  Arnes.avanzar(a, 3000)
  igual(#pedidas, 0, "apagado: no pide")
  Huddle.estado.staff.sanciones = true
  Arnes.avanzar(a, 602000)
  igual(#pedidas, 1)
  igual(pedidas[1].version, "1.17.0")
  igual(pedidas[1].sanciones.z, "Europe/Madrid")
  igual(Huddle.estado.san.v, 4)
  verdad(Huddle.estado.san.ix.porId["S-AAAAAA"])
end)

prueba("txAdmin: sanción, aviso, expulsión y retirada se copian con huellas y su referencia, sin identificadores en claro", function()
  local a, en = conSanciones({})
  entrar(a, en, 5, { license = LIC_A, discord = DISCORD }, { "3:uno" })
  Arnes.disparar(a, "txAdmin:events:playerBanned", "", { author = "Ana", reason = "Trampas", actionId = "B1A2-C3D4", expiration = 1766000000, targetNetId = 5, targetIds = { LIC_A, DISCORD, "ip:203.0.113.7" }, targetHwids = { "3:uno" }, targetName = "Moli" })
  Arnes.disparar(a, "txAdmin:events:playerWarned", "", { author = "Ana", reason = "Calma", actionId = "W1A2-C3D4", targetNetId = 5, targetIds = { LIC_A }, targetName = "Moli" })
  Arnes.disparar(a, "txAdmin:events:playerKicked", "", { target = 5, author = "Ana", reason = "Fuera" })
  Arnes.disparar(a, "txAdmin:events:playerKicked", "", { target = -1, author = "Ana", reason = "Todos" })
  Arnes.disparar(a, "txAdmin:events:actionRevoked", "", { actionId = "B1A2-C3D4", actionType = "ban", playerIds = { LIC_A }, playerHwids = {}, revokedBy = "Rafa" })
  Arnes.disparar(a, "txAdmin:events:playerBanned", 7, { author = "Falso", reason = "x", actionId = "ZZZZ", targetIds = { LIC_A } })
  Arnes.avanzar(a, 1100)
  local m = dePieza(en, "tx")
  igual(#m, 4)
  igual(m[1].a, "sancion")
  igual(m[1].id, "B1A2-C3D4")
  igual(m[1].fin, 1766000000000)
  igual(#m[1].i, 2, "la IP no cuenta")
  igual(m[1].k[1], hs("token", "3:uno"))
  igual(m[2].a, "aviso")
  igual(m[3].a, "expulsion")
  igual(m[3].id, nil)
  igual(m[4].a, "revocada")
  igual(m[4].au, "Rafa")
  local texto = Arnes.json.encode(m)
  verdad(not texto:find(LIC_A, 1, true) and not texto:find("123456", 1, true) and not texto:find("203.0.113.7", 1, true) and not texto:find("3:uno", 1, true), "nada en claro")
end)

local function deBase64(t)
  local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  local r, v, b = {}, 0, 0
  for c in t:gmatch("[%w%+/]") do
    v, b = v << 6 | (abc:find(c, 1, true) - 1), b + 6
    if b >= 8 then
      b = b - 8
      r[#r + 1] = string.char(v >> b & 255)
    end
  end
  return table.concat(r)
end

local function deTrama(t)
  local d = deBase64(t)
  local version, parcial, n, cada = string.unpack("<BBI2I2I2", d)
  local r = { version = version, parcial = parcial == 1, cada = cada * 100, n = n, bytes = #d, j = {} }
  for i = 0, n - 1 do
    local f, x, y, z, rumbo, vel, estado, inst = string.unpack("<I2i2i2i2BBBB", d, 9 + i * 12)
    r.j[f] = { x = x, y = y, z = z, rumbo = rumbo * 2, vel = vel * 2, tipo = estado & 7, staff = estado & 8 > 0, sin = estado & 16 > 0, inst = inst }
  end
  return r
end

local function conMapa(jugadores, convars)
  local base = { huddle_mapa = "1", onesync = "on" }
  for k, v in pairs(convars or {}) do base[k] = v or nil end
  if convars and convars.huddle_mapa == false then base.huddle_mapa = nil end
  local a, en = montarEnlace(nil, base)
  en.tramas = {}
  AddEventHandler("huddle:enlace:binario", function(t) en.tramas[#en.tramas + 1] = deTrama(t) end)
  Arnes.avanzar(a, 1500)
  abrirEnlace(a, en)
  Arnes.avanzar(a, 1200)
  contestar(a, en, 1)
  for i, pos in ipairs(jugadores or {}) do
    a.jugadores[i] = { ids = { license = "license:" .. string.format("%040x", i) }, vivo = true, nombre = "Jugador" .. i, pos = pos }
    a.dentro[i] = true
    Huddle.estado.jugadores[i] = { licencia = "license:" .. string.format("%040x", i), staff = pos.staff == true }
  end
  return a, en
end

local function deTipo(en, t)
  local r = {}
  for _, m in ipairs(en.enviados) do if m.t == t then r[#r + 1] = m end end
  return r
end

local MAPA_SI = { t = "permisos", panel = true, ordenes = true, sanciones = false, mapa = true, nombre = "Bahía Cobalto" }

prueba("mapa: apagado de serie; dice si falta la convar o OneSync y no lee a nadie", function()
  local a, en = conMapa({ { x = 1, y = 1 } }, { huddle_mapa = false })
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 100)
  igual(#deTipo(en, "mapae"), 1)
  igual(deTipo(en, "mapae")[1].c, false)
  recibir(a, { t = "mapa", n = 0, cada = 2000, sc = 1000 })
  Arnes.avanzar(a, 20000)
  igual(#en.tramas, 0)
  igual(a.lecturas or 0, 0, "ni una lectura")
  a.convars.huddle_mapa = "1"
  Arnes.avanzar(a, 1200)
  igual(deTipo(en, "mapae")[2].c, true, "la convar se nota sin reiniciar")
end)

prueba("mapa: sin permiso de Huddle no se lee ni se manda nada aunque la convar esté puesta", function()
  local a, en = conMapa({ { x = 1, y = 1 } })
  recibir(a, { t = "permisos", panel = true, ordenes = true, sanciones = false, nombre = "Bahía Cobalto" })
  recibir(a, { t = "mapa", n = 0, cada = 2000, sc = 1000 })
  Arnes.avanzar(a, 20000)
  igual(#en.tramas, 0)
  igual(a.lecturas or 0, 0)
end)

prueba("mapa: las posiciones solo salen mientras alguien mira, con 12 bytes por persona", function()
  local a, en = conMapa({
    { x = 1100.4, y = -2900.6, z = 30, rumbo = 90.0, vel = 20.0, veh = "automobile" },
    { x = -500, y = 200, z = 12, staff = true, rumbo = 0.0 },
    { x = 10, y = 20, z = 5, inst = 7, veh = "heli" },
    { x = 10, y = 20, z = 5, inst = 9000, veh = "boat" }
  })
  a.jugadores[4].pos.veh = "bike"
  a.jugadores[5] = { ids = {}, vivo = true, nombre = "Nuevo" }
  Huddle.estado.jugadores[5] = { licencia = "license:" .. string.rep("9", 40) }
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 12000)
  igual(#en.tramas, 0, "nadie mira")
  recibir(a, { t = "mapa", n = 0, cada = 2000, sc = 1000 })
  Arnes.avanzar(a, 1200)
  igual(#en.tramas, 1, "la primera, al momento")
  local t = en.tramas[1]
  igual(t.bytes, 8 + 12 * 5)
  igual(t.cada, 2000)
  igual(t.j[1].x, 1100)
  igual(t.j[1].y, -2901)
  igual(t.j[1].rumbo, 270, "90 grados del juego es el oeste")
  igual(t.j[1].vel, 72)
  igual(t.j[1].tipo, 1)
  verdad(t.j[2].staff and t.j[2].tipo == 0, "staff a pie")
  igual(t.j[3].inst, 7)
  igual(t.j[3].tipo, 3)
  igual(t.j[4].inst, 255)
  igual(t.j[4].tipo, 2)
  verdad(t.j[5].sin, "sin posición todavía")
  Arnes.avanzar(a, 6000)
  verdad(#en.tramas >= 3 and #en.tramas <= 4, "cada 2 s: " .. #en.tramas)
  recibir(a, { t = "mapa", n = 0, cada = 0, sc = 0 })
  local antes = #en.tramas
  Arnes.avanzar(a, 10000)
  igual(#en.tramas, antes, "al cerrar, se corta")
end)

prueba("mapa: con más gente va más despacio y reparte la lectura en ticks", function()
  igual(Huddle.mapa.cadencia(2000, 500), 2000)
  igual(Huddle.mapa.cadencia(2000, 1000), 3000)
  igual(Huddle.mapa.cadencia(2000, 2000), 5000)
  igual(Huddle.mapa.cadencia(15000, 2000), 15000)
  local gente = {}
  for i = 1, 2000 do gente[i] = { x = i, y = -i } end
  local a, en = conMapa(gente)
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 5000)
  recibir(a, { t = "mapa", n = 0, cada = 2000, sc = 1000 })
  local mayor, previa = 0, a.lecturas or 0
  for _ = 1, 40 do
    Arnes.paso(a, 50)
    mayor = math.max(mayor, (a.lecturas or 0) - previa)
    previa = a.lecturas or 0
  end
  igual(mayor, 250, "como mucho 250 por tick")
  igual(#en.tramas, 1)
  igual(en.tramas[1].n, 2000)
  igual(en.tramas[1].bytes, 24008)
  igual(en.tramas[1].cada, 5000)
end)

prueba("mapa: si el tick va mal deja de leer 30 s y lo dice", function()
  local gente = {}
  for i = 1, 1000 do gente[i] = { x = i, y = -i } end
  local a, en = conMapa(gente)
  recibir(a, MAPA_SI)
  recibir(a, { t = "mapa", n = 0, cada = 2000, sc = 1000 })
  Arnes.avanzar(a, 2000)
  local antes = #en.tramas
  verdad(antes >= 1)
  for _ = 1, 40 do
    if #deTipo(en, "mapap") == 0 then Arnes.paso(a, 120) end
  end
  igual(#deTipo(en, "mapap"), 1)
  igual(deTipo(en, "mapap")[1].s, 30)
  antes = #en.tramas
  local lecturas = a.lecturas
  Arnes.avanzar(a, 28000)
  igual(#en.tramas, antes, "en pausa")
  igual(a.lecturas, lecturas)
  Arnes.avanzar(a, 6000)
  verdad(#en.tramas > antes, "y vuelve solo")
end)

prueba("mapa: seguir responde con nombre y ficha, manda 1 por segundo y se corta al irse", function()
  local a, en = conMapa({ { x = 1, y = 1 }, { x = 2, y = 2 } })
  local hl = Huddle.sha256(Huddle.estado.jugadores[2].licencia):sub(1, 8)
  Huddle.estado.staff.refs[2] = { r = "J-7Q4MAB", m = 0 }
  recibir(a, MAPA_SI)
  recibir(a, { t = "mapa", n = 3, cada = 2000, sc = 1000, sigue = { { 2, hl } } })
  local s = deTipo(en, "seguidos")
  igual(#s, 1)
  igual(s[1].n, 3)
  igual(s[1].j[1][1], 2)
  igual(s[1].j[1][3], "Jugador2")
  igual(s[1].j[1][4], "J-7Q4MAB")
  Arnes.avanzar(a, 5000)
  local parciales = 0
  for _, t in ipairs(en.tramas) do if t.parcial then
    parciales = parciales + 1
    igual(t.n, 1)
    verdad(t.j[2], "solo la persona seguida")
  end end
  verdad(parciales >= 4, "cada segundo: " .. parciales)
  recibir(a, { t = "mapa", n = 4, cada = 2000, sc = 1000, sigue = { { 2, "00000000" } } })
  igual(deTipo(en, "seguidos")[2].j, nil, "otra persona con el mismo número no vale")
  recibir(a, { t = "mapa", n = 5, cada = 2000, sc = 1000, sigue = { { 2, hl } } })
  Arnes.irse(a, 2)
  local todos = deTipo(en, "seguidos")
  igual(todos[#todos].j, nil, "al irse avisa")
end)

local function repartir(n, fn)
  local g = {}
  for i = 1, n do g[i] = fn(i) end
  return g
end

local MIRA_NADIE = { t = "mapa", n = 0, cada = 0, sc = 0, tr = 1 }

local function deTrafico(t)
  local d = deBase64(t)
  local version, cero, n, plano = string.unpack("<BBI2I4", d)
  local r = { version = version, cero = cero, n = n, plano = plano, bytes = #d, c = {} }
  for i = 0, n - 1 do
    local cx, cy, z, coches, peatones = string.unpack("<i2i2i2BB", d, 9 + i * 8)
    local k = cx .. ":" .. cy
    r.c[k] = r.c[k] or {}
    table.insert(r.c[k], { z = z, coches = coches, peatones = peatones })
  end
  return r
end

local function conTrafico(entidades, jugadores, orden)
  local a, en = conMapa(jugadores)
  en.trafico = {}
  AddEventHandler("huddle:enlace:trafico", function(t) en.trafico[#en.trafico + 1] = deTrafico(t) end)
  for i, x in ipairs(entidades) do a.entidades[500000 + i] = x end
  a.epoca = 1765900800 - a.reloj // 1000
  recibir(a, MAPA_SI)
  recibir(a, orden or MIRA_NADIE)
  return a, en
end

local function coche(x, y, extra)
  local r = { clase = "vehiculo", veh = "automobile", x = x, y = y, z = 30, vel = 12.0 }
  for k, v in pairs(extra or {}) do r[k] = v end
  return r
end

local function peaton(x, y, extra)
  local r = { clase = "ped", x = x, y = y, z = 30, vel = 1.4 }
  for k, v in pairs(extra or {}) do r[k] = v end
  return r
end

local function cerrarHoraTrafico(a, horas)
  a.epoca = a.epoca + 3600 * (horas or 1)
  Arnes.avanzar(a, 3000)
end

prueba("tráfico: solo cuenta coches y peatones del juego que se mueven; nunca a un jugador, ni como conductor ni como pasajero (PS-27)", function()
  local a, en = conTrafico({
    coche(105, 205),
    coche(1105, 205, { pop = 7 }),
    coche(1205, 205, { pop = 2 }),
    coche(1305, 205, { conductor = 1001 }),
    coche(1405, 205),
    coche(1505, 205, { vel = 0.2 }),
    coche(1605, 205, { veh = "heli" }),
    coche(1705, 205, { inst = 4 }),
    coche(1805, 205, { conductor = 0 }),
    peaton(-105, 205),
    peaton(-1105, 205, { pop = 7 }),
    peaton(-1205, 205, { dentro = 500001 }),
    peaton(-1305, 205, { vel = 0.0 })
  }, { { x = 3005, y = 205, vel = 5.0 }, { x = 3105, y = 205, vel = 15.0, veh = "automobile" }, { x = 1405, y = 205, vel = 12.0, pasajero = 500005 } })
  a.jugadores[1].pop, a.jugadores[2].pop = 5, 5
  Arnes.avanzar(a, 11000)
  cerrarHoraTrafico(a)
  igual(#en.trafico, 1)
  local t = en.trafico[1]
  igual(t.version, 2)
  igual(t.n, 2, "solo dos celdas")
  igual(t.bytes, 8 + 2 * 8)
  verdad(t.c["10:20"][1].coches >= 2 and t.c["10:20"][1].peatones == 0, "el coche")
  verdad(t.c["-11:20"][1].peatones >= 2 and t.c["-11:20"][1].coches == 0, "el peatón")
  igual(t.c["10:20"][1].z, 30)
end)

prueba("tráfico: un puente y la calle de debajo son dos alturas de la misma celda, y una tercera se descarta", function()
  local t = Huddle.mapa.traficoNuevo()
  for _ = 1, 300 do Huddle.mapa.sumarTrafico(t, 5, 5, 30.0, true) end
  Huddle.mapa.sumarTrafico(t, 6, 6, 34.0, false)
  Huddle.mapa.sumarTrafico(t, 7, 7, 42.0, true)
  igual(Huddle.mapa.sumarTrafico(t, 7, 7, 60.0, true), false)
  igual(Huddle.mapa.sumarTrafico(t, 16010, 0, 30.0, true), false, "fuera del mundo")
  igual(Huddle.mapa.sumarTrafico(t, 0 / 0, 0, 30.0, true), false, "sin número")
  igual(#t.claves, 2)
  local d = deTrafico((Huddle.mapa.trozoTrafico(t, 1)))
  igual(d.c["0:0"][1].coches, 255, "el contador no da la vuelta")
  igual(d.c["0:0"][1].peatones, 1)
  igual(d.c["0:0"][2].z, 42)
end)

prueba("tráfico: con el mapa apagado, sin permiso, sin que Huddle lo pida o en ahorro máximo, no mira ni una entidad", function()
  for _, caso in ipairs({ { convar = false }, { permiso = false }, { orden = { t = "mapa", n = 0, cada = 0, sc = 0 } }, { orden = { t = "mapa", n = 0, cada = 0, sc = 0, tr = 0 } } }) do
    local a, en = conTrafico({ coche(5, 5) }, { { x = 1, y = 1 } }, caso.orden)
    if caso.convar == false then a.convars.huddle_mapa = "0" end
    if caso.permiso == false then recibir(a, { t = "permisos", panel = true, ordenes = true, mapa = false, nombre = "Bahía Cobalto" }) end
    a.miradas, a.listados = 0, 0
    Arnes.avanzar(a, 1200)
    a.miradas, a.listados = 0, 0
    Arnes.avanzar(a, 20000)
    cerrarHoraTrafico(a)
    igual(a.listados, 0)
    igual(a.miradas, 0)
    igual(#en.trafico, 0)
  end
end)

prueba("tráfico: al apagar el mapa se olvida lo de la hora; si solo se cae el enlace, se conserva", function()
  local a, en = conTrafico({ coche(5, 5) }, { { x = 1, y = 1 } })
  Arnes.avanzar(a, 6000)
  verdad(#Huddle.mapa.actual.trafico.claves > 0)
  TriggerEvent("huddle:enlace:estado", "cerrado")
  Arnes.avanzar(a, 2000)
  verdad(#Huddle.mapa.actual.trafico.claves > 0, "sin enlace sigue")
  abrirEnlace(a, en)
  recibir(a, MAPA_SI)
  a.convars.huddle_mapa = "0"
  Arnes.avanzar(a, 2000)
  igual(#Huddle.mapa.actual.trafico.claves, 0)
  for k, v in pairs(a.kvp) do verdad(not tostring(k):find("trafico", 1, true) and not tostring(v):find("trafico", 1, true), "nada en disco") end
end)

prueba("tráfico: al borrar el plano, lo que el recurso llevaba contado se tira, y lo nuevo va marcado con el plano nuevo", function()
  local a, en = conTrafico({ coche(5, 5) }, {}, { t = "mapa", n = 0, cada = 0, sc = 0, tr = 1, pl = 1798000000 })
  Arnes.avanzar(a, 6000)
  verdad(#Huddle.mapa.actual.trafico.claves > 0)
  recibir(a, { t = "mapa", n = 0, cada = 0, sc = 0, tr = 1, pl = 1798000000 })
  verdad(#Huddle.mapa.actual.trafico.claves > 0, "la misma orden no borra nada")
  a.entidades[500001].x = 905
  recibir(a, { t = "mapa", n = 0, cada = 0, sc = 0, tr = 1, pl = 1798000777 })
  igual(#Huddle.mapa.actual.trafico.claves, 0, "borrado al momento")
  Arnes.avanzar(a, 6000)
  cerrarHoraTrafico(a)
  igual(#en.trafico, 1)
  igual(en.trafico[1].plano, 1798000777)
  igual(en.trafico[1].n, 1)
  verdad(en.trafico[1].c["90:0"] ~= nil and en.trafico[1].c["0:0"] == nil, "nada de antes del borrado")
end)

prueba("tráfico: un lote a medio enviar cuando se borra el plano no sale", function()
  local a, en = conTrafico({}, {}, { t = "mapa", n = 0, cada = 0, sc = 0, tr = 1, pl = 7 })
  Arnes.avanzar(a, 1500)
  for i = 0, 19999 do Huddle.mapa.sumarTrafico(Huddle.mapa.actual.trafico, (i % 200) * 10 + 5, (i // 200) * 10 + 5, 20.0, true) end
  a.epoca = a.epoca + 3600
  for _ = 1, 40 do
    if not Huddle.mapa.actual.envio then Arnes.paso(a, 50) end
  end
  verdad(Huddle.mapa.actual.envio ~= nil, "a medias")
  recibir(a, { t = "mapa", n = 0, cada = 0, sc = 0, tr = 1, pl = 8 })
  Arnes.avanzar(a, 5000)
  igual(#en.trafico, 0)
end)

prueba("lo de dónde se juntan los jugadores ya no se recoge: mirando el plano no se lee la posición de nadie ni sale nada", function()
  local a, en = conTrafico({ coche(5, 5) }, { { x = 1, y = 1 }, { x = 2, y = 2 }, { x = 3, y = 3 }, { x = 4, y = 4 } })
  a.lecturasJugador = 0
  Arnes.avanzar(a, 12000)
  igual(a.lecturasJugador, 0, "ni una posición de jugador")
  recibir(a, { t = "mapa", n = 0, cada = 2000, sc = 1000, tr = 1 })
  Arnes.avanzar(a, 3000)
  verdad(a.lecturasJugador > 0, "y con alguien mirando sí, para comprobar que se cuentan")
  en.tramas = {}
  recibir(a, MIRA_NADIE)
  cerrarHoraTrafico(a)
  igual(#deTipo(en, "paso"), 0)
  igual(#en.tramas, 0)
  igual(#en.trafico, 1)
  igual(Huddle.mapa.actual.paso, nil)
end)

prueba("tráfico: un lote por hora, y uno cada 6 en modo ahorro", function()
  local a, en = conTrafico({ coche(5, 5) }, {})
  for _ = 1, 3 do
    Arnes.avanzar(a, 6000)
    cerrarHoraTrafico(a)
  end
  igual(#en.trafico, 3)
  recibir(a, { t = "mapa", n = 0, cada = 0, sc = 0, tr = 6 })
  for _ = 1, 12 do
    Arnes.avanzar(a, 6000)
    cerrarHoraTrafico(a)
  end
  igual(#en.trafico, 5)
end)

prueba("tráfico: como mucho 500 entidades por tick y 4.000 por muestra, y con más va turnándose hasta verlas todas", function()
  local entidades = {}
  for i = 1, 6000 do entidades[i] = i % 2 == 0 and coche(i * 2 - 6000, 5) or peaton(i * 2 - 6000, 505) end
  local a = conTrafico(entidades, {})
  Arnes.avanzar(a, 1100)
  local peor, total = 0, 0
  for _, n in pairs(a.miradasTick) do
    peor, total = math.max(peor, n), total + n
  end
  igual(peor, 500)
  igual(total, 4000)
  Arnes.avanzar(a, 11000)
  local vistas = 0
  for _, k in ipairs(Huddle.mapa.actual.trafico.claves) do vistas = vistas + (k and 1 or 0) end
  igual(vistas, 2401, "todas las celdas")
end)

prueba("tráfico: el lote no pasa de 20.000 registros, se arma en trozos y llega entero", function()
  local a, en = conTrafico({}, {})
  Arnes.avanzar(a, 1500)
  local t = Huddle.mapa.actual.trafico
  for i = 0, 25000 do Huddle.mapa.sumarTrafico(t, (i % 200) * 10 + 5, (i // 200) * 10 + 5, 20.0, true) end
  igual(#t.claves, Huddle.mapa.REGISTROS_TRAFICO)
  cerrarHoraTrafico(a)
  igual(#en.trafico, 1)
  igual(en.trafico[1].n, 20000)
  igual(en.trafico[1].bytes, 8 + 20000 * 8)
  igual(en.trafico[1].c["199:99"][1].coches, 1)
  igual(en.trafico[1].c["0:0"][1].coches, 1)
end)

prueba("tráfico: las posiciones no esperan a que acabe la muestra, y si el tick va mal también descansa", function()
  local entidades = {}
  for i = 1, 4000 do entidades[i] = coche(i - 2000, 5) end
  local a, en = conTrafico(entidades, { { x = 1, y = 1 } }, { t = "mapa", n = 0, cada = 2000, sc = 1000, tr = 1 })
  Arnes.avanzar(a, 10500)
  verdad(#en.tramas >= 5, "tramas: " .. #en.tramas)
  Arnes.paso(a, 5000)
  for _ = 1, 5 do Arnes.paso(a, 300) end
  igual(#deTipo(en, "mapap"), 1)
  igual(Huddle.mapa.actual.recorrido, nil)
end)

if os.getenv("HUDDLE_MEDIR") then
  prueba("medida: coste en Lua del muestreo con 2.000 entidades", function()
    local e = {}
    for i = 1, 1000 do e[i] = coche(i * 7 - 3500, i * 11 % 9000 - 4000) end
    for i = 1001, 2000 do e[i] = peaton(i * 7 - 10500, i * 11 % 9000 - 4000) end
    local a = conTrafico(e, {})
    local peor, total, n = 0, 0, 0
    for _ = 1, 40 do
      Huddle.mapa.actual.recorrido = { ocupados = {}, vehiculos = GetAllVehicles(), peatones = GetAllPeds(), total = 2000, quedan = 2000, i = 0 }
      while Huddle.mapa.actual.recorrido do
        local t0 = os.clock()
        Arnes.paso(a, 1)
        local d = (os.clock() - t0) * 1000
        peor, total, n = math.max(peor, d), total + d, n + 1
      end
    end
    io.stdout:write(string.format("      %.2f ms por muestra, %.2f ms por tick de media, %.2f el peor\n", total / 40, total / n, peor))
  end)
end

local function avisosDe(a, f)
  local r = {}
  for _, e in ipairs(a.cliente) do if e.nombre == "huddle:aviso" and e.f == f then r[#r + 1] = e.args end end
  return r
end

prueba("aviso del mapa: a quien ya estaba dentro le sale una vez, y con Entendido no vuelve a salir al entrar (P8)", function()
  local a, en = conStaff()
  a.convars.onesync = "on"
  entrar(a, en, 5, { license = LIC_A })
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 3000)
  igual(#avisosDe(a, 5), 0, "sin la convar no se ve a nadie y no se avisa")
  a.convars.huddle_mapa = "1"
  Arnes.avanzar(a, 5000)
  local v = avisosDe(a, 5)
  igual(#v, 1, "una vez")
  verdad(v[1][3]:find("tu posición en el mapa", 1, true), "lo dice")
  verdad(#v[1][3] <= 99, "cabe en una línea del juego: " .. #v[1][3])
  recibir(a, { t = "permisos", panel = true, ordenes = true, mapa = false, nombre = "Bahía Cobalto" })
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 3000)
  igual(#avisosDe(a, 5), 1, "apagar y encender no lo repite")
  Arnes.disparar(a, "huddle:aviso:entendido", 5, v[1][1])
  Arnes.irse(a, 5)
  local d = entrar(a, en, 6, { license = LIC_A })
  igual(#d.tarjetas, 0, "ya lo ha visto")
  Arnes.avanzar(a, 3000)
  igual(#avisosDe(a, 6), 0, "ni dentro ni al entrar")
end)

prueba("aviso del mapa: quien no pulsa Entendido lo ve al volver, y quien entra con el mapa encendido no lo ve dos veces (P8)", function()
  local a, en = conStaff()
  a.convars.onesync = "on"
  entrar(a, en, 5, { license = LIC_A })
  a.convars.huddle_mapa = "1"
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 3000)
  igual(#avisosDe(a, 5), 1)
  Arnes.disparar(a, "huddle:aviso:entendido", 5, string.rep("0", 16))
  Arnes.irse(a, 5)
  local d = entrar(a, en, 6, { license = LIC_A })
  igual(#d.tarjetas, 1, "la tarjeta al entrar")
  Arnes.avanzar(a, 3000)
  igual(#avisosDe(a, 6), 0, "y no otra vez dentro")
end)

prueba("T-253: /huddle_punto manda la posición de quien lo escribe solo mientras se calibra, con freno y sin nada más", function()
  local a, en = conMapa({ { x = 120.04, y = -2310.26, z = 30 }, { x = 5, y = 6, z = 7 } })
  local function dicho(f)
    local u = a.cliente[#a.cliente]
    igual(u.f, f)
    return u.args[1].args[2]
  end
  Arnes.comando(a, "huddle_punto", 1, { "1" })
  igual(#deTipo(en, "punto"), 0, "sin calibrar no sale nada")
  verdad(dicho(1):find("solo le sirve al dueño", 1, true))
  recibir(a, { t = "calibra", s = 900 })
  Arnes.comando(a, "huddle_punto", 0, { "1" })
  Arnes.comando(a, "huddle_punto", 1, { "4" })
  Arnes.comando(a, "huddle_punto", 1, {})
  igual(#deTipo(en, "punto"), 0)
  verdad(dicho(1):find("1, 2 o 3", 1, true))
  Arnes.comando(a, "huddle_punto", 1, { "2" })
  local m = deTipo(en, "punto")
  igual(#m, 1)
  igual(m[1].f, 1)
  igual(m[1].n, 2)
  igual(m[1].x, 120.0)
  igual(m[1].y, -2310.3)
  igual(m[1].h, Huddle.sha256("license:" .. string.format("%040x", 1)))
  local campos = 0
  for _ in pairs(m[1]) do campos = campos + 1 end
  igual(campos, 6, "ni nombre ni identificadores en claro")
  Arnes.comando(a, "huddle_punto", 1, { "3" })
  igual(#deTipo(en, "punto"), 1, "freno")
  recibir(a, { t = "punto", f = 1, n = 2, ok = true })
  verdad(dicho(1):find("Punto 2 enviado", 1, true))
  recibir(a, { t = "punto", f = 2, n = 2 })
  verdad(dicho(2):find("solo le sirve al dueño", 1, true))
  Arnes.avanzar(a, 3100)
  recibir(a, { t = "calibra", s = 0 })
  Arnes.comando(a, "huddle_punto", 1, { "3" })
  igual(#deTipo(en, "punto"), 1, "al cerrar la calibración deja de mandar")
  recibir(a, { t = "calibra", s = 2 })
  Arnes.avanzar(a, 2100)
  Arnes.comando(a, "huddle_punto", 1, { "3" })
  igual(#deTipo(en, "punto"), 1, "la calibración caduca sola")
end)

prueba("T-253: sin OneSync, /huddle_punto lo dice y no manda nada", function()
  local a, en = conMapa({ { x = 1, y = 2, z = 3 } }, { onesync = "off" })
  recibir(a, { t = "calibra", s = 900 })
  Arnes.comando(a, "huddle_punto", 1, { "1" })
  igual(#deTipo(en, "punto"), 0)
  verdad(a.cliente[#a.cliente].args[1].args[2]:find("OneSync", 1, true))
end)

prueba("aviso del mapa: con mucha gente se reparte entre vueltas", function()
  local a = conMapa(repartir(120, function(i) return { x = i, y = 1 } end))
  recibir(a, MAPA_SI)
  local mayor, antes = 0, 0
  for _ = 1, 100 do
    Arnes.paso(a, 100)
    local n = 0
    for _, e in ipairs(a.cliente) do if e.nombre == "huddle:aviso" then n = n + 1 end end
    mayor, antes = math.max(mayor, n - antes), n
  end
  igual(antes, 120)
  igual(mayor, 50)
end)

local function preguntar(a, quien, n)
  local r = nil
  local escuchas = a.manejadores["huddle:actualizador:respuesta"]
  a.manejadores["huddle:actualizador:respuesta"] = { function(t) r = Arnes.json.decode(t) end }
  a.invocador = quien or "huddle_actualizador"
  TriggerEvent("huddle:actualizador:pregunta", n or 7)
  a.invocador = nil
  a.manejadores["huddle:actualizador:respuesta"] = escuchas
  return r
end

local function preparar(a, cerrar, quien)
  a.invocador = quien or "huddle_actualizador"
  TriggerEvent("huddle:actualizador:prepara", cerrar)
  a.invocador = nil
end

local function versionDe(fichero, patron)
  return io.open(RAIZ .. "/" .. fichero):read("a"):match(patron)
end

prueba("T-256: el manifiesto, el Lua y el Node llevan la misma versión", function()
  local v = versionDe("fxmanifest.lua", 'version "(%d+%.%d+%.%d+)"')
  verdad(v)
  igual(versionDe("servidor.lua", 'local VERSION = "([^"]+)"'), v)
  igual(versionDe("enlace.js", 'const VERSION = "([^"]+)"'), v)
end)

prueba("T-256: los comodines cargan todas las piezas y el orden dentro de cada uno no importa", function()
  local normal = Arnes.resolver(RAIZ)
  local vistos, esperados = {}, {}
  for _, x in ipairs(normal) do vistos[x] = true end
  for _, x in ipairs({ "alertas", "anuncios", "apelaciones", "cola", "consola", "diagnostico", "lista", "mapa", "ordenes", "relevo", "reportes", "sanciones", "sha256", "sonda", "staff", "tarjetas", "textos" }) do esperados[#esperados + 1] = "nucleo/" .. x .. ".lua" end
  for _, x in ipairs({ "esx", "ninguno", "qbcore", "qbox", "revivir" }) do esperados[#esperados + 1] = "adaptadores/" .. x .. ".lua" end
  for _, x in ipairs(esperados) do verdad(vistos[x], x) end
  igual(normal[#normal - 2], "servidor.lua")
  igual(normal[#normal - 1], "mapa.lua")
  igual(normal[#normal], "enlace.js")
  igual(#normal, #esperados + 3, "ficheros de más")
  local vuelto = {}
  for i = #esperados, 1, -1 do
    if esperados[i]:match("^nucleo/") then vuelto[#vuelto + 1] = esperados[i] end
  end
  for _, x in ipairs(normal) do if not x:match("^nucleo/") then vuelto[#vuelto + 1] = x end end
  local a = Arnes.nuevo({ servidor = function() return 200, "{}" end, convars = { huddle_clave = CLAVE } })
  Arnes.instalar(a)
  Huddle = nil
  Arnes.cargar(a, RAIZ, vuelto)
  Arnes.avanzar(a, 1500)
  igual(preguntar(a).vivo, true)
  verdad(Huddle.adaptadores.esx.revivir, "revivir completa los marcos")
end)

prueba("T-256: solo el ayudante pregunta o prepara; un jugador u otro recurso, no", function()
  local a = montar(function() return 0, "" end)
  Arnes.avanzar(a, 1500)
  igual(preguntar(a, "otro_recurso"), nil)
  igual(preguntar(a, "huddle"), nil)
  local r = nil
  a.manejadores["huddle:actualizador:respuesta"] = { function() r = true end }
  a.invocador = nil
  TriggerEvent("huddle:actualizador:pregunta", 1)
  igual(r, nil, "sin recurso que lo pida")
  preparar(a, true, "otro_recurso")
  igual(Huddle.estado.preparado, nil)
  igual(Huddle.estado.cerrando, nil)
  TriggerEvent("huddle:actualizador:prepara", true)
  igual(Huddle.estado.cerrando, nil)
  igual(preguntar(a, nil, 42).n, 42)
end)

prueba("T-256: la señal de vida dice la versión cargada, si las vueltas siguen y si ha contestado Huddle", function()
  local contesta = false
  local a = montar(function() if contesta then return 401, "" end return 0, "" end)
  igual(preguntar(a).vivo, false, "aún no ha dado una vuelta")
  Arnes.avanzar(a, 1500)
  local r = preguntar(a)
  igual(r.v, versionDe("fxmanifest.lua", 'version "(%d+%.%d+%.%d+)"'))
  igual(r.de, "lua")
  igual(r.vivo, true)
  igual(r.contacto, false, "Huddle caído")
  contesta = true
  Arnes.avanzar(a, 12000)
  igual(preguntar(a).contacto, true)
  a.hilos = {}
  a.reloj = a.reloj + 11000
  igual(preguntar(a).vivo, false, "bucle parado")
end)

prueba("T-256: sin mapa.lua no hay señal de vida", function()
  local a = Arnes.nuevo({ servidor = function() return 0, "" end, convars = { huddle_clave = CLAVE } })
  Arnes.instalar(a)
  Huddle = nil
  local orden = {}
  for _, x in ipairs(Arnes.resolver(RAIZ)) do if x ~= "mapa.lua" then orden[#orden + 1] = x end end
  Arnes.cargar(a, RAIZ, orden)
  Arnes.avanzar(a, 1500)
  igual(preguntar(a).vivo, false)
end)

prueba("T-256: el momento seguro cuenta a quien conecta, a quien carga, la cola, los envíos y el reinicio de txAdmin", function()
  local a = montar(responder(function(c)
    return { entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JU" .. e.f, prioridad = 0, grupos = {} } end) }
  end), { huddle_clave = CLAVE, sv_maxclients = "1" })
  Arnes.avanzar(a, 1500)
  igual(preguntar(a).conectando, 0)
  local d = Arnes.conectar(a, 70001, { license = LIC_A })
  igual(preguntar(a).conectando, 1)
  Arnes.avanzar(a, 3000)
  verdad(d.hecho)
  igual(preguntar(a).conectando, 1, "cargando")
  Arnes.unir(a, 70001, 1)
  igual(preguntar(a).conectando, 0)
  Arnes.conectar(a, 70002, { license = LIC_B })
  Arnes.avanzar(a, 3000)
  local r = preguntar(a)
  igual(r.cola, 1)
  igual(r.conectando, 1)
  igual(r.envio, false)
  local mapa = Huddle.mapa.actual
  for _, x in ipairs({ { Huddle.estado, "enEnvio", {} }, { Huddle.estado.staff, "enviando", {} }, { mapa, "envio", {} }, { Huddle.estado, "avisos", { { t = "anuncio" } } } }) do
    local antes = x[1][x[2]]
    x[1][x[2]] = x[3]
    igual(preguntar(a).envio, true, x[2])
    x[1][x[2]] = antes
  end
  igual(r.reinicio, nil)
  Arnes.disparar(a, "txAdmin:events:scheduledRestart", "", { secondsRemaining = 240 })
  verdad(preguntar(a).reinicio >= 238)
end)

local function llenoConCola(a)
  for i, lic in ipairs({ LIC_A, LIC_B, LIC_C }) do
    a.jugadores[70000 + i] = nil
    a.espera = a.espera or {}
    a.espera[i] = Arnes.conectar(a, 70000 + i, { license = lic })
    Arnes.avanzar(a, 1500)
  end
end

prueba("T-256: al preparar con gente en la cola se les cierra con el mensaje y al volver recuperan su sitio", function()
  local plazas = { sv_maxclients = "1", huddle_clave = CLAVE }
  local a = montar(responder(function(c)
    return { entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JU" .. e.licencia:sub(9, 12), prioridad = 0, grupos = {} } end) }
  end), plazas)
  a.dentro[1] = true
  llenoConCola(a)
  igual(Huddle.colaActual:total(), 3)
  preparar(a, true)
  Arnes.avanzar(a, 100)
  for _, d in ipairs(a.espera) do
    igual(d.hecho, true)
    verdad(d.motivo:find("se está actualizando", 1, true), "mensaje")
  end
  local nuevo = Arnes.conectar(a, 70009, { license = "license:" .. string.rep("9", 40) })
  Arnes.avanzar(a, 200)
  verdad(nuevo.motivo:find("guardamos tu sitio", 1, true), "quien llega mientras se cierra")
  Arnes.reiniciar(a, RAIZ)
  igual(a.kvp["huddle:relevo"], nil, "se borra al leerlo")
  Arnes.avanzar(a, 1500)
  Arnes.conectar(a, 70101, { license = "license:" .. string.rep("9", 40) })
  Arnes.avanzar(a, 1500)
  for i, lic in ipairs({ LIC_C, LIC_B, LIC_A }) do
    Arnes.conectar(a, 70200 + i, { license = lic })
    Arnes.avanzar(a, 1500)
  end
  igual(Huddle.colaActual:puesto(70203), 1, "LIC_A era el primero")
  igual(Huddle.colaActual:puesto(70202), 2)
  igual(Huddle.colaActual:puesto(70201), 3)
  igual(Huddle.colaActual:puesto(70101), 4, "el nuevo, detrás")
end)

prueba("T-256: a quien se le ha cerrado la conexión no se le contesta otra vez", function()
  local a = montar(responder(function(c)
    return { entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JU" .. e.f, prioridad = 0, grupos = {} } end) }
  end), { sv_maxclients = "1", huddle_clave = CLAVE })
  a.dentro[1] = true
  llenoConCola(a)
  preparar(a, true)
  Arnes.avanzar(a, 100)
  local dichos = {}
  for i, d in ipairs(a.espera) do
    igual(d.hecho, true)
    d.hecho = false
    dichos[i] = #d.avisos
  end
  a.dentro[1] = nil
  Arnes.avanzar(a, 12000)
  for i, d in ipairs(a.espera) do
    igual(d.hecho, false)
    igual(#d.avisos, dichos[i])
  end
end)

prueba("T-256: pasados 3 minutos el sitio se pierde y a los 5 el relevo entero", function()
  dofile(RAIZ .. "/nucleo/relevo.lua")
  local r = { v = 1, en = 1000, c = { LIC_A }, s = {}, z = {}, a = {}, t = {}, m = {} }
  igual(Huddle.relevo.leer(Arnes.json.encode(r), 1300).total, 1)
  igual(Huddle.relevo.leer(Arnes.json.encode(r), 1301), nil)
  igual(Huddle.relevo.leer(Arnes.json.encode(r), 999), nil, "del futuro")
  for _, malo in ipairs({ "", "{", "[]", "3", '{"v":2,"en":1000}', '{"v":1}', '{"v":1,"en":"x"}' }) do igual(Huddle.relevo.leer(malo, 1000), nil, malo) end
  local raro = Huddle.relevo.leer('{"v":1,"en":1000,"c":[1,"x",{}],"s":[1,{"f":-1}],"z":3,"a":[{"f":1,"l":"x"}],"t":["x"],"m":[{"t":"z"}]}', 1000)
  igual(raro.total, 0)
  igual(next(raro.jugadores), nil)
  igual(#raro.movimientos, 0)
  local function conAviso(campos)
    local x = { titulo = "a", texto = "b", pista = "c" }
    for k, v in pairs(campos) do x[k] = v end
    r.a = { { f = 1, l = LIC_A, i = x.i or "2000000000000001", x = { titulo = x.titulo, texto = x.texto, pista = x.pista } } }
    return #Huddle.relevo.leer(Arnes.json.encode(r), 1000).jugadores[1].avisos
  end
  igual(conAviso({}), 1)
  for _, malo in ipairs({ { titulo = 3 }, { titulo = string.rep("a", 201) }, { texto = 3 }, { texto = string.rep("a", 2001) }, { pista = 3 }, { i = "no-hex" } }) do igual(conAviso(malo), 0) end
  local a = montar(responder(function(c)
    return { entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JU" .. e.f, prioridad = 0, grupos = {} } end) }
  end), { sv_maxclients = "1", huddle_clave = CLAVE })
  a.dentro[1] = true
  llenoConCola(a)
  preparar(a, true)
  Arnes.reiniciar(a, RAIZ)
  Arnes.avanzar(a, 181000)
  Arnes.conectar(a, 70301, { license = LIC_C })
  Arnes.avanzar(a, 1500)
  Arnes.conectar(a, 70302, { license = LIC_A })
  Arnes.avanzar(a, 1500)
  igual(Huddle.colaActual:puesto(70301), 1)
end)

prueba("T-256: el cierre se quita solo si el ayudante no llega a reiniciar, y sin preparar no hay relevo", function()
  local a = montar(responder(function(c)
    return { entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JU" .. e.f, prioridad = 0, grupos = {} } end) }
  end), { huddle_clave = CLAVE, sv_maxclients = "8" })
  Arnes.avanzar(a, 1500)
  preparar(a, true)
  Arnes.avanzar(a, 15100)
  local d = Arnes.conectar(a, 70001, { license = LIC_A })
  Arnes.avanzar(a, 3000)
  igual(d.hecho, true)
  igual(d.motivo, nil, "entra")
  Arnes.unir(a, 70001, 1)
  for _, fn in ipairs(a.manejadores["onResourceStop"]) do fn("huddle") end
  igual(a.kvp["huddle:relevo"], nil)
end)

prueba("T-256: congelados, avisos sin aceptar, tiempo de sesión y quien estaba cargando pasan a la versión nueva", function()
  local a, en = conStaff()
  a.convars.onesync = "on"
  entrar(a, en, 5, { license = LIC_A })
  entrar(a, en, 6, { license = LIC_B })
  recibir(a, { t = "orden", o = ordenStaff("avisar", 5, Arnes.json.encode({ texto = "Uno", por = "Rafa" }), "2000000000000001") })
  recibir(a, { t = "orden", o = ordenStaff("avisar", 5, Arnes.json.encode({ texto = "Dos", por = "Rafa" }), "2000000000000002") })
  recibir(a, { t = "orden", o = ordenStaff("congelar", 5, "{}", "2000000000000003") })
  igual(Huddle.estado.congelados[5], true)
  Arnes.disparar(a, "huddle:aviso:entendido", 5, "2000000000000001")
  local desde = Huddle.estado.jugadores[5].desde
  verdad(desde)
  Huddle.estado.temporales[70007] = { usuario = "01JCARGANDO", licencia = LIC_C, staff = true, sabeMapa = 3 }
  Huddle.estado.enCamino[70007] = a.reloj
  Huddle.estado.movimientos = { { t = "e", u = "01JX" } }
  a.jugadores[6].ids.license = "license:" .. string.rep("6", 40)
  preparar(a, false)
  igual(Huddle.estado.cerrando, nil)
  local congeladas = #a.congelados
  Arnes.reiniciar(a, RAIZ)
  igual(Huddle.estado.congelados[5], true)
  igual(Huddle.estado.congelados[6], nil)
  igual(Huddle.estado.jugadores[5].desde, desde)
  igual(Huddle.estado.jugadores[6], nil, "otra persona con el mismo número")
  igual(#Huddle.estado.movimientos, 1)
  igual(#a.congelados, congeladas + 1)
  igual(a.congelados[#a.congelados].activo, true)
  local antes = #a.cliente
  Arnes.disparar(a, "huddle:listo", 6)
  igual(#a.cliente, antes, "nada para quien no toca")
  Arnes.disparar(a, "huddle:listo", 5)
  igual(#a.cliente, antes + 2)
  igual(a.cliente[antes + 1].nombre, "huddle:congelar")
  igual(a.cliente[antes + 1].args[1], true)
  igual(a.cliente[antes + 2].args[1], "2000000000000002")
  igual(a.cliente[antes + 2].args[3], "Dos")
  Arnes.disparar(a, "huddle:listo", 5)
  igual(#a.cliente, antes + 2, "una sola vez")
  a.jugadores[70007] = { ids = { license = LIC_C }, vivo = true, nombre = "Carga" }
  Arnes.unir(a, 70007, 7)
  igual(Huddle.estado.jugadores[7].usuario, "01JCARGANDO")
  igual(Huddle.estado.jugadores[7].staff, true)
  igual(Huddle.estado.jugadores[7].sabeMapa, 3, "lo que sabe del mapa y de las alertas")
end)

prueba("T-256: el relevo de una persona no pasa a otra que tenga su número", function()
  local a, en = conStaff()
  a.convars.onesync = "on"
  entrar(a, en, 5, { license = LIC_A })
  Arnes.avanzar(a, 3000)
  a.kvp["huddle:relevo"] = Arnes.json.encode({ v = 1, en = a.epoca, c = {}, s = { { f = 5, l = LIC_B, d = 1 } }, z = { { f = 5, l = LIC_B } }, a = {}, t = {}, m = {} })
  Arnes.reiniciar(a, RAIZ)
  igual(Huddle.estado.jugadores[5].licencia, LIC_A)
  igual(Huddle.estado.congelados[5], nil)
  verdad(Huddle.estado.jugadores[5].desde ~= 1)
end)

prueba("T-256: si el cliente no avisa, los avisos y el congelado vuelven solos a los 10 segundos", function()
  local a, en = conStaff()
  a.convars.onesync = "on"
  entrar(a, en, 5, { license = LIC_A })
  Huddle.estado.congelados[5] = true
  preparar(a, false)
  Arnes.reiniciar(a, RAIZ)
  local function veces()
    local n = 0
    for _, e in ipairs(a.cliente) do if e.nombre == "huddle:congelar" then n = n + 1 end end
    return n
  end
  igual(veces(), 0)
  Arnes.avanzar(a, 10100)
  igual(veces(), 1)
end)

prueba("T-256: el cliente se descongela al parar el recurso y avisa cuando está listo", function()
  local a = Arnes.nuevo({ servidor = function() return 0, "" end })
  Arnes.instalar(a)
  local servidor, quieto = {}, nil
  _G.TriggerServerEvent = function(n) servidor[#servidor + 1] = n end
  _G.PlayerPedId = function() return 1 end
  _G.FreezeEntityPosition = function(_, v) quieto = v end
  _G.BeginTextCommandThefeedPost = function() end
  _G.AddTextComponentSubstringPlayerName = function() end
  _G.EndTextCommandThefeedPostTicker = function() end
  _G.DisableControlAction = function() end
  dofile(RAIZ .. "/cliente.lua")
  igual(servidor[1], "huddle:listo")
  a.manejadores["huddle:congelar"][1](true, "x")
  igual(quieto, true)
  a.manejadores["onResourceStop"][1]("otro")
  igual(quieto, true)
  a.manejadores["onResourceStop"][1]("huddle")
  igual(quieto, false)
end)

prueba("T-256: Huddle avisa de una versión por el enlace y el recurso se lo pasa al ayudante", function()
  local a, en = conStaff()
  local n = 0
  AddEventHandler("huddle:actualizador:mira", function() n = n + 1 end)
  recibir(a, { t = "actualiza" })
  igual(n, 1)
end)

local ANTERIOR = os.getenv("RAIZ_ANTERIOR")

prueba("T-256: la versión nueva lee lo que dejó la anterior y la anterior arranca con lo que deja la nueva" .. (ANTERIOR and "" or " (formato)"), function()
  local function datosDe(raiz)
    local a = Arnes.nuevo({ servidor = responder(function(c)
      return { entradas = entradaDe(c, function(e) return { f = e.f, t = "dentro", usuario = "01JUSUARIO0001", staff = true, prioridad = 1, grupos = { "hg_ems" } } end) }
    end), convars = { huddle_clave = CLAVE, sv_maxclients = "8" } })
    Arnes.instalar(a)
    Huddle = nil
    Arnes.cargar(a, raiz)
    local d = Arnes.conectar(a, 70001, { license = LIC_A })
    Arnes.avanzar(a, 3000)
    verdad(d.hecho)
    Arnes.unir(a, 70001, 1)
    Huddle.estado.congelados[1] = true
    return a
  end
  local a = datosDe(ANTERIOR or RAIZ)
  Arnes.reiniciar(a, RAIZ)
  igual(Huddle.estado.jugadores[1].usuario, "01JUSUARIO0001")
  igual(Huddle.estado.jugadores[1].staff, true)
  Arnes.avanzar(a, 3000)
  igual(preguntar(a).vivo, true)
  local b = datosDe(RAIZ)
  preparar(b, false)
  Arnes.reiniciar(b, ANTERIOR or RAIZ)
  Arnes.avanzar(b, 12000)
  igual(Huddle.estado.jugadores[1].usuario, "01JUSUARIO0001")
  local d = Arnes.conectar(b, 70002, { license = LIC_B })
  Arnes.avanzar(b, 3000)
  igual(d.hecho, true)
  igual(d.motivo, nil)
end)

local function alertasDe(r, extra)
  local t = { t = "alertas", v = 3, o = 0, z = { { 0, 0, 100, 100 }, { 1000, 0, 100, 100 } }, r = r }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

local function pt(f, x, y, mas)
  local p = { f = f, x = x, y = y, z = 30, vel = 0, tipo = 0, inst = 0 }
  for k, v in pairs(mas or {}) do p[k] = v end
  return p
end

prueba("alertas: «más de N» salta una vez al pasar el tope y otra solo si baja y vuelve a subir, una por minuto y zona", function()
  local a = Huddle.alertas.nueva(alertasDe({ { z = 1, t = "gente", n = 2 } }))
  local tres = { pt(1, 5, 5), pt(2, 6, 6), pt(3, 100, 100), pt(4, 101, 5) }
  igual(#Huddle.alertas.evaluar(a, { tres[1], tres[2] }, 0, 0), 0, "2 no son más de 2")
  local r = Huddle.alertas.evaluar(a, tres, 2000, 0)
  igual(#r, 1)
  igual(r[1].v, 3)
  igual(r[1].r, 1)
  igual(r[1].n, 3)
  igual(table.concat(r[1].j, ","), "1,2,3")
  for i = 2, 60 do igual(#Huddle.alertas.evaluar(a, tres, i * 2000, 0), 0, "sigue igual") end
  Huddle.alertas.evaluar(a, {}, 122000, 0)
  igual(#Huddle.alertas.evaluar(a, tres, 124000, 0), 1, "volvió a subir")
  Huddle.alertas.evaluar(a, {}, 126000, 0)
  igual(#Huddle.alertas.evaluar(a, tres, 128000, 0), 0, "menos de un minuto")
  igual(#Huddle.alertas.evaluar(a, tres, 184000, 0), 1, "sigue pasando al cumplirse el minuto")
end)

prueba("alertas: no cuentan otra instancia, sin posición ni el interior hondo", function()
  local a = Huddle.alertas.nueva(alertasDe({ { z = 1, t = "gente", n = 1 } }))
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(2, 5, 5, { inst = 3 }), pt(3, 5, 5, { sin = true }), pt(4, 5, 5, { z = -61 }) }, 0, 0), 0)
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(4, 5, 5, { z = -60 }) }, 2000, 0), 1)
end)

prueba("alertas: «entra alguien» no salta con quien ya estaba, junta a los del mismo minuto y respeta el horario", function()
  local a = Huddle.alertas.nueva(alertasDe({ { z = 1, t = "entra", de = 1320, a = 360 } }, { o = 60 }))
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(2, 500, 5) }, 0, 1300), 0, "ya estaba")
  local r = Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(2, 5, 5) }, 2000, 1300)
  igual(table.concat(r[1].j, ","), "2")
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(2, 5, 5), pt(3, 5, 5) }, 4000, 1300), 0)
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(2, 5, 5), pt(4, 5, 5) }, 6000, 1300), 0)
  r = Huddle.alertas.evaluar(a, { pt(1, 5, 5) }, 62000, 1300)
  igual(table.concat(r[1].j, ","), "3,4", "los dos del minuto")
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(9, 5, 5) }, 200000, 300), 0, "a las 6:00 locales ya no")
  verdad(Huddle.alertas.enHora(1320, 360, 1320) and Huddle.alertas.enHora(1320, 360, 359) and not Huddle.alertas.enHora(1320, 360, 360) and not Huddle.alertas.enHora(1320, 360, 1319))
  verdad(Huddle.alertas.enHora(60, 120, 60) and not Huddle.alertas.enHora(60, 120, 120) and Huddle.alertas.enHora(nil, nil, 5))
end)

prueba("alertas: velocidad y aire, 10 jugadores como mucho y una regla no tapa a la otra", function()
  local a = Huddle.alertas.nueva(alertasDe({ { z = 1, t = "vel", n = 120 }, { z = 1, t = "aire" }, { z = 2, t = "aire" } }))
  local gente = {}
  for i = 1, 14 do gente[i] = pt(i, 5, 5, { vel = 61, tipo = 1 }) end
  gente[15] = pt(15, 5, 5, { vel = 60, tipo = 1 })
  gente[16] = pt(16, 5, 5, { vel = 90, tipo = 0 })
  gente[17] = pt(17, 5, 5, { vel = 20, tipo = 3 })
  gente[18] = pt(18, 5, 5, { vel = 4, tipo = 3 })
  gente[19] = pt(19, 1050, 5, { vel = 20, tipo = 3 })
  local r = Huddle.alertas.evaluar(a, gente, 0, 0)
  igual(#r, 2, "una por zona")
  igual(r[1].r, 1)
  igual(r[1].n, 14)
  igual(#r[1].j, 10)
  igual(r[2].r, 3)
  r = Huddle.alertas.evaluar(a, gente, 60000, 0)
  igual(#r, 1)
  igual(r[1].r, 2, "la segunda, al minuto")
  igual(table.concat(r[1].j, ","), "17")
  igual(#Huddle.alertas.evaluar(a, gente, 120000, 0), 0)
end)

prueba("alertas: una configuración rota o vacía no arranca nada", function()
  igual(Huddle.alertas.nueva({ v = 1 }), nil)
  igual(Huddle.alertas.nueva({ v = 1, z = {}, r = {} }), nil)
  igual(Huddle.alertas.nueva({ v = 1, z = { { 0, 0, 1, 1 } }, r = { { z = 2, t = "aire" }, { z = 1, t = "otra" }, { z = 1, t = "gente" }, "x" } }), nil)
  local a = Huddle.alertas.nueva(alertasDe({ { z = 1, t = "aire" }, { z = 9, t = "aire" }, { z = 1, t = "vel", n = 50 } }))
  igual(#a.zonas[1].reglas, 2)
  igual(a.zonas[1].reglas[2].i, 3, "conserva el número de la regla")
end)

prueba("alertas: apagadas de serie; hacen falta la convar y las reglas de Huddle, y sin las dos no se lee a nadie", function()
  local a, en = conMapa({ { x = 5, y = 5 } })
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 1200)
  igual(deTipo(en, "mapae")[1].al, false)
  recibir(a, alertasDe({ { z = 1, t = "gente", n = 1 } }))
  Arnes.avanzar(a, 20000)
  igual(a.lecturas or 0, 0, "sin la convar no se lee")
  a.convars.huddle_mapa_alertas = "1"
  Arnes.avanzar(a, 5000)
  igual(deTipo(en, "mapae")[2].al, true, "la convar se nota sin reiniciar")
  verdad((a.lecturas or 0) > 0)
  igual(#deTipo(en, "alerta"), 0, "una persona no es más de una")
  igual(#en.tramas, 0, "vigilar no manda posiciones")
  local b, en2 = conMapa({ { x = 5, y = 5 } }, { huddle_mapa_alertas = "1" })
  recibir(b, MAPA_SI)
  Arnes.avanzar(b, 20000)
  igual(b.lecturas or 0, 0, "sin reglas no se lee")
  igual(#en2.tramas, 0)
end)

prueba("alertas: sale la alerta con nombre y número, sin coordenadas, y se apagan al quitar las reglas, el permiso o la convar", function()
  local a, en = conMapa({ { x = 5, y = 5 }, { x = 6, y = 6 }, { x = 5000, y = 6 } }, { huddle_mapa_alertas = "1" })
  recibir(a, MAPA_SI)
  recibir(a, alertasDe({ { z = 1, t = "gente", n = 1 } }))
  Arnes.avanzar(a, 5000)
  local m = deTipo(en, "alerta")
  igual(#m, 1)
  igual(m[1].v, 3)
  igual(m[1].r, 1)
  igual(m[1].n, 2)
  igual(#m[1].j, 2)
  igual(m[1].j[1][1], 1)
  igual(m[1].j[1][2], "Jugador1")
  igual(#m[1].j[1], 2, "solo número y nombre")
  for _, k in ipairs({ "x", "y", "z", "p", "id" }) do igual(m[1][k], nil) end
  igual(#en.tramas, 0)
  local function quieto(que)
    local n = a.lecturas
    Arnes.avanzar(a, 10000)
    igual(a.lecturas, n, que)
  end
  recibir(a, { t = "alertas", v = 4 })
  Arnes.avanzar(a, 1200)
  quieto("sin reglas")
  recibir(a, alertasDe({ { z = 1, t = "gente", n = 1 } }))
  Arnes.avanzar(a, 5000)
  igual(#deTipo(en, "alerta"), 2)
  a.convars.huddle_mapa_alertas = "0"
  Arnes.avanzar(a, 1200)
  quieto("sin la convar")
  a.convars.huddle_mapa_alertas = "1"
  Arnes.avanzar(a, 5000)
  recibir(a, { t = "permisos", panel = true, ordenes = true, mapa = false, nombre = "Bahía Cobalto" })
  Arnes.avanzar(a, 1200)
  quieto("sin permiso")
  recibir(a, alertasDe({ { z = 1, t = "gente", n = 1 } }))
  Arnes.avanzar(a, 1200)
  quieto("unas reglas sin permiso no valen")
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 1200)
  quieto("hay que volver a mandar las reglas")
end)

prueba("alertas: con alguien mirando se aprovecha la misma lectura, y si el tick va mal también descansan", function()
  local gente = {}
  for i = 1, 200 do gente[i] = { x = i * 40, y = -i } end
  local a, en = conMapa(gente, { huddle_mapa_alertas = "1" })
  recibir(a, MAPA_SI)
  recibir(a, { t = "mapa", n = 0, cada = 2000, sc = 1000 })
  Arnes.avanzar(a, 20000)
  local solo, tramas = a.lecturas, #en.tramas
  recibir(a, alertasDe({ { z = 1, t = "gente", n = 1 } }))
  Arnes.avanzar(a, 20000)
  verdad(a.lecturas - solo <= solo + 200, "ni una lectura de más: " .. a.lecturas - solo .. " frente a " .. solo)
  verdad(math.abs(#en.tramas - 2 * tramas) <= 1)
  recibir(a, { t = "mapa", n = 0, cada = 0, sc = 0 })
  Arnes.avanzar(a, 3000)
  local mal, racha = 0, 0
  for _ = 1, 200 do
    local antes = a.lecturas
    Arnes.paso(a, 300)
    racha = a.lecturas == antes and racha + 1 or 0
    mal = math.max(mal, racha)
  end
  verdad(mal >= 60, "descansa 30 s: " .. mal)
  igual(#deTipo(en, "mapap"), 0, "sin nadie mirando no se dice")
end)

local function multitud(cuantos, k, todos)
  local puntos = {}
  for i = 1, cuantos do puntos[i] = pt(i, todos and 5 or (i * 37 + k * 91) % 8000, todos and 5 or (i * 53 + k * 17) % 4000, { vel = (i * 7 + k) % 100, tipo = i % 5 }) end
  return puntos
end

local function muchasReglas(juntas)
  local z, r = {}, {}
  for i = 1, 16 do
    z[i] = juntas and { i, 0, 7999, 4000 } or { (i - 1) * 500, 0, 499, 4000 }
    r[i] = ({ { z = i, t = "gente", n = 5 }, { z = i, t = "entra", de = 60, a = 1200 }, { z = i, t = "vel", n = 100 }, { z = i, t = "aire" } })[i % 4 + 1]
  end
  return { v = 1, o = 0, z = z, r = r }
end

prueba("T-259: repartida en trozos de cualquier tamaño, la evaluación da lo mismo que de una vez", function()
  for _, trabajo in ipairs({ 1, 7, 333 }) do
    local junta, trozos = Huddle.alertas.nueva(muchasReglas(false)), Huddle.alertas.nueva(muchasReglas(false))
    for k = 1, 40 do
      local puntos = multitud(120, k * 3)
      local esperado, r = Huddle.alertas.evaluar(junta, puntos, k * 21000, k * 40), {}
      local e, hecho, vueltas = Huddle.alertas.empezar(trozos, puntos, k * 21000, k * 40), false, 0
      while not hecho do
        local x
        x, hecho = Huddle.alertas.seguir(e, trabajo)
        if x then r[#r + 1] = x end
        vueltas = vueltas + 1
        verdad(vueltas < 100000, "no acaba")
      end
      igual(Arnes.json.encode(r), Arnes.json.encode(esperado), trabajo .. "/" .. k)
    end
  end
end)

prueba("T-259: de más de 10 personas salen las 10 de número más bajo, en orden, y la cuenta entera", function()
  local a = Huddle.alertas.nueva(alertasDe({ { z = 1, t = "gente", n = 1 } }))
  local puntos = {}
  for i = 1, 37 do puntos[i] = pt((i * 23) % 97 + 1, 5, 5) end
  local todos = {}
  for i, p in ipairs(puntos) do todos[i] = p.f end
  table.sort(todos)
  local r = Huddle.alertas.evaluar(a, puntos, 0, 0)
  igual(r[1].n, 37)
  igual(table.concat(r[1].j, ","), table.concat(todos, ",", 1, 10))
end)

prueba("T-259: volver a recibir la configuración no repite una alerta que ya saltó, aunque cambien otras reglas o el número de la suya", function()
  local dentro = { pt(1, 5, 5), pt(2, 6, 6), pt(3, 1050, 5, { vel = 20, tipo = 3 }) }
  local reglas = { { z = 1, t = "gente", n = 1 }, { z = 1, t = "entra" }, { z = 2, t = "aire" } }
  local a = Huddle.alertas.nueva(alertasDe(reglas))
  igual(#Huddle.alertas.evaluar(a, dentro, 0, 0), 2)
  for i = 1, 5 do
    a = Huddle.alertas.nueva(alertasDe(reglas, { v = 3 + i }), a)
    igual(#Huddle.alertas.evaluar(a, dentro, i * 70000, 0), 0, "igual " .. i)
  end
  a = Huddle.alertas.nueva(alertasDe({ { z = 2, t = "vel", n = 300 }, { z = 2, t = "aire" }, { z = 1, t = "gente", n = 1 }, { z = 1, t = "entra" } }, { v = 9 }), a)
  igual(#Huddle.alertas.evaluar(a, dentro, 420000, 0), 0, "con otra regla delante")
  dentro[4] = pt(4, 7, 7)
  local r = Huddle.alertas.evaluar(a, dentro, 422000, 0)
  igual(#r, 1, "quien entra de nuevo sí avisa")
  igual(r[1].r, 4)
  igual(table.concat(r[1].j, ","), "4")
  a = Huddle.alertas.nueva(alertasDe({ { z = 1, t = "gente", n = 2 } }, { v = 10 }), a)
  igual(#Huddle.alertas.evaluar(a, dentro, 490000, 0), 1, "una regla distinta es otra regla")
  a = Huddle.alertas.nueva(alertasDe({ { z = 1, t = "gente", n = 2 } }, { v = 11, z = { { 0, 0, 101, 100 } } }), a)
  igual(#Huddle.alertas.evaluar(a, dentro, 560000, 0), 1, "una zona movida es otra zona")
end)

prueba("T-259: el minuto por zona y lo que estaba pendiente siguen al reenviar la configuración", function()
  local reglas = { { z = 1, t = "entra" } }
  local a = Huddle.alertas.nueva(alertasDe(reglas))
  Huddle.alertas.evaluar(a, {}, 0, 0)
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5) }, 2000, 0), 1)
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(2, 5, 5) }, 4000, 0), 0, "dentro del minuto espera")
  a = Huddle.alertas.nueva(alertasDe(reglas, { v = 4 }), a)
  igual(#Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(2, 5, 5) }, 6000, 0), 0)
  local r = Huddle.alertas.evaluar(a, { pt(1, 5, 5), pt(2, 5, 5) }, 62000, 0)
  igual(table.concat(r[1].j, ","), "2")
  igual(r[1].v, 4)
end)

prueba("T-259: dos zonas con el mismo sitio no se cambian lo que ya saltó al reenviar la configuración", function()
  local rect = { 0, 0, 10, 10 }
  local t = { v = 1, o = 0, z = { rect, rect, rect }, r = { { z = 1, t = "gente", n = 50 }, { z = 2, t = "gente", n = 1 }, { z = 3, t = "gente", n = 60 } } }
  local g = { pt(1, 5, 5), pt(2, 5, 5), pt(3, 5, 5) }
  local a = Huddle.alertas.nueva(t)
  igual(#Huddle.alertas.evaluar(a, g, 0, 0), 1)
  for i = 1, 5 do
    a = Huddle.alertas.nueva(t, a)
    igual(#Huddle.alertas.evaluar(a, g, i * 70000, 0), 0, "reenvío " .. i)
  end
end)

prueba("T-259: tras un corte del enlace no se repite la alerta; al apagarlas y encenderlas se empieza de cero", function()
  local a, en = conMapa({ { x = 5, y = 5 }, { x = 6, y = 6 } }, { huddle_mapa_alertas = "1" })
  local reglas = alertasDe({ { z = 1, t = "gente", n = 1 } })
  recibir(a, MAPA_SI)
  recibir(a, reglas)
  Arnes.avanzar(a, 5000)
  igual(#deTipo(en, "alerta"), 1)
  recibir(a, reglas)
  Arnes.avanzar(a, 70000)
  igual(#deTipo(en, "alerta"), 1, "reenviada")
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado")
  Huddle.estado.enlace.listo = false
  Arnes.avanzar(a, 5000)
  Huddle.estado.enlace.listo = true
  recibir(a, MAPA_SI)
  recibir(a, reglas)
  Arnes.avanzar(a, 70000)
  igual(#deTipo(en, "alerta"), 1, "tras el corte")
  recibir(a, { t = "alertas", v = 4 })
  recibir(a, reglas)
  Arnes.avanzar(a, 5000)
  igual(#deTipo(en, "alerta"), 2, "apagadas y encendidas")
end)

prueba("FS-29: con 2048 jugadores y 16 zonas la evaluación se reparte y cada vuelta cuesta menos de 1 ms", function()
  local function medir(x)
    local a = Huddle.alertas.nueva(muchasReglas(x[2]))
    local tiempos, evaluaciones, maximas = {}, 40, 0
    for k = 1, evaluaciones do
      local puntos = multitud(x[1], k)
      local e, hecho, vueltas = Huddle.alertas.empezar(a, puntos, k * 5000, k * 40), false, 0
      collectgarbage()
      while not hecho do
        local t = os.clock()
        local _, h = Huddle.alertas.seguir(e, Huddle.alertas.TRABAJO)
        tiempos[#tiempos + 1] = (os.clock() - t) * 1000
        hecho, vueltas = h, vueltas + 1
      end
      maximas = math.max(maximas, vueltas)
    end
    table.sort(tiempos)
    local total = 0
    for _, t in ipairs(tiempos) do total = total + t end
    local p99 = tiempos[math.ceil(#tiempos * 0.99)]
    io.stdout:write(string.format("      %d jugadores%s: %.3f ms de media por vuelta, %.3f el 99 %%, %.3f la peor; %d vueltas como mucho y %.3f ms por evaluación\n", x[1], x[2] and " todos en las 16 zonas a la vez" or "", total / #tiempos, p99, tiempos[#tiempos], maximas, total / evaluaciones))
    verdad(maximas <= (x[2] and 130 or 40), "demasiadas vueltas: " .. maximas)
    return p99
  end
  for _, x in ipairs({ { 200, false }, { 2048, false }, { 2048, true } }) do
    local mejor = medir(x)
    for _ = 1, 4 do
      if mejor >= 1 then mejor = math.min(mejor, medir(x)) end
    end
    verdad(mejor < 1, "vuelta demasiado lenta en cinco medidas: " .. mejor)
  end
end)

prueba("FS-29: mientras se evalúa se cede el paso en cada vuelta y no se pierde ni la lectura ni la alerta", function()
  local gente = {}
  for i = 1, 1500 do gente[i] = { x = 5, y = 5 } end
  local a, en = conMapa(gente, { huddle_mapa_alertas = "1" })
  recibir(a, MAPA_SI)
  local m, trozos, seguir = Huddle.mapa.actual, 0, Huddle.alertas.seguir
  Huddle.alertas.seguir = function(e, trabajo)
    trozos = trozos + 1
    igual(trabajo, Huddle.alertas.TRABAJO)
    return seguir(e, trabajo)
  end
  recibir(a, alertasDe({ { z = 1, t = "gente", n = 1000 }, { z = 1, t = "vel", n = 50 }, { z = 1, t = "aire" }, { z = 1, t = "entra" } }))
  Arnes.avanzar(a, 5000)
  Huddle.alertas.seguir = seguir
  verdad(trozos >= 4, "repartida: " .. trozos)
  igual(m.evaluar, nil)
  igual(#deTipo(en, "alerta"), 1)
  igual(deTipo(en, "alerta")[1].n, 1500)
end)

prueba("aviso de las alertas: al entrar lo dice solo con las dos convars, y a quien ya estaba dentro le sale una vez", function()
  local a, en = conStaff()
  a.convars.onesync = "on"
  a.convars.huddle_mapa_alertas = "1"
  local d = entrar(a, en, 5, { license = LIC_A })
  verdad(not Arnes.json.encode(d.tarjetas[1]):find("alerta", 1, true), "sin el mapa no hay alertas")
  a.convars.huddle_mapa_alertas = "0"
  a.convars.huddle_mapa = "1"
  recibir(a, MAPA_SI)
  Arnes.avanzar(a, 3000)
  igual(#avisosDe(a, 5), 1, "el del mapa")
  a.convars.huddle_mapa_alertas = "1"
  Arnes.avanzar(a, 3000)
  local v = avisosDe(a, 5)
  igual(#v, 2, "y el de las alertas")
  verdad(v[2][3]:find("alerta guarda tu nombre 7 días (8 como mucho)", 1, true), v[2][3])
  verdad(v[2][3]:find("ve tu posición", 1, true))
  verdad(#v[2][3] <= 99, "cabe en una línea del juego: " .. #v[2][3])
  Arnes.avanzar(a, 5000)
  igual(#avisosDe(a, 5), 2)
  local d2 = entrar(a, en, 6, { license = LIC_B })
  verdad(Arnes.json.encode(d2.tarjetas[1]):find("si salta una alerta, guardamos 7 días (8 como mucho) tu nombre y tu número, la zona y el motivo", 1, true), "al entrar")
  Arnes.avanzar(a, 3000)
  igual(#avisosDe(a, 6), 0, "ya lo sabe")
end)

prueba("aviso de las alertas en inglés: cabe en una línea del juego y dice lo mismo", function()
  Arnes.nuevo({})
  local T = Huddle.textos("en")
  verdad(#T("aviso_alertas_dentro") <= 99, #T("aviso_alertas_dentro"))
  verdad(T("aviso_alertas"):find("for 7 days (8 at most)", 1, true) and T("aviso_alertas_dentro"):find("8 at most", 1, true))
end)

local RECURSOS = { t = "permisos", panel = true, ordenes = true, sanciones = false, consola = true, nombre = "Bahía Cobalto" }
local LETRAS = "abcdefghijklmnopqrstuvwxyz"

local function servidorDeRecursos()
  return {
    huddle = { estado = "started", version = "1.11.0", author = "Huddle Gamers", description = "Conecta el servidor con tu comunidad" },
    huddle_actualizador = { estado = "started" },
    monitor = { estado = "started", version = "8.0.1", author = "Cfx.re", description = "txAdmin" },
    chat = { estado = "started" },
    _cfx_internal = { estado = "started" },
    oxmysql = { estado = "started", version = "2.11.2", author = "Overextended", description = "Base de datos", provide = "mysql-async" },
    es_extended = { estado = "started", dependency = { "/server:5181", "oxmysql" } },
    ox_lib = { estado = "started" },
    cobalto_base = { estado = "started" },
    cobalto_tiendas = { estado = "started", version = "1.4.0", author = "Equipo Cobalto", description = "Tiendas y precios", dependency = "cobalto_base" },
    cobalto_caja = { estado = "started", dependency = { "cobalto_tiendas" } },
    cobalto_eventos = { estado = "stopped", version = "0.3.1" },
    ["nombre raro;"] = { estado = "started" }
  }
end

local function conRecursos(convars)
  local a, en = conStaff()
  a.recursos = servidorDeRecursos()
  a.recursos.es_extended.dependency = { "/server:5181", "mysql-async" }
  a.convars.huddle_consola = "1"
  a.convars.huddle_consola_protegidos = "ES_extended"
  for k, v in pairs(convars or {}) do a.convars[k] = v or nil end
  recibir(a, RECURSOS)
  a.siguiente = 0
  return a, en
end

local function mandar(a, en, tipo, d, ms)
  a.siguiente = a.siguiente + 1
  local id = string.format("%016x", 0xabc000 + a.siguiente)
  local ahora = (a.epoca + a.reloj // 1000) * 1000
  local o = { id = id, tipo = tipo, d = Arnes.json.encode(d or { por = "Rafa" }), e = ahora, c = ahora + 30000 }
  if o.d == "[]" then o.d = "{}" end
  o.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", o))
  recibir(a, { t = "orden", o = o })
  Arnes.avanzar(a, ms or 12000)
  for _, m in ipairs(deTipo(en, "resultado")) do
    if m.id == id then return m.estado, m.detalle, id end
  end
  return nil, nil, id
end

local function abrirRecursos(convars)
  local a, en = conRecursos(convars)
  recibir(a, { t = "recmira" })
  igual((mandar(a, en, "recursos")), "hecho")
  return a, en
end

local function listados(en, id)
  local r = {}
  for _, m in ipairs(deTipo(en, "recs")) do
    if not id or m.id == id then for _, x in ipairs(m.r or {}) do r[x[1]] = x end end
  end
  return r
end

prueba("FX10: sin nadie en Recursos no sale ni un mensaje, ni con cambios en el servidor", function()
  local a, en = conRecursos()
  Arnes.avanzar(a, 30000)
  a.recursos.ox_lib.estado = "stopped"
  Arnes.avanzar(a, 60000)
  igual(#deTipo(en, "consola") + #deTipo(en, "recs") + #deTipo(en, "recd"), 0)
end)

prueba("FX10: un recurso borrado sale de la lista aunque se mande otra orden antes del repaso", function()
  local a, en = abrirRecursos()
  verdad(listados(en).ox_lib ~= nil)
  local otro = nil
  for n, x in pairs(listados(en)) do
    if x[3] == 0 and n ~= "ox_lib" and a.recursos[n].estado == "started" then otro = n end
  end
  verdad(otro ~= nil)
  a.recursos.ox_lib = nil
  local estado, detalle = mandar(a, en, "arrancar", { r = otro })
  igual(estado .. " " .. tostring(detalle), "rechazada ya_marcha")
  Arnes.avanzar(a, 12000)
  local quitados = {}
  for _, m in ipairs(deTipo(en, "recd")) do for _, n in ipairs(m.x or {}) do quitados[#quitados + 1] = n end end
  igual(table.concat(quitados, ","), "ox_lib", "una vez y solo ese")
end)

prueba("FX10: con la pestaña abierta dice qué llaves faltan, lo repite si cambian y calla al cerrarla", function()
  local a, en = conRecursos({ huddle_consola = "0" })
  a.faltanAces = { ["command.stop"] = true, ["command.refresh"] = true }
  recibir(a, { t = "recmira" })
  local v = deTipo(en, "consola")
  igual(#v, 1)
  igual(v[1].on, false)
  igual(table.concat(v[1].f, ","), "stop,refresh")
  igual(v[1].act, false)
  Arnes.avanzar(a, 20000)
  igual(#deTipo(en, "consola"), 1, "sin cambios no repite")
  a.convars.huddle_consola = "1"
  a.faltanAces = nil
  Arnes.avanzar(a, 7000)
  v = deTipo(en, "consola")
  igual(#v, 2)
  igual(v[2].on, true)
  igual(v[2].f, nil)
  recibir(a, { t = "recdeja" })
  a.convars.huddle_consola = "0"
  Arnes.avanzar(a, 20000)
  igual(#deTipo(en, "consola"), 2)
end)

prueba("FX10: la lista trae estado, versión, autor, descripción y candados, sin el recurso interno", function()
  local a, en = abrirRecursos()
  local x = listados(en)
  igual(x._cfx_internal, nil)
  igual(table.concat(x.cobalto_tiendas, "|"), "cobalto_tiendas|1|0||cobalto_caja|1|1.4.0|Equipo Cobalto|Tiendas y precios")
  igual(x.cobalto_eventos[2], 0)
  for _, n in ipairs({ "huddle", "huddle_actualizador", "monitor", "chat" }) do igual(x[n][3], 1, n) end
  igual(x.es_extended[3], 2, "de server.cfg, sin mirar mayúsculas")
  igual(x.oxmysql[3], 3, "lo necesita uno protegido, por su otro nombre")
  igual(x.oxmysql[4], "es_extended")
  igual(x["nombre raro;"][3], 4)
  igual(x.cobalto_base[5], "cobalto_tiendas,cobalto_caja")
end)

prueba("FX10: con 300 recursos salen 4 mensajes de menos de 64 KB y se cede el paso", function()
  local a, en = conRecursos()
  for i = 1, 300 do a.recursos["recurso_" .. i] = { estado = "started", version = "1.0.0", author = string.rep("ñ", 60), description = string.rep("ñ", 300) } end
  recibir(a, { t = "recmira" })
  local estado, _, id = mandar(a, en, "recursos")
  igual(estado, "hecho")
  local m = deTipo(en, "recs")
  igual(#m, 4)
  igual(m[1].de, 4)
  igual(m[1].tot, 312)
  for _, x in ipairs(m) do
    igual(x.id, id)
    verdad(#Arnes.json.encode(x) < 65536, "pesa " .. #Arnes.json.encode(x))
  end
  local tarda = os.clock()
  for _ = 1, 20 do Arnes.avanzar(a, 5000) end
  io.write(string.format("      312 recursos: %.2f ms por repaso\n", (os.clock() - tarda) * 1000 / 20))
  igual(#deTipo(en, "recd"), 0, "sin cambios no manda nada")
end)

prueba("FX10: arrancar, parar y reiniciar dicen lo que ha pasado, con los que dependen de él", function()
  local a, en = abrirRecursos()
  local e, d = mandar(a, en, "arrancar", { r = "cobalto_eventos", por = "Rafa" })
  igual(e, "hecho") igual(d, "marcha")
  e, d = mandar(a, en, "arrancar", { r = "cobalto_eventos" })
  igual(e, "rechazada") igual(d, "ya_marcha")
  a.movidos = {}
  e, d = mandar(a, en, "reiniciar", { r = "cobalto_base", por = "Rafa" })
  igual(e, "hecho") igual(d, "marcha:cobalto_tiendas,cobalto_caja")
  igual(a.recursos.cobalto_caja.estado, "started", "vuelven los que dependen")
  igual(#a.movidos, 6)
  e, d = mandar(a, en, "parar", { r = "cobalto_base", por = "Rafa" })
  igual(e, "hecho") igual(d, "parado:cobalto_tiendas,cobalto_caja")
  local cambios = deTipo(en, "recd")
  local ultimo = cambios[#cambios].r
  igual(#ultimo, 3)
  igual(ultimo[1][1], "cobalto_base") igual(ultimo[1][2], 0)
  e, d = mandar(a, en, "parar", { r = "cobalto_base" })
  igual(d, "ya_parado")
  local linea = false
  for _, l in ipairs(a.impresos) do if l == "[huddle] Rafa · parar recurso · cobalto_base" then linea = true end end
  verdad(linea, "línea en la consola")
  igual(#a.ordenes, 0, "nada pasa por la consola")
end)

prueba("FX10: no arranca, no para, no vuelve o vuelve sin los demás: nunca un hecho sin comprobar", function()
  local a, en = abrirRecursos()
  a.recursos.cobalto_eventos.noArranca = true
  local e, d = mandar(a, en, "arrancar", { r = "cobalto_eventos" })
  igual(e, "fallo") igual(d, "no_arranca")
  a.recursos.ox_lib.noPara = true
  e, d = mandar(a, en, "parar", { r = "ox_lib" })
  igual(e, "fallo") igual(d, "no_para")
  a.recursos.cobalto_caja.noArranca = true
  e, d = mandar(a, en, "reiniciar", { r = "cobalto_tiendas" })
  igual(e, "fallo") igual(d, "sin_dependientes:cobalto_caja")
  a.recursos.cobalto_tiendas.noArranca = true
  e, d = mandar(a, en, "reiniciar", { r = "cobalto_tiendas" })
  igual(e, "fallo") igual(d, "no_vuelve")
  a.recursos.cobalto_eventos = { estado = "stopped", construye = true }
  e, d = mandar(a, en, "arrancar", { r = "cobalto_eventos" })
  igual(e, "hecho") igual(d, "arrancando")
end)

prueba("FX10: un recurso que arranca y se para enseguida no sale como arrancado", function()
  local a, en = abrirRecursos()
  local antes = _G.StartResource
  _G.StartResource = function(n)
    local r = antes(n)
    CreateThread(function()
      Wait(300)
      a.recursos[n].estado = "stopped"
    end)
    return r
  end
  local e, d = mandar(a, en, "arrancar", { r = "cobalto_eventos" })
  igual(e, "fallo") igual(d, "no_arranca")
end)

prueba("FX10: al parar nombra solo los que han caído de verdad, y dice aparte los que no estaban avisados", function()
  local a, en = abrirRecursos()
  a.recursos.cobalto_caja.noPara = true
  local e, d = mandar(a, en, "parar", { r = "cobalto_base" })
  igual(e, "hecho") igual(d, "parado:cobalto_tiendas", "la caja sigue en marcha")
  igual(a.recursos.cobalto_caja.estado, "started")
  a, en = abrirRecursos()
  a.recursos.cobalto_tiendas.noPara = true
  e, d = mandar(a, en, "parar", { r = "cobalto_base" })
  igual(e, "hecho") igual(d, "parado", "no ha caído ninguno")
  a, en = abrirRecursos()
  local antes = _G.StopResource
  _G.StopResource = function(n)
    local r = antes(n)
    a.recursos.ox_lib.estado = "stopped"
    CreateThread(function()
      Wait(50)
      a.recursos["nombre raro;"].estado = "stopped"
    end)
    return r
  end
  e, d = mandar(a, en, "parar", { r = "cobalto_tiendas" })
  igual(e, "hecho") igual(d, "parado:cobalto_caja;nombre_raro_,ox_lib")
end)

prueba("FX10: al reiniciar levanta también los que han caído sin avisar, y no nombra a los que no se han movido", function()
  local a, en = abrirRecursos()
  a.recursos.cobalto_caja.noPara = true
  local antes = _G.StopResource
  _G.StopResource = function(n)
    local r = antes(n)
    a.recursos.ox_lib.estado = "stopped"
    return r
  end
  local e, d = mandar(a, en, "reiniciar", { r = "cobalto_base" })
  igual(e, "hecho") igual(d, "marcha:cobalto_tiendas;ox_lib")
  igual(a.recursos.ox_lib.estado, "started")
  a.recursos.ox_lib.noArranca = true
  e, d = mandar(a, en, "reiniciar", { r = "cobalto_base" })
  igual(e, "fallo") igual(d, "sin_dependientes:ox_lib")
end)

prueba("FX10: si se vuelve a poner en marcha enseguida, no dice que se ha parado; y los nombres largos caben", function()
  local a, en = abrirRecursos()
  local antes = _G.StopResource
  _G.StopResource = function(n)
    local r = antes(n)
    CreateThread(function()
      Wait(50)
      a.recursos[n].estado = "started"
    end)
    return r
  end
  local e, d = mandar(a, en, "parar", { r = "ox_lib" })
  igual(e, "fallo") igual(d, "no_para")
  _G.StopResource = antes
  a, en = conRecursos()
  local largos = {}
  for i = 1, 6 do
    largos[i] = string.rep("n", 62) .. "_" .. i
    a.recursos[largos[i]] = { estado = "started", dependency = i <= 3 and "ox_lib" or nil }
  end
  recibir(a, { t = "recmira" })
  mandar(a, en, "recursos")
  antes = _G.StopResource
  _G.StopResource = function(n)
    for i = 4, 6 do a.recursos[largos[i]].estado = "stopped" end
    return antes(n)
  end
  e, d = mandar(a, en, "parar", { r = "ox_lib" })
  igual(e, "hecho")
  igual(d, "parado:" .. largos[1] .. ";" .. largos[4] .. ";2;2", "y dice cuántos no caben")
  verdad(#d <= 200, #d)
end)

prueba("PS-07: un nombre de huddle_consola_protegidos vale también si otro recurso lo ofrece con provide", function()
  local a, en = abrirRecursos({ huddle_consola_protegidos = "MySQL-Async" })
  igual(listados(en).oxmysql[3], 2, "candado de server.cfg")
  igual(listados(en).es_extended[3], 0, "el que depende de él no se protege")
  a.movidos = {}
  for _, tipo in ipairs({ "parar", "reiniciar" }) do
    local e, d = mandar(a, en, tipo, { r = "oxmysql", conf = true }, 200)
    igual(e, "rechazada") igual(d, "protegido")
  end
  a.recursos.otro_mysql = { estado = "started", provide = { "ghmattimysql", "MYSQL-async" }, dependency = "ox_lib" }
  recibir(a, { t = "recmira" })
  local _, _, id = mandar(a, en, "recursos")
  local x = listados(en, id)
  igual(x.otro_mysql[3], 2, "si lo ofrecen dos, los dos")
  igual(x.oxmysql[3], 2)
  igual(x.ox_lib[3], 3) igual(x.ox_lib[4], "otro_mysql")
  igual(#a.movidos, 0)
  a.convars.huddle_consola_protegidos = ""
  Arnes.avanzar(a, 7000)
  local v = deTipo(en, "recd")
  igual(v[#v].r[1][1], "otro_mysql", "al cambiar la convar cambian los candados")
end)

local function conCadena(n)
  local a, en = conRecursos()
  a.recursos = { huddle = { estado = "started" } }
  for i = 1, n - 1 do a.recursos[string.format("eslabon_%04d", i)] = { estado = "started", dependency = i > 1 and string.format("eslabon_%04d", i - 1) or nil } end
  recibir(a, { t = "recmira" })
  return a, en
end

local function medirTurnos(fn)
  local espera, peor, veces, desde = _G.Wait, 0, 0, {}
  _G.Wait = function(ms)
    local hilo = coroutine.running()
    if desde[hilo] then peor = math.max(peor, os.clock() - desde[hilo]) end
    if ms == 0 then veces = veces + 1 end
    espera(ms)
    desde[hilo] = os.clock()
  end
  collectgarbage()
  collectgarbage("stop")
  fn()
  collectgarbage("restart")
  _G.Wait = espera
  return peor * 1000, veces
end

prueba("FX10: 2000 recursos en cadena: la lista y cada repaso se reparten entre ticks", function()
  local a, en = conCadena(2000)
  local estado
  local peor, veces = medirTurnos(function() estado = mandar(a, en, "recursos", nil, 25000) end)
  igual(estado, "hecho", "antes de los 30 s que espera la web")
  igual(#deTipo(en, "recs"), 20)
  igual(listados(en).eslabon_0001[6], 1998)
  verdad(veces > 40, "cede " .. veces)
  verdad(peor < 100, "un turno de " .. peor)
  io.write(string.format("      lista: %d turnos, el peor de %.1f ms\n", veces, peor))
  local quieto = os.clock()
  for _ = 1, 10 do Arnes.avanzar(a, 5000) end
  io.write(string.format("      repaso sin cambios: %.2f ms\n", (os.clock() - quieto) * 100))
  igual(#deTipo(en, "recd"), 0)
  a.recursos.eslabon_1999.estado = "stopped"
  peor, veces = medirTurnos(function() Arnes.avanzar(a, 15000) end)
  verdad(veces > 20, "cede " .. veces)
  verdad(peor < 100, "un turno de " .. peor)
  io.write(string.format("      repaso con cambios: %d turnos, el peor de %.1f ms\n", veces, peor))
  local cambiados = 0
  for _, m in ipairs(deTipo(en, "recd")) do cambiados = cambiados + #m.r end
  igual(cambiados, 1999)
end)

prueba("FX10: un repaso a medias se abandona si se cierra la pestaña o llega una orden, sin perder el cambio", function()
  local a, en = conCadena(1500)
  mandar(a, en, "recursos", nil, 20000)
  Arnes.avanzar(a, 5000)
  a.recursos.eslabon_1499.estado = "stopped"
  Arnes.avanzar(a, 1000)
  while not Huddle.consola.actual.turno do Arnes.avanzar(a, 50) end
  recibir(a, { t = "recdeja" })
  Arnes.avanzar(a, 20000)
  igual(#deTipo(en, "recd"), 0, "cerrada la pestaña no sale nada")
  recibir(a, { t = "recmira" })
  while not Huddle.consola.actual.turno do Arnes.avanzar(a, 50) end
  igual((mandar(a, en, "arrancar", { r = "eslabon_1499" }, 25000)), "hecho")
  igual(#deTipo(en, "recd"), 0, "vuelve a estar como al principio")
  a.recursos.eslabon_1499.estado = "stopped"
  Arnes.avanzar(a, 20000)
  verdad(#deTipo(en, "recd") > 0, "y los cambios siguen llegando")
end)

prueba("PS-07: los protegidos se rechazan en el recurso aunque la orden venga firmada", function()
  local a, en = abrirRecursos()
  a.movidos = {}
  for _, n in ipairs({ "huddle", "huddle_actualizador", "monitor", "chat", "es_extended" }) do
    for _, tipo in ipairs({ "arrancar", "parar", "reiniciar" }) do
      local e, d = mandar(a, en, tipo, { r = n, conf = true }, 200)
      igual(e, "rechazada", n) igual(d, "protegido", n)
    end
  end
  local e, d = mandar(a, en, "parar", { r = "oxmysql", conf = true }, 200)
  igual(e, "rechazada") igual(d, "protegido:es_extended")
  igual(#a.movidos, 0)
end)

prueba("FX10: solo vale un nombre que el servidor acaba de listar, nunca texto suelto", function()
  local a, en = conRecursos()
  local e, d = mandar(a, en, "parar", { r = "ox_lib" }, 200)
  igual(e, "rechazada") igual(d, "lista", "sin lista antes")
  a, en = abrirRecursos()
  for _, n in ipairs({ "ox_lib; quit", "[cobalto]", "", "no_existe", "ox_lib\nquit", string.rep(LETRAS, 3), "mysql-async" }) do
    e, d = mandar(a, en, "parar", { r = n }, 200)
    igual(e, "rechazada", n)
    verdad(d == "nombre" or d == "lista", n .. ": " .. tostring(d))
  end
  igual(select(2, mandar(a, en, "parar", { r = "nombre raro;" }, 200)), "nombre", "listado, pero no se puede manejar")
  a.recursos.nuevo = { estado = "started" }
  igual(select(2, mandar(a, en, "parar", { r = "nuevo" }, 200)), "lista", "aún no se ha listado")
  igual(#a.ordenes, 0)
  recibir(a, { t = "recdeja" })
  Arnes.avanzar(a, 601000)
  igual(select(2, mandar(a, en, "parar", { r = "ox_lib" }, 200)), "lista", "la lista caduca")
end)

prueba("PS-06: sin la función, sin la convar o sin su permiso ACE no se ejecuta nada", function()
  local a, en = abrirRecursos()
  a.faltanAces = { ["command.stop"] = true }
  local e, d = mandar(a, en, "parar", { r = "ox_lib" }, 200)
  igual(e, "sin_permiso_local") igual(d, "ace:stop")
  a.faltanAces = nil
  a.convars.huddle_consola = "0"
  for _, tipo in ipairs({ "recursos", "arrancar", "parar", "reiniciar", "buscar_recursos" }) do
    e, d = mandar(a, en, tipo, { r = "ox_lib" }, 200)
    igual(e, "sin_permiso_local", tipo) igual(d, "consola", tipo)
  end
  a.convars.huddle_consola = "1"
  recibir(a, { t = "permisos", panel = true, ordenes = true, sanciones = false, nombre = "Bahía Cobalto" })
  e, d = mandar(a, en, "parar", { r = "ox_lib" }, 200)
  igual(e, "sin_permiso_local") igual(d, "funcion")
  local dichos = #deTipo(en, "consola")
  recibir(a, { t = "recmira" })
  Arnes.avanzar(a, 20000)
  igual(#deTipo(en, "consola"), dichos, "con un Huddle que no manda «consola», como los de antes, no dice nada")
  igual(a.recursos.ox_lib.estado, "started")
  igual(#a.ordenes, 0)
end)

prueba("FX10: reiniciar con gente jugando exige que Huddle lo haya confirmado", function()
  local a, en = abrirRecursos()
  a.dentro[5] = true
  local e, d = mandar(a, en, "reiniciar", { r = "ox_lib" }, 200)
  igual(e, "rechazada") igual(d, "gente")
  igual(a.recursos.ox_lib.estado, "started")
  igual((mandar(a, en, "reiniciar", { r = "ox_lib", conf = true })), "hecho")
end)

prueba("FX10: buscar recursos nuevos solo lanza refresh y vuelve a listar", function()
  local a, en = abrirRecursos()
  a.alRefrescar = function() a.recursos.pesca_costa = { estado = "stopped", version = "0.5.0" } end
  local e, d, id = mandar(a, en, "buscar_recursos")
  igual(e, "hecho") igual(d, "nuevos:1")
  igual(table.concat(a.ordenes, "|"), "refresh")
  igual(listados(en, id).pesca_costa[7], "0.5.0")
  igual((mandar(a, en, "arrancar", { r = "pesca_costa" })), "hecho")
end)

prueba("FX10 y T-256: ninguna orden mientras se pone una versión, y el ayudante espera a que acabe una orden", function()
  local a, en = abrirRecursos()
  local function pregunta(n)
    a.invocador = "huddle_actualizador"
    TriggerEvent("huddle:actualizador:pregunta", n)
    a.invocador = nil
    for i = #a.eventos, 1, -1 do
      if a.eventos[i].nombre == "huddle:actualizador:respuesta" then return Arnes.json.decode(a.eventos[i].args[1]) end
    end
  end
  pregunta(1)
  Arnes.avanzar(a, 1000)
  igual((mandar(a, en, "parar", { r = "ox_lib" })), "hecho", "una pregunta suelta no frena")
  pregunta(2)
  Arnes.avanzar(a, 1000)
  pregunta(3)
  local e, d = mandar(a, en, "arrancar", { r = "ox_lib" }, 200)
  igual(e, "rechazada") igual(d, "actualizando")
  igual((select(2, mandar(a, en, "buscar_recursos", nil, 200))), "actualizando")
  igual(#a.ordenes, 0)
  for i = 1, 7 do
    pregunta(100 + i)
    Arnes.avanzar(a, 1000)
  end
  local dichos = deTipo(en, "consola")
  igual(dichos[#dichos].act, true, "la pestaña lo sabe")
  Arnes.avanzar(a, 12000)
  dichos = deTipo(en, "consola")
  igual(dichos[#dichos].act, false, "y sabe cuándo acaba")
  igual(pregunta(4).envio, false)
  Arnes.avanzar(a, 6000)
  local ahora = (a.epoca + a.reloj // 1000) * 1000
  local o = { id = "00000000000000ff", tipo = "arrancar", d = Arnes.json.encode({ r = "ox_lib" }), e = ahora, c = ahora + 30000 }
  o.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", o))
  recibir(a, { t = "orden", o = o })
  Arnes.avanzar(a, 100)
  igual(pregunta(5).envio, true, "hay una orden a medias")
  Arnes.avanzar(a, 12000)
  igual(pregunta(6).envio, false)
  a.invocador = "huddle_actualizador"
  TriggerEvent("huddle:actualizador:prepara", false)
  a.invocador = nil
  igual((select(2, mandar(a, en, "parar", { r = "ox_lib" }, 200))), "actualizando", "ya se va a parar")
end)

prueba("FX10: dos órdenes a la vez, la segunda se rechaza; una repetida no se ejecuta dos veces", function()
  local a, en = abrirRecursos()
  local ahora = (a.epoca + a.reloj // 1000) * 1000
  local function orden(id, tipo, d)
    local o = { id = id, tipo = tipo, d = Arnes.json.encode(d), e = ahora, c = ahora + 30000 }
    o.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", o))
    recibir(a, { t = "orden", o = o })
  end
  orden("00000000000000a1", "arrancar", { r = "cobalto_eventos" })
  orden("00000000000000a2", "parar", { r = "ox_lib" })
  orden("00000000000000a1", "arrancar", { r = "cobalto_eventos" })
  Arnes.avanzar(a, 5000)
  local v = {}
  for _, m in ipairs(deTipo(en, "resultado")) do v[#v + 1] = m.id:sub(-2) .. " " .. m.estado .. " " .. tostring(m.detalle) end
  igual(table.concat(v, ", ", 2), "a2 rechazada ocupado, a1 rechazada nil, a1 hecho marcha")
  igual(a.recursos.ox_lib.estado, "started")
end)

prueba("FX10: si el enlace se corta deja de mirar, y los textos están en los dos idiomas", function()
  local a, en = abrirRecursos()
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado")
  local antes = #en.enviados
  a.recursos.ox_lib.estado = "stopped"
  Arnes.avanzar(a, 20000)
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  a.recursos.ox_lib.estado = "started"
  Arnes.avanzar(a, 20000)
  igual(#deTipo(en, "recd"), 0, "con el enlace de vuelta espera a que se lo pidan")
  verdad(#en.enviados >= antes)
  for _, i in ipairs({ "es", "en" }) do
    local T = Huddle.textos(i)
    for tipo in pairs(Huddle.consola.ORDENES) do verdad(T("orden_" .. tipo) ~= "orden_" .. tipo, i .. tipo) end
  end
end)

local function conReportes(opciones)
  opciones = opciones or {}
  local a, en = montarEnlace(nil, opciones.convars)
  abrirEnlace(a, en)
  recibir(a, { t = "permisos", panel = true, ordenes = true, nombre = "Bahía Cobalto" })
  recibir(a, { t = "sal", s = SAL })
  Arnes.avanzar(a, 1100)
  contestar(a, en, 1)
  a.convars.onesync = opciones.onesync or "on"
  for k, v in pairs(opciones.convars or {}) do a.convars[k] = v end
  a.ajenos = opciones.ajenos
  recibir(a, { t = "repa", on = true, i = opciones.instantanea == true })
  Arnes.avanzar(a, 21000)
  return a, en
end

local function dentro(a, en, f, licencia, pos)
  entrar(a, en, f, { license = licencia })
  a.jugadores[f].pos = pos
  Arnes.avanzar(a, 1100)
  contestar(a, en, 1)
  Huddle.estado.jugadores[f] = Huddle.estado.jugadores[f] or { licencia = licencia, sabeMapa = 7 }
  Huddle.estado.staff.refs[f] = { r = "J-AAAAA" .. string.char(64 + f), m = 0 }
  Arnes.disparar(a, "huddle:listo", f)
end

local function correr(a, en, ms)
  local desde = 1
  for _ = 1, ms // 2000 do
    Arnes.avanzar(a, 2000)
    desde = contestar(a, en, desde) + 1
  end
end

local function chats(a, f)
  local r = {}
  for _, c in ipairs(a.cliente) do
    if c.nombre == "chat:addMessage" and c.f == f then r[#r + 1] = c.args[1].args[2] end
  end
  return r
end

local function ultimoChat(a, f)
  local r = chats(a, f)
  return r[#r]
end

prueba("FS-17: /reporte manda quién, dónde, quién hay a menos de 30 m en la misma instancia y sobre quién va, sin datos en claro", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  dentro(a, en, 6, LIC_B, { x = 129, y = 200 })
  dentro(a, en, 7, LIC_C, { x = 131, y = 200 })
  dentro(a, en, 8, "license:" .. string.rep("d", 40), { x = 101, y = 200, inst = 4 })
  Arnes.comando(a, "reporte", 5, { "#7", "embiste" }, 'reporte #7 embiste "a posta" ^1~r~coches')
  local r = deTipo(en, "reporte")
  igual(#r, 1)
  igual(r[1].x, '#7 embiste "a posta" coches')
  igual(r[1].p[1], 100)
  igual(#r[1].c, 1, "a 29 m sí; a 31 m o en otra instancia no")
  igual(r[1].c[1][1], 6)
  igual(r[1].so[1], 7, "se puede señalar a quien no está cerca con #")
  igual(r[1].so[3], "J-AAAAAG")
  local texto = Arnes.json.encode(r[1])
  verdad(not texto:find(LIC_A, 1, true) and not texto:find("203.0.113.7", 1, true), "ni licencia ni IP")
  igual(#chats(a, 5), 0, "no dice que ha llegado hasta que Huddle lo confirma")
  recibir(a, { t = "rep", q = r[1].q, r = "R-5KD2" })
  igual(ultimoChat(a, 5), "Reporte enviado. El staff lo verá en Huddle.")
end)

prueba("FS-17: un número suelto al principio solo señala si esa persona está cerca", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  dentro(a, en, 2, LIC_B, { x = 900, y = 200 })
  Arnes.comando(a, "report", 5, { "2", "personas", "disparan" })
  local r = deTipo(en, "reporte")
  igual(r[1].x, "2 personas disparan")
  igual(r[1].so, nil)
  a.jugadores[2].pos = { x = 105, y = 200 }
  recibir(a, { t = "rep", q = r[1].q, e = "lleno" })
  Arnes.comando(a, "report", 5, { "2", "me", "sigue" })
  igual(deTipo(en, "reporte")[2].so[1], 2)
end)

prueba("PS-15: dos seguidos: el segundo dice cuánto esperar, también al volver a entrar; vacío o largo no gasta el turno", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  Arnes.comando(a, "reporte", 5, {})
  verdad(ultimoChat(a, 5):find("/reporte #12", 1, true), "ayuda con ejemplo")
  Arnes.comando(a, "reporte", 5, { string.rep("a", 301) })
  verdad(ultimoChat(a, 5):find("300", 1, true))
  igual(#deTipo(en, "reporte"), 0)
  Arnes.comando(a, "reporte", 5, { "uno" })
  Arnes.comando(a, "reporte", 5, { "dos" })
  igual(#deTipo(en, "reporte"), 1, "mientras se envía no sale otro")
  recibir(a, { t = "rep", q = deTipo(en, "reporte")[1].q, r = "R-5KD2" })
  correr(a, en, 60000)
  Arnes.comando(a, "reporte", 5, { "dos" })
  verdad(ultimoChat(a, 5):match("^Espera %d+ s para enviar otro reporte%.$"), ultimoChat(a, 5))
  correr(a, en, 62000)
  Arnes.comando(a, "reporte", 5, { "dos" })
  igual(#deTipo(en, "reporte"), 2)
end)

prueba("sin conexión con Huddle el jugador lo sabe y no gasta su turno; si nadie confirma, se reintenta una vez y se dice", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado")
  Arnes.comando(a, "reporte", 5, { "uno" })
  verdad(ultimoChat(a, 5):find("no se ha enviado", 1, true), ultimoChat(a, 5))
  igual(#deTipo(en, "reporte"), 0)
  Arnes.disparar(a, "huddle:enlace:estado", nil, "abierto")
  Arnes.comando(a, "reporte", 5, { "uno" })
  correr(a, en, 10000)
  local r = deTipo(en, "reporte")
  igual(#r, 2)
  igual(r[1].q, r[2].q, "el mismo, para que no se duplique")
  correr(a, en, 10000)
  igual(#deTipo(en, "reporte"), 2)
  verdad(ultimoChat(a, 5):find("no ha confirmado", 1, true))
end)

prueba("con Huddle caído al arrancar, /reporte existe y dice que no se ha enviado", function()
  local a = conReportes()
  a.comandos = {}
  Arnes.reiniciar(a, RAIZ)
  igual(a.comandos.reporte, nil)
  Arnes.avanzar(a, 21000)
  verdad(a.comandos.reporte and a.comandos.report, "recuerda que estaban encendidos")
  a.jugadores[5] = { ids = { license = LIC_A }, vivo = true, nombre = "Jugador5" }
  Huddle.estado.jugadores[5] = { licencia = LIC_A }
  Arnes.comando(a, "reporte", 5, { "uno" })
  verdad(ultimoChat(a, 5):find("no se ha enviado", 1, true))
end)

prueba("los errores de Huddle se explican, en español y en inglés", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  local vistos = {}
  for _, e in ipairs({ "abiertos", "lleno", "apagado", "espera" }) do
    Arnes.comando(a, "reporte", 5, { "uno" })
    local r = deTipo(en, "reporte")
    recibir(a, { t = "rep", q = r[#r].q, e = e, s = 90 })
    verdad(not vistos[ultimoChat(a, 5)], e)
    vistos[ultimoChat(a, 5)] = true
  end
  igual(ultimoChat(a, 5), "Espera 90 s para enviar otro reporte.")
  local es, ing = Huddle.textos("es"), Huddle.textos("en")
  for _, k in ipairs({ "rep_enviado", "rep_enviando", "rep_espera", "rep_abiertos", "rep_lleno", "rep_apagado", "rep_sin_enlace", "rep_sin_confirmar", "rep_largo", "rep_ayuda", "rep_respuesta", "rep_choque", "rep_choque_tarde", "rep_sin_comando", "rep_nombre_malo", "aviso_instantanea" }) do
    verdad(es(k) ~= k and ing(k) ~= k and es(k) ~= ing(k), k)
  end
  for _, T in ipairs({ es, ing }) do
    for _, k in ipairs({ "aviso_instantanea_dentro", "aviso_todo_dentro" }) do verdad(#T(k) <= 99, "cabe en la pantalla del juego: " .. k .. " " .. #T(k)) end
  end
end)

prueba("otro recurso con /report: no se le quita, se avisa y Huddle lo sabe; se puede cambiar el nombre", function()
  local a, en = conReportes({ ajenos = { report = "ox_reportes" } })
  verdad(a.comandos.reporte)
  igual(a.comandos.report, nil)
  igual(impresosCon(a, "ox_reportes ya usa /report"), 1)
  local e = deTipo(en, "repe")
  igual(#e, 1)
  igual(e[1].c[1], "reporte")
  igual(e[1].x[1][2], "ox_reportes")
  a.ajenos.reporte = "tarde"
  for _, fn in ipairs(a.manejadores["onResourceStart"]) do fn("tarde") end
  Arnes.avanzar(a, 2000)
  igual(impresosCon(a, "tarde también usa /reporte"), 1)
  local b = conReportes({ convars = { huddle_reporte = "Soporte, /ayuda_staff" } })
  verdad(b.comandos.soporte and b.comandos.ayuda_staff)
  igual(b.comandos.reporte, nil)
  local c = conReportes({ convars = { huddle_reporte = "con espacio malo ñ" } })
  verdad(c.comandos.reporte and c.comandos.report)
  igual(impresosCon(c, "huddle_reporte no vale"), 1)
end)

local function conAnuncios(opciones)
  opciones = opciones or {}
  local a, en = montarEnlace(nil, opciones.convars)
  abrirEnlace(a, en)
  recibir(a, { t = "permisos", panel = true, ordenes = opciones.ordenes ~= false, nombre = "Bahía Cobalto" })
  recibir(a, { t = "sal", s = SAL })
  Arnes.avanzar(a, 1100)
  contestar(a, en, 1)
  a.ajenos = opciones.ajenos
  if opciones.juego ~= false then recibir(a, { t = "anuncios", on = true, g = opciones.grupo }) end
  correr(a, en, 22000)
  Huddle.estado.comunidad = "Bahía ~r~Cobalto"
  return a, en
end

local numeroAnuncio = 0
local function anunciar(a, tipo, texto, por)
  numeroAnuncio = numeroAnuncio + 1
  local ahora = os.time() * 1000
  local o = { id = string.format("%016x", numeroAnuncio), tipo = "anunciar", d = Arnes.json.encode({ tipo = tipo, texto = texto, por = por }), e = ahora, c = ahora + 30000 }
  o.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", o))
  recibir(a, { t = "orden", o = o })
  return o.id
end

local function bandas(a, f)
  local r = {}
  for _, c in ipairs(a.cliente) do
    if c.nombre == "huddle:anuncio" and c.f == f then r[#r + 1] = c.args end
  end
  return r
end

prueba("FS-20: el texto sale tal cual en el chat y la banda cambia solo lo que el juego tomaría por formato", function()
  local ZW = "\226\128\139"
  igual(Huddle.anuncios.enChat("Sale ^1 a ~r~ las 20:00 <b>"), "Sale ^" .. ZW .. "1 a ~" .. ZW .. "r~" .. ZW .. " las 20:00 <b>")
  igual(Huddle.anuncios.enPantalla("Evento ~r~ya~ <b>hoy</b> \u{1F389} en el muelle \u{2728} ^1 ñ"), "Evento -r-ya- «b»hoy«/b» en el muelle ^1 ñ")
  igual(Huddle.anuncios.enPantalla("\u{1F389}\u{1F389}"), "")
  igual(Huddle.anuncios.limpiar("  a\n\tb \0 c "), "a b c")
  igual(Huddle.anuncios.limpiar("mal\255o"), "malo")
end)

prueba("FS-20: un anuncio lo ven todos los que ya están jugando, en la banda y en el chat, y queda en la consola", function()
  local a, en = conAnuncios()
  dentro(a, en, 5, LIC_A, nil)
  dentro(a, en, 6, LIC_B, nil)
  local id = anunciar(a, "urgente", "Reinicio a las ^120:00", "Rafa Prueba")
  local r = deTipo(en, "resultado")
  igual(r[#r].id, id)
  igual(r[#r].estado, "hecho")
  igual(r[#r].detalle, "2")
  for _, f in ipairs({ 5, 6 }) do
    igual(#bandas(a, f), 1)
    igual(bandas(a, f)[1][1], "urgente")
    igual(bandas(a, f)[1][2], "URGENTE · Bahía -r-Cobalto")
    igual(bandas(a, f)[1][3], "Reinicio a las ^120:00")
    igual(bandas(a, f)[1][4], 0)
    igual(ultimoChat(a, f), Huddle.anuncios.enChat("Reinicio a las ^120:00"))
  end
  igual(impresosCon(a, "Rafa Prueba · anuncio urgente para 2 jugadores: Reinicio a las"), 1)
end)

prueba("FS-20: quien está cargando lo ve al terminar si no han pasado 2 minutos, y nadie lo ve dos veces", function()
  local a, en = conAnuncios()
  anunciar(a, "aviso", "Primero")
  igual(deTipo(en, "resultado")[1].detalle, "0", "sin nadie, cero")
  correr(a, en, 60000)
  dentro(a, en, 5, LIC_A, nil)
  igual(#bandas(a, 5), 1, "llega a los dos minutos")
  Arnes.disparar(a, "huddle:listo", 5)
  igual(#bandas(a, 5), 1, "una sola vez")
  anunciar(a, "aviso", "Segundo")
  igual(#bandas(a, 5), 2)
  correr(a, en, 122000)
  dentro(a, en, 6, LIC_B, nil)
  igual(#bandas(a, 6), 0, "pasados 2 minutos ya no")
end)

prueba("FS-20: detrás de un anuncio o un reinicio de txAdmin espera, y el de txAdmin no se repite en pantalla", function()
  local a, en = conAnuncios()
  dentro(a, en, 5, LIC_A, nil)
  Arnes.disparar(a, "txAdmin:events:announcement", nil, { author = "Ana", message = "De txAdmin" })
  igual(#bandas(a, 5), 0)
  Arnes.avanzar(a, 4000)
  anunciar(a, "aviso", "De Huddle")
  igual(bandas(a, 5)[1][4], 6000)
  correr(a, en, 12000)
  anunciar(a, "aviso", "Otro")
  igual(bandas(a, 5)[2][4], 0)
end)

prueba("FS-20: sin órdenes, con el texto largo o con otro tipo no se enseña nada", function()
  local a, en = conAnuncios({ ordenes = false })
  dentro(a, en, 5, LIC_A, nil)
  anunciar(a, "aviso", "Hola")
  igual(deTipo(en, "resultado")[1].estado, "sin_permiso_local")
  Huddle.estado.staff.ordenes = true
  anunciar(a, "aviso", string.rep("ñ", 181))
  anunciar(a, "sirena", "Hola")
  anunciar(a, "aviso", " \n ")
  for i = 2, 4 do igual(deTipo(en, "resultado")[i].estado, "rechazada") end
  igual(#bandas(a, 5), 0)
  anunciar(a, "aviso", string.rep("ñ", 180))
  igual(#bandas(a, 5), 1)
  anunciar(a, "aviso", string.rep("n\u{303}", 180))
  igual(#bandas(a, 5), 2, "una tilde aparte no cuenta como otra letra")
  anunciar(a, "aviso", string.rep("n\u{303}", 181))
  igual(#bandas(a, 5), 2)
end)

prueba("FS-20: /anuncio solo lo usa quien tiene el grupo elegido o huddle.anuncio, y contesta lo que ha pasado", function()
  local a, en = conAnuncios({ grupo = "hg_admin" })
  verdad(a.comandos.anuncio and a.comandos.announce)
  dentro(a, en, 5, LIC_A, nil)
  dentro(a, en, 6, LIC_B, nil)
  Arnes.comando(a, "anuncio", 5, { "hola" })
  igual(ultimoChat(a, 5), "No tienes permiso para publicar anuncios.")
  igual(#deTipo(en, "anuncio"), 0)
  Huddle.estado.aplicados[LIC_A] = { hg_ems = true }
  Arnes.comando(a, "anuncio", 5, { "hola" })
  igual(#deTipo(en, "anuncio"), 0, "otro grupo no vale")
  Huddle.estado.aplicados[LIC_A] = { hg_admin = true }
  Arnes.comando(a, "anuncio", 5, {})
  verdad(ultimoChat(a, 5):find("no en el juego", 1, true))
  Arnes.comando(a, "anuncio", 5, { string.rep("a", 181) })
  verdad(ultimoChat(a, 5):find("180", 1, true))
  Huddle.estado.jugadores[5].usuario = "01JUSUARIO0001"
  Arnes.comando(a, "anuncio", 5, { "Evento" }, 'anuncio Evento  "en el ^1muelle"')
  local m = deTipo(en, "anuncio")[1]
  igual(m.x, 'Evento "en el ^1muelle"')
  igual(m.f, 5)
  igual(m.u, nil, "tiene la cuenta vinculada, pero no se manda")
  igual(m.i, "es")
  verdad(m.q:match("^%x+$") and #m.q == 16)
  Arnes.comando(a, "anuncio", 5, { "otro" })
  igual(#deTipo(en, "anuncio"), 1, "mientras se envía no sale otro")
  recibir(a, { t = "anunciado", q = m.q, ok = true })
  igual(ultimoChat(a, 5), "Anuncio publicado en Huddle.")
  igual(#bandas(a, 5) + #bandas(a, 6), 0, "del juego a Huddle no sale en pantalla")
  a.aceJugador = { ["6"] = "huddle.anuncio" }
  Arnes.comando(a, "announce", 6, { "dos" })
  recibir(a, { t = "anunciado", q = deTipo(en, "anuncio")[2].q, e = "espera", s = 125 })
  igual(ultimoChat(a, 6), "Ya van 10 anuncios en una hora. Podrás enviar otro en 3 min.")
  Arnes.comando(a, "anuncio", 6, { "tres" })
  recibir(a, { t = "anunciado", q = deTipo(en, "anuncio")[3].q, e = "sin_ayudante" })
  verdad(ultimoChat(a, 6):find("Huddle RP no puede escribir", 1, true))
  Arnes.comando(a, "anuncio", 6, { "largo" })
  recibir(a, { t = "anunciado", q = deTipo(en, "anuncio")[4].q, e = "largo" })
  verdad(ultimoChat(a, 6):find("180", 1, true))
  Arnes.comando(a, "anuncio", 6, { "cuatro" })
  correr(a, en, 12000)
  verdad(ultimoChat(a, 6):find("no ha confirmado", 1, true))
end)

prueba("FS-20: /anuncio no pisa el comando de otro recurso, se puede cambiar de nombre y apagado no existe", function()
  local a = conAnuncios({ ajenos = { anuncio = "mi_anuncios" } })
  igual(a.comandos.anuncio, nil)
  verdad(a.comandos.announce)
  igual(impresosCon(a, "mi_anuncios ya usa /anuncio"), 1)
  local b = conAnuncios({ convars = { huddle_clave = CLAVE, huddle_anuncio = "avisar_ciudad" } })
  verdad(b.comandos.avisar_ciudad)
  igual(b.comandos.anuncio, nil)
  local c, en = conAnuncios({ juego = false })
  igual(c.comandos.anuncio, nil)
  recibir(c, { t = "anuncios", on = true })
  Arnes.avanzar(c, 1000)
  verdad(c.comandos.anuncio)
  dentro(c, en, 5, LIC_A, nil)
  recibir(c, { t = "anuncios", on = false })
  Arnes.comando(c, "anuncio", 5, { "hola" })
  verdad(ultimoChat(c, 5):find("apagados", 1, true))
  c.comandos = {}
  Arnes.reiniciar(c, RAIZ)
  Arnes.avanzar(c, 22000)
  igual(c.comandos.anuncio, nil, "apagado, no vuelve tras reiniciar")
end)

prueba("FS-20: con Huddle caído al arrancar, /anuncio existe y dice que no se ha enviado", function()
  local a, en = conAnuncios({ grupo = "hg_admin" })
  dentro(a, en, 5, LIC_A, nil)
  Huddle.estado.aplicados[LIC_A] = { hg_admin = true }
  Arnes.disparar(a, "huddle:enlace:estado", nil, "cerrado")
  Arnes.comando(a, "anuncio", 5, { "hola" })
  verdad(ultimoChat(a, 5):find("no está conectado", 1, true))
  a.comandos = {}
  Arnes.reiniciar(a, RAIZ)
  Arnes.avanzar(a, 22000)
  verdad(a.comandos.anuncio, "recuerda que estaba encendido")
  igual(Huddle.anuncios.actual.grupo, "hg_admin")
end)

prueba("FS-20: la banda parte el texto en líneas, no pasa de 99 bytes por trozo, espera a la carga y a la pausa y se va sola", function()
  local a = Arnes.nuevo({ servidor = function() return 0, "" end })
  Arnes.instalar(a)
  local trozos, lineas, sonidos, visible, cargando = {}, 0, 0, true, true
  _G.TriggerServerEvent = function() end
  _G.PlayerPedId = function() return 1 end
  _G.FreezeEntityPosition = function() end
  for _, n in ipairs({ "SetTextFont", "SetTextScale", "SetTextColour", "SetTextCentre", "SetTextWrap", "SetTextOutline" }) do _G[n] = function() end end
  _G.DrawRect = function(x, y, w, h) verdad(x - w / 2 >= 0 and y + h / 2 <= 0.5) end
  _G.GetSafeZoneSize = function() return 0.9 end
  _G.GetIsLoadingScreenActive = function() return cargando end
  _G.IsScreenFadedIn = function() return true end
  _G.IsPauseMenuActive = function() return not visible end
  _G.PlaySoundFrontend = function() sonidos = sonidos + 1 end
  _G.BeginTextCommandDisplayText = function() lineas = lineas + 1 end
  _G.EndTextCommandDisplayText = function() end
  _G.AddTextComponentSubstringPlayerName = function(t)
    verdad(#t <= 99 and utf8.len(t), "trozo malo")
    trozos[#trozos + 1] = t
  end
  dofile(RAIZ .. "/cliente.lua")
  local largo = string.rep("ñandú ", 29) .. string.rep("w", 6)
  a.manejadores["huddle:anuncio"][1]("urgente", "URGENTE · Bahía", largo, 0)
  Arnes.avanzar(a, 3000)
  igual(lineas, 0, "cargando no gasta tiempo")
  cargando = false
  Arnes.avanzar(a, 100)
  local uno = lineas
  verdad(uno > 0 and sonidos == 1)
  igual((table.concat(trozos):gsub("%s", "")):sub(1, #"URGENTE·Bahía"), "URGENTE·Bahía")
  visible = false
  Arnes.avanzar(a, 20000)
  local parado = lineas
  Arnes.avanzar(a, 1000)
  igual(lineas, parado, "con el menú abierto no se dibuja")
  visible = true
  Arnes.avanzar(a, 11000)
  verdad(lineas > parado)
  Arnes.avanzar(a, 3000)
  local fin = lineas
  Arnes.avanzar(a, 3000)
  igual(lineas, fin, "a los 12 segundos se va")
  igual(sonidos, 1)
  trozos = {}
  a.manejadores["huddle:anuncio"][1]("aviso", "x", string.rep("ñ", 180), 0)
  Arnes.avanzar(a, 100)
  verdad(table.concat(trozos):find(string.rep("ñ", 56), 1, true), "no se parte ninguna letra")
  Arnes.avanzar(a, 9000)
  fin = lineas
  a.manejadores["huddle:anuncio"][1]("sirena", "x", "y", 0)
  Arnes.avanzar(a, 1000)
  igual(lineas, fin)
  visible = false
  sonidos = 0
  for _ = 1, 7 do a.manejadores["huddle:anuncio"][1]("urgente", "x", "y", 0) end
  visible = true
  Arnes.avanzar(a, 120000)
  igual(sonidos, 6, "caben los que salen en los 5 minutos que espera la banda y ni uno más")
end)

prueba("con los reportes apagados en Huddle no se registra ningún comando", function()
  local a, en = conStaff()
  recibir(a, { t = "repa", on = false, i = false })
  Arnes.avanzar(a, 30000)
  igual(a.comandos.reporte, nil)
  igual(a.comandos.report, nil)
  igual(#deTipo(en, "repe"), 0)
end)

prueba("la respuesta del staff sale en pantalla y en el chat; si está cargando, al terminar; si no está, se dice", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  a.epoca = 1765900000 - a.reloj // 1000
  local function orden(id, d)
    local o = { id = id, tipo = "responder", d = Arnes.json.encode(d), e = 1765900000000, c = 1765900030000 }
    o.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", o))
    recibir(a, { t = "orden", o = o })
    for _, m in ipairs(en.enviados) do if m.t == "resultado" and m.id == id then return m.estado end end
  end
  igual(orden("00000000000000a1", { j = "J-AAAAAE", r = "R-5KD2", texto = "Lo estamos ~r~mirando", por = "Rafa Prueba" }), "hecho")
  igual(ultimoChat(a, 5), "Respuesta del staff a tu reporte: Lo estamos mirando")
  local m = a.cliente[#a.cliente]
  igual(m.nombre, "huddle:mensaje")
  igual(impresosCon(a, "Rafa Prueba · respuesta al reporte R-5KD2: Lo estamos mirando"), 1)
  igual(impresosCon(a, "Jugador5: Lo"), 0, "la consola no dice quién reportó")
  igual(orden("00000000000000a2", { j = "J-BBBBBB", r = "R-5KD2", texto = "x" }), "objetivo_cambiado")
  igual(orden("00000000000000a3", { j = "J-AAAAAE", r = "x", texto = "x" }), "rechazada")
  Huddle.reportes.actual.listos[5] = nil
  igual(orden("00000000000000a4", { j = "J-AAAAAE", r = "R-5KD2", texto = "Al volver" }), nil)
  Arnes.disparar(a, "huddle:listo", 5)
  igual(a.cliente[#a.cliente].nombre, "huddle:aviso", "al entrar se queda hasta que la cierra")
  igual(a.cliente[#a.cliente].args[3], "Al volver")
  Huddle.reportes.actual.listos[5] = nil
  igual(orden("00000000000000a5", { j = "J-AAAAAE", r = "R-5KD2", texto = "Se va" }), nil)
  Arnes.disparar(a, "playerDropped", 5)
  local fin
  for _, x in ipairs(en.enviados) do if x.t == "resultado" and x.id == "00000000000000a5" then fin = x.estado end end
  igual(fin, "objetivo_cambiado")
end)

prueba("códigos de color: quitar unos no deja otros", function()
  Arnes.nuevo({})
  local limpiar = Huddle.staff.limpiar
  for entra, sale in pairs({ ["^^11hola"] = "hola", ["~~a~r~hola"] = "hola", ["^~r~1hola"] = "hola", ["^^^1112x"] = "2x", ["a ^ b ~ c"] = "a ^ b ~ c", ["~~g~~r~~x"] = "~~x", ["ñ^1ñ"] = "ññ" }) do igual(limpiar(entra, 50), sale, entra) end
  local t = os.clock()
  limpiar(string.rep("^", 20000) .. string.rep("1", 20000), 50)
  verdad(os.clock() - t < 1, "en una pasada")
end)

prueba("#número de quien ya se había ido y de más de una persona: van aparte, con su ficha", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  dentro(a, en, 6, LIC_B, { x = 900, y = 200 })
  dentro(a, en, 7, LIC_C, { x = 900, y = 200 })
  dentro(a, en, 8, "license:" .. string.rep("d", 40), { x = 900, y = 200 })
  Arnes.disparar(a, "playerDropped", 7)
  Arnes.comando(a, "reporte", 5, { "#7", "con", "#6,", "#8", "y", "#999", "y", "#5" })
  local r = deTipo(en, "reporte")[1]
  igual(r.so[1], 6, "sobre el primero que sigue dentro")
  igual(#r.no, 2)
  igual(r.no[1][1], 7)
  igual(r.no[1][3], "J-AAAAAG")
  igual(r.no[1][5], nil, "se había ido")
  igual(r.no[2][1], 8)
  igual(r.no[2][5], true)
  recibir(a, { t = "rep", q = r.q, e = "lleno" })
  dentro(a, en, 7, "license:" .. string.rep("e", 40), { x = 900, y = 200 })
  Huddle.estado.staff.refs[7] = { r = "J-NUEVAA", m = 0 }
  Arnes.comando(a, "reporte", 5, { "#7", "embiste" })
  r = deTipo(en, "reporte")[2]
  igual(r.so[3], "J-NUEVAA")
  igual(r.no[1][3], "J-AAAAAG", "con el número reutilizado, también quien lo tenía antes")
  recibir(a, { t = "repa", on = false, i = false })
  igual(next(Huddle.reportes.actual.idos), nil, "al apagarlos no se guarda a nadie")
end)

local function idosGuardados(a)
  local r = {}
  for k, v in pairs(a.kvp) do
    if k:find("huddle:reportes:ido:", 1, true) == 1 then r[#r + 1] = Arnes.json.decode(v).p end
  end
  table.sort(r, function(x, y) return x[1] < y[1] end)
  return r
end

local function reabrir(a)
  local en = { urls = {}, billetes = {}, enviados = {}, esperas = {}, caidos = 0 }
  engancharEnlace(en)
  abrirEnlace(a, en)
  recibir(a, { t = "permisos", panel = true, ordenes = true, nombre = "Bahía Cobalto" })
  recibir(a, { t = "sal", s = SAL })
  recibir(a, { t = "repa", on = true, i = false })
  correr(a, en, 22000)
  return en
end

prueba("quien se fue se recuerda tras reiniciar el recurso, actualizarse o caerse, también si se fue mientras tanto", function()
  for _, como in ipairs({ "reinicio", "caido" }) do
    local a, en = conReportes()
    dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
    dentro(a, en, 7, LIC_C, { x = 900, y = 200 })
    dentro(a, en, 8, "license:" .. string.rep("d", 40), { x = 900, y = 200 })
    Huddle.estado.jugadores[8].usuario = "01JQUESEFUEMIENTRASTANTO00"
    Arnes.disparar(a, "playerDropped", 7)
    igual(#idosGuardados(a), 1, como)
    a.jugadores[8] = nil
    Arnes.reiniciar(a, RAIZ, como == "caido")
    local r = idosGuardados(a)
    igual(#r, 2, como .. ": y quien se fue con el recurso parado")
    igual(r[1][3], "J-AAAAAG")
    igual(r[2][4], "01JQUESEFUEMIENTRASTANTO00")
    en = reabrir(a)
    dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
    Arnes.comando(a, "reporte", 5, { "#7", "y", "#8" })
    local m = deTipo(en, "reporte")[1]
    igual(#m.no, 2, como)
    igual(m.no[1][1], 7)
    igual(m.no[1][2], "Jugador7")
    igual(m.no[1][3], "J-AAAAAG")
    igual(m.no[1][5], nil)
    igual(m.no[2][4], "01JQUESEFUEMIENTRASTANTO00")
    igual(m.mas, nil)
  end
end)

prueba("al reiniciar el servidor los números vuelven a empezar: quien lleva ahora el #7 no carga con quien lo llevaba, y un número aún sin dar sigue siendo de quien lo tuvo", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  dentro(a, en, 7, LIC_C, { x = 900, y = 200 })
  dentro(a, en, 8, "license:" .. string.rep("d", 40), { x = 900, y = 200 })
  Huddle.estado.jugadores[8].usuario = "01JSEGUIADENTROALAPAGAR000"
  Arnes.disparar(a, "playerDropped", 7)
  local antes = a.convars.huddle_arranque
  verdad(type(antes) == "string" and #antes == 16)
  Arnes.apagar(a, RAIZ)
  verdad(a.convars.huddle_arranque ~= antes, "otro arranque, otra marca")
  igual(#idosGuardados(a), 3, "el 7 y los dos que seguían dentro")
  en = reabrir(a)
  dentro(a, en, 1, LIC_A, { x = 100, y = 200 })
  Arnes.comando(a, "reporte", 1, { "#7", "me", "echó" })
  local m = deTipo(en, "reporte")[1]
  igual(#m.no, 1, "nadie ha llevado todavía ese número")
  igual(m.no[1][3], "J-AAAAAG")
  recibir(a, { t = "rep", q = m.q, e = "lleno" })
  Arnes.reiniciar(a, RAIZ)
  igual(#idosGuardados(a), 3, "y sigue así si luego se reinicia solo el recurso")
  en = reabrir(a)
  dentro(a, en, 1, LIC_A, { x = 100, y = 200 })
  dentro(a, en, 7, "license:" .. string.rep("e", 40), { x = 900, y = 200 })
  Huddle.estado.staff.refs[7] = { r = "J-NUEVAA", m = 0 }
  igual(#idosGuardados(a), 1, "ya tiene dueño nuevo; queda el 8")
  Arnes.comando(a, "reporte", 1, { "#7", "embiste" })
  m = deTipo(en, "reporte")[1]
  igual(m.so[1], 7)
  igual(m.no, nil, "nadie más")
  recibir(a, { t = "rep", q = m.q, e = "lleno" })
  Arnes.disparar(a, "playerDropped", 7)
  Arnes.reiniciar(a, RAIZ)
  en = reabrir(a)
  dentro(a, en, 1, LIC_A, { x = 100, y = 200 })
  Arnes.comando(a, "reporte", 1, { "#7", "embistió" })
  m = deTipo(en, "reporte")[1]
  igual(#m.no, 1, "el de este arranque sí se recuerda")
  igual(m.no[1][3], "J-NUEVAA")
end)

prueba("un fallo del almacén no corta la salida de nadie, ni la carga, y se dice una vez", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  dentro(a, en, 7, LIC_C, { x = 900, y = 200 })
  local bien = { SetResourceKvpNoSync, FlushResourceKvp, DeleteResourceKvpNoSync, StartFindKvp }
  local function roto() error("disco lleno") end
  SetResourceKvpNoSync, FlushResourceKvp, DeleteResourceKvpNoSync = roto, roto, roto
  Arnes.disparar(a, "playerDropped", 7)
  igual(Huddle.estado.jugadores[7], nil, "ha salido del todo")
  igual(Huddle.estado.huellas[7], nil)
  Huddle.reportes.actual.repaso = 0
  Huddle.reportes.actual.ronda()
  Arnes.comando(a, "reporte", 5, { "#7", "me", "echó" })
  igual(deTipo(en, "reporte")[1].no[1][1], 7, "y se recuerda mientras dure el recurso")
  local n = 0
  for _, l in ipairs(a.impresos) do if l:find("No se puede escribir en el almacén", 1, true) then n = n + 1 end end
  igual(n, 1)
  SetResourceKvpNoSync, FlushResourceKvp, DeleteResourceKvpNoSync, StartFindKvp = bien[1], bien[2], bien[3], roto
  igual(Huddle.reportes.nueva({ servidor = "x", T = Huddle.textos and function(k) return k end, estado = {} }).on, true, "la lectura rota no tumba el arranque")
  StartFindKvp = bien[4]
end)

prueba("quien se fue: 24 horas y 1.000 personas como mucho, también lo guardado; apagados o con basura, nada", function()
  local a = conReportes()
  local ahora = os.time()
  for i = 1, 1005 do a.kvp["huddle:reportes:ido:" .. i .. ":" .. (ahora - 2000 + i)] = Arnes.json.encode({ en = ahora - 2000 + i, p = { i, "Uno", false, false } }) end
  a.kvp["huddle:reportes:ido:7000:1"] = Arnes.json.encode({ en = ahora - 86401, p = { 7000, "Ayer", false, false } })
  a.kvp["huddle:reportes:ido:7001:1"] = "{"
  Arnes.reiniciar(a, RAIZ)
  local r = idosGuardados(a)
  igual(#r, 1000)
  igual(r[1][1], 6, "se van los más antiguos")
  igual(r[1000][1], 1005)
  igual(#Huddle.reportes.actual.idos, 1000)
  a.epoca = (a.epoca or 0) + 86500
  Arnes.avanzar(a, 61000)
  igual(#idosGuardados(a), 0, "pasado un día")
  igual(#Huddle.reportes.actual.idos, 0)
  a.kvp["huddle:reportes:ido:7:1"] = Arnes.json.encode({ en = os.time(), p = { 7, "x", false, false } })
  a.kvp["huddle:reportes"] = nil
  Arnes.reiniciar(a, RAIZ)
  igual(#idosGuardados(a), 0, "con los reportes apagados")
end)

prueba("si no cabe todo el que sale, el reporte lo dice: el cercano 21 y el séptimo #número", function()
  local a, en = conReportes()
  for f = 5, 25 do dentro(a, en, f, "license:" .. string.format("%040x", f), { x = 100 + f / 10, y = 200 }) end
  local function reportar(texto)
    Arnes.comando(a, "reporte", 5, {}, "reporte " .. texto)
    local r = deTipo(en, "reporte")
    recibir(a, { t = "rep", q = r[#r].q, e = "lleno" })
    return r[#r]
  end
  local m = reportar("jaleo")
  igual(#m.c, 20)
  igual(m.mas, nil, "20 caben")
  m = reportar("#6 #7 #8 #9 #10 #11")
  igual(#m.no, 5)
  igual(m.mas, nil, "seis caben")
  m = reportar("#6 #7 #8 #9 #10 #11 #12")
  igual(#m.no, 5)
  igual(m.mas, true, "el séptimo no")
  igual(reportar("#6 #7 #8 #9 #10 #11 #999 #5").mas, nil, "un número que no es de nadie no cuenta")
  Arnes.disparar(a, "playerDropped", 12)
  a.jugadores[12] = nil
  igual(reportar("#6 #7 #8 #9 #10 #11 #12").mas, true, "aunque se hubiera ido")
  dentro(a, en, 26, LIC_B, { x = 100, y = 200 })
  dentro(a, en, 27, LIC_C, { x = 100, y = 200 })
  m = reportar("jaleo")
  igual(#m.c, 20)
  igual(m.mas, true, "el 21 no cabe")
end)

prueba("una respuesta repetida se enseña una vez, esté dentro o cargando", function()
  local a, en = conReportes()
  dentro(a, en, 5, LIC_A, { x = 100, y = 200 })
  a.epoca = 1765900000 - a.reloj // 1000
  local n = 0
  local function orden(m)
    n = n + 1
    local o = { id = string.format("%016x", n), tipo = "responder", d = Arnes.json.encode({ j = "J-AAAAAE", r = "R-5KD2", m = m, texto = "Respuesta " .. m }), e = 1765900000000, c = 1765900030000 }
    o.firma = Huddle.hmac(VECTOR.hc, Huddle.ordenes.texto("AbCdEfGhIjKl", o))
    recibir(a, { t = "orden", o = o })
    return o.id
  end
  local function estado(id)
    for _, m in ipairs(en.enviados) do if m.t == "resultado" and m.id == id then return m.estado end end
  end
  local function veces(texto)
    local r = 0
    for _, c in ipairs(chats(a, 5)) do if c:find(texto, 1, true) then r = r + 1 end end
    return r
  end
  igual(estado(orden(0)), "hecho")
  igual(estado(orden(0)), "hecho", "la repetida se da por hecha")
  igual(veces("Respuesta 0"), 1)
  Huddle.reportes.actual.listos[5] = nil
  local uno, dos, tres = orden(1), orden(1), orden(2)
  igual(estado(uno), nil)
  Arnes.disparar(a, "huddle:listo", 5)
  igual(veces("Respuesta 1"), 1)
  igual(veces("Respuesta 2"), 1)
  for _, id in ipairs({ uno, dos, tres }) do igual(estado(id), "hecho") end
end)

local function conMovimiento(convars, instantanea)
  local a, en = conReportes({ convars = convars, instantanea = instantanea })
  recibir(a, { t = "permisos", panel = true, ordenes = true, mapa = true, nombre = "Bahía" })
  dentro(a, en, 5, LIC_A, { x = 1000, y = 0 })
  dentro(a, en, 6, LIC_B, { x = 1050, y = 0 })
  dentro(a, en, 7, LIC_C, { x = 1300, y = 0 })
  return a, en
end

prueba("aviso al entrar: con alertas e instantánea dice las dos; sin que Huddle la tenga encendida no se anuncia", function()
  local convars = { huddle_mapa = "1", huddle_mapa_alertas = "1", huddle_mapa_instantanea = "1" }
  local function dice(a, f)
    Arnes.comando(a, "privacidad", f, {})
    local todo = table.concat(chats(a, f), " ")
    return todo:find("si salta una alerta", 1, true) ~= nil, todo:find("2 minutos de tu movimiento", 1, true) ~= nil
  end
  local a = conMovimiento(convars, true)
  local alertas, foto = dice(a, 5)
  verdad(alertas and foto, "las dos")
  local b, en = conMovimiento(convars, false)
  alertas, foto = dice(b, 5)
  verdad(alertas and not foto, "solo las alertas")
  Huddle.estado.jugadores[5].sabeMapa = 3
  recibir(b, { t = "repa", on = true, i = true })
  correr(b, en, 4000)
  local avisos = {}
  for _, c in ipairs(b.cliente) do if c.nombre == "huddle:aviso" and c.f == 5 then avisos[#avisos + 1] = c.args[3] end end
  igual(avisos[#avisos], "El staff ve tu posición. Alertas y reportes cercanos guardan datos tuyos. Más: /privacidad")
  igual(Huddle.estado.jugadores[5].sabeMapa, 7)
  igual(GetResourceKvpString("huddle:reportes"), "2", "se acuerda al reiniciar")
end)

prueba("PS-28: la instantánea lleva 2 minutos y 10 segundos de quien estuvo a menos de 100 m, y nadie más", function()
  local a, en = conMovimiento({ huddle_mapa = "1", huddle_mapa_instantanea = "1" }, true)
  correr(a, en, 150000)
  a.jugadores[6].pos.x = 1400
  Arnes.comando(a, "reporte", 5, { "uno" })
  recibir(a, { t = "rep", q = deTipo(en, "reporte")[1].q, r = "R-5KD2" })
  correr(a, en, 6000)
  igual(#deTipo(en, "repi"), 0, "espera a los 10 s de después")
  correr(a, en, 6000)
  local f = deTipo(en, "repi")
  igual(#f, 1)
  igual(f[1].id, "R-5KD2")
  igual(#f[1].j, 2)
  igual(f[1].j[1].f, 5)
  igual(f[1].j[1].de, true)
  igual(f[1].j[2].f, 6, "estuvo cerca antes de reportar")
  for i = 2, #f[1].j[2].p, 3 do verdad(f[1].j[2].p[i] <= 1100, "ni una posición suya a más de 100 m") end
  verdad(f[1].s >= 126 and f[1].s <= 132, "dura " .. f[1].s)
  verdad(f[1].en >= 116 and f[1].en <= 120, "el reporte en " .. f[1].en)
  verdad(#Arnes.json.encode(f[1]) < 65536)
end)

prueba("PS-28: apagada en Huddle o en server.cfg no se guarda ni el búfer, y el aviso al entrar lo dice si está encendida", function()
  for _, x in ipairs({ { { huddle_mapa = "1" }, true }, { { huddle_mapa = "1", huddle_mapa_instantanea = "1" }, false }, { { huddle_mapa_instantanea = "1" }, true } }) do
    local a, en = conMovimiento(x[1], x[2])
    Arnes.avanzar(a, 20000)
    igual(Huddle.reportes.actual.buf, nil)
    Arnes.comando(a, "reporte", 5, { "uno" })
    recibir(a, { t = "rep", q = deTipo(en, "reporte")[1].q, r = "R-5KD2" })
    Arnes.avanzar(a, 15000)
    igual(#deTipo(en, "repi"), 0)
  end
  local a = conMovimiento({ huddle_mapa = "1", huddle_mapa_instantanea = "1" }, true)
  Arnes.comando(a, "privacidad", 5, {})
  local visto = false
  for _, t in ipairs(chats(a, 5)) do visto = visto or t:find("2 minutos de tu movimiento", 1, true) ~= nil end
  verdad(visto)
  recibir(a, { t = "repa", on = true, i = false })
  igual(Huddle.reportes.actual.buf, nil, "al apagarla se borra lo que había en memoria")
end)

prueba("con 200 jugadores: lo que tarda /reporte y lo que ocupa la instantánea", function()
  local a, en = conMovimiento({ huddle_mapa = "1", huddle_mapa_instantanea = "1" }, true)
  for f = 10, 206 do
    local l = "license:" .. string.format("%040x", f)
    a.jugadores[f] = { ids = { license = l }, vivo = true, nombre = "Jugador" .. f, pos = { x = 1000 + f % 60, y = f % 40 } }
    Huddle.estado.jugadores[f] = { licencia = l, sabeMapa = 7 }
  end
  correr(a, en, 140000)
  local t = os.clock()
  Arnes.comando(a, "reporte", 5, { "uno" })
  local ms = (os.clock() - t) * 1000
  igual(#deTipo(en, "reporte")[1].c, 20, "como mucho 20 cercanos")
  verdad(deTipo(en, "reporte")[1].cn > 20)
  recibir(a, { t = "rep", q = deTipo(en, "reporte")[1].q, r = "R-5KD2" })
  correr(a, en, 12000)
  local f = deTipo(en, "repi")[1]
  igual(#f.j, 48)
  local bytes = #Arnes.json.encode(f)
  verdad(bytes < 131072, "cabe en un mensaje: " .. bytes)
  io.write(string.format("      200 jugadores: /reporte %.2f ms, instantánea %d bytes\n", ms, bytes))
end)

local function esperarCodigo(a, en, f, ids, tokens, respuesta)
  local d = Arnes.conectar(a, f, ids, tokens)
  Arnes.avanzar(a, 1100)
  local p = deTipo(en, "apela")
  if respuesta and #p > 0 then
    respuesta.t, respuesta.q = "apelo", p[#p].q
    recibir(a, respuesta)
    Arnes.avanzar(a, 600)
  end
  return d, p
end

prueba("apelaciones: la tarjeta enseña la referencia y el código, y solo viajan huellas de identidad", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  local d, p = esperarCodigo(a, en, 5, { license = LIC_A, discord = DISCORD }, { "3:uno" }, { c = "ABCD-EFGH", m = 30 })
  igual(#p, 1)
  igual(p[1].s, "S-AAAAAA")
  igual(p[1].k, nil, "sin huellas de equipo")
  verdad(not Arnes.json.encode(p[1]):find(LIC_A, 1, true), "nada en claro")
  verdad(not d.hecho, "la tarjeta se queda abierta")
  local t = Arnes.json.encode(d.tarjetas[#d.tarjetas])
  verdad(t:find("ABCD-EFGH", 1, true) and t:find("S-AAAAAA", 1, true) and t:find("huddlegamers.com/apelar", 1, true) and t:find("30 minutos", 1, true), "código, referencia, dirección y plazo")
  d.responder({ accion = "cerrar" })
  Arnes.avanzar(a, 600)
  igual(d.motivo, "No puedes volver a entrar en Bahía Cobalto. Motivo: Conducción temeraria. Referencia: S-AAAAAA. Si crees que es un error, apela en huddlegamers.com/apelar con el código ABCD-EFGH (vale 30 minutos).")
end)

prueba("apelaciones: si levantan la sanción con la tarjeta abierta, lo dice; y si se mantuvo, la tarjeta lo dice aunque Huddle no conteste", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  local d = esperarCodigo(a, en, 5, { license = LIC_A }, {}, { c = "ABCD-EFGH", m = 12 })
  recibir(a, cambio(8, {}, { "S-AAAAAA" }))
  Arnes.avanzar(a, 600)
  igual(d.motivo, "Han levantado tu sanción. Vuelve a conectar.")
  local e = sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) })
  e.a = "24-12-2026"
  igual(Huddle.sanciones.verificar(SERV, SALC, KO, e), false, "la fecha va firmada")
  e.x = Huddle.hmac(KO, Huddle.sanciones.texto(SERV, SALC, e))
  recibir(a, cambio(9, { e }))
  Arnes.avanzar(a, 600)
  local otra = esperarCodigo(a, en, 6, { license = LIC_A }, {}, { e = "ya" })
  igual(otra.motivo, "No puedes volver a entrar en Bahía Cobalto. Motivo: Conducción temeraria. Referencia: S-AAAAAA. Tu apelación se revisó el 24-12-2026: se mantiene.")
  local muda = Arnes.conectar(a, 7, { license = LIC_A }, {})
  Arnes.avanzar(a, 5500)
  verdad(muda.motivo:find("se revisó el 24-12-2026: se mantiene", 1, true), "sin respuesta")
end)

prueba("apelaciones: quien coincide solo por equipo no recibe código, y una respuesta rara o de otra petición no cuela", function()
  local a, en = conSanciones({ sancion("S-BBBBBB", { "i" .. hs("license", LIC_A), "k" .. hs("token", "3:uno"), "k" .. hs("token", "4:dos") }) })
  local d, p = esperarCodigo(a, en, 5, { license = LIC_B }, { "3:uno", "4:dos" })
  igual(#p, 0, "ni lo pide")
  verdad(d.motivo:find("solo por el equipo", 1, true), "lo explica")
  local suya = Arnes.conectar(a, 6, { license = LIC_A }, {})
  Arnes.avanzar(a, 1100)
  p = deTipo(en, "apela")
  recibir(a, { t = "apelo", q = string.rep("0", 16), c = "AAAA-AAAA", m = 30 })
  Arnes.avanzar(a, 600)
  igual(#suya.tarjetas, 0, "de otra petición")
  recibir(a, { t = "apelo", q = p[1].q, c = "<b>-AAAA", m = 30 })
  Arnes.avanzar(a, 600)
  igual(#suya.tarjetas, 0, "código raro")
  verdad(suya.motivo and not suya.motivo:find("<b>", 1, true), "sin copiarlo")
end)

prueba("apelaciones: con una pendiente de una cuenta sin vincular, la tarjeta sigue dando código, dice qué hacer y avisa de no enseñarlo", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  local d = esperarCodigo(a, en, 5, { license = LIC_A }, {}, { c = "ABCD-EFGH", m = 30, p = 1 })
  igual(#d.tarjetas, 1)
  local texto = type(d.tarjetas[1]) == "string" and d.tarjetas[1] or Arnes.json.encode(d.tarjetas[1])
  for _, x in ipairs({ "ABCD-EFGH", "Si la enviaste tú, entra ahora con este código desde la misma cuenta: así no pierdes nada y te llegará la respuesta. Si no, cámbiala por la tuya", "ni la retransmitas" }) do verdad(texto:find(x, 1, true), x) end
  local otra = esperarCodigo(a, en, 6, { license = LIC_A }, {}, { c = "ABCD-EFGH", m = 30 })
  texto = type(otra.tarjetas[1]) == "string" and otra.tarjetas[1] or Arnes.json.encode(otra.tarjetas[1])
  verdad(not texto:find("Si la enviaste tú", 1, true), "sin pendiente, el texto normal")
  verdad(not texto:find("Ya se usó antes un código", 1, true), "sin canjes, sin aviso")
end)

prueba("apelaciones: si ya se cambió una vez, la tarjeta no promete otro cambio; y si ya se usó un código, dice qué pasa al usar este", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  local d = esperarCodigo(a, en, 5, { license = LIC_A }, {}, { c = "ABCD-EFGH", m = 30, p = 2, a = 1 })
  local texto = type(d.tarjetas[1]) == "string" and d.tarjetas[1] or Arnes.json.encode(d.tarjetas[1])
  for _, x in ipairs({ "ABCD-EFGH", "con un código no se puede cambiar más", "la cuenta que entró con el anterior dejará de ver la sanción" }) do verdad(texto:find(x, 1, true), x) end
  verdad(not texto:find("cámbiala por la tuya", 1, true), "sin prometer lo gastado")
  verdad(texto:find("díselo al staff con la referencia", 1, true) and not texto:find("vincula tu", 1, true), "sin pedir algo que no puede hacer quien está suspendido")
  d.responder({ accion = "cerrar" })
  Arnes.avanzar(a, 600)
  verdad(d.motivo:find("no se puede cambiar más", 1, true) and d.motivo:find("Si es la misma cuenta, no cambia nada.", 1, true), "también al cerrar la tarjeta")
end)

prueba("apelaciones: cada negativa tiene su frase, en los dos idiomas", function()
  local a, en = conSanciones({ sancion("S-AAAAAA", { "i" .. hs("license", LIC_A) }) })
  for i, x in ipairs({ { e = "pendiente", dice = "todavía no la ha revisado" }, { e = "espera", dice = "demasiados códigos" }, { e = "pronto", d = "24-01-2027", dice = "a partir del 24-01-2027" }, { e = "fallo", dice = "dentro de unos minutos" } }) do
    local d = esperarCodigo(a, en, 10 + i, { license = LIC_A }, {}, { e = x.e, d = x.d })
    verdad(d.motivo and d.motivo:find(x.dice, 1, true), x.e)
  end
  local ES, EN = Huddle.textos("es"), Huddle.textos("en")
  for _, k in ipairs({ "mantenida", "codigo", "codigo_ajena", "codigo_cambiada", "tarjeta", "tarjeta_ajena", "tarjeta_cambiada", "otra", "tarjeta_vale", "cerrar", "pendiente", "pronto", "espera", "equipo", "sin_enlace", "reconecta", "levantada" }) do verdad(ES("ape_" .. k) ~= EN("ape_" .. k), k) end
  for _, k in ipairs({ "codigo_ajena", "tarjeta_ajena" }) do
    verdad(ES("ape_" .. k):find("desde la misma cuenta", 1, true) and not ES("ape_" .. k):find("espera la respuesta", 1, true), k)
    verdad(EN("ape_" .. k):find("from the same account", 1, true) and not EN("ape_" .. k):find("wait for the reply", 1, true), k)
  end
  for _, k in ipairs({ "codigo_cambiada", "tarjeta_cambiada" }) do verdad(not ES("ape_" .. k):find("vincula tu", 1, true) and not EN("ape_" .. k):find("link your", 1, true), k) end
end)

io.write(string.format("\n%d pruebas, %d fallos\n", total, fallos))
os.exit(fallos == 0 and 0 or 1)
