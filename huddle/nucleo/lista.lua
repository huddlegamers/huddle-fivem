Huddle = Huddle or {}
Huddle.lista = {}

local function numero(valor)
  if type(valor) ~= "number" or valor ~= valor or valor < 0 or valor > 1e15 then return nil end
  return string.format("%.0f", valor)
end

function Huddle.lista.texto(servidor, l)
  local e, c = numero(l.e), numero(l.c)
  if not e or not c or type(l.d) ~= "table" then return nil end
  local filas = {}
  for _, par in ipairs(l.d) do
    if type(par) ~= "table" or type(par[1]) ~= "string" or not par[1]:match("^%x+$") or #par[1] ~= 64 then return nil end
    filas[#filas + 1] = par[1] .. ":" .. (par[2] == 1 and "1" or "0")
  end
  table.sort(filas)
  local partes = { "hgfx-lista-1", servidor, e, c, l.l == true and "1" or "0" }
  for _, f in ipairs(filas) do partes[#partes + 1] = f end
  return table.concat(partes, "\n")
end

function Huddle.lista.verificar(servidor, huellaClave, l)
  if type(l) ~= "table" or type(l.f) ~= "string" then return false end
  local texto = Huddle.lista.texto(servidor, l)
  if not texto then return false end
  return Huddle.igualesSeguro(Huddle.hmac(huellaClave, texto), l.f)
end

function Huddle.lista.indice(l)
  local r = {}
  for _, par in ipairs(l.d) do r[par[1]] = par[2] == 1 end
  return r
end

function Huddle.lista.admite(l, indice, licencia, ahoraMs)
  if not l then return nil end
  local staff = indice[Huddle.sha256(licencia)]
  if staff == true then return { t = "dentro", staff = true, prioridad = 101 } end
  if ahoraMs > l.c then return { t = "fuera", motivo = "sin_huddle" } end
  if l.l ~= true or staff == false then return { t = "dentro", staff = false, prioridad = 0 } end
  return { t = "fuera", motivo = "sin_huddle" }
end
