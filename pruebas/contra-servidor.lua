local aqui = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = aqui .. "/?.lua;" .. package.path
local Arnes = require("arnes")

local url, clave, licencia, segundos, reinicio, anuncio = arg[1], arg[2], arg[3], tonumber(arg[4] or "60"), tonumber(arg[5] or ""), arg[6]
if not url or not clave or not licencia then
  io.stderr:write("uso: lua contra-servidor.lua <url> <clave> <licencia> [segundos] [reinicio] [anuncio]\n")
  os.exit(2)
end
io.stdout:setvbuf("line")

local a = Arnes.nuevo({ convars = { huddle_clave = clave, huddle_url = url, sv_maxclients = "8", huddle_idioma = "es" }, real = Arnes.curl })
Arnes.instalar(a)
Arnes.cargar(a, aqui .. "/../huddle")

if reinicio then Arnes.disparar(a, "txAdmin:events:scheduledRestart", "", { secondsRemaining = reinicio }) end
if anuncio and anuncio ~= "" then Arnes.disparar(a, "txAdmin:events:announcement", "", { author = "txAdmin", message = anuncio }) end
local d = Arnes.conectar(a, 900, { license = licencia })
local vistas = 0
local pasos = math.floor(segundos * 1000 / 250)
for _ = 1, pasos do
  if d.hecho then break end
  Arnes.avanzar(a, 250, true)
  if #d.tarjetas > vistas then
    vistas = #d.tarjetas
    io.write(Arnes.json.encode({ t = "tarjeta", tarjeta = d.tarjetas[vistas] }), "\n")
  end
end
local ordenes = setmetatable({}, Arnes.lista)
for i, o in ipairs(a.ordenes) do ordenes[i] = o end
io.write(Arnes.json.encode({ t = "fin", hecho = d.hecho, motivo = d.motivo or Arnes.nulo, ordenes = ordenes, impresos = a.impresos }), "\n")
os.exit(d.hecho and 0 or 1)
