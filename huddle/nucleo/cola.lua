Huddle = Huddle or {}
Huddle.cola = {}

local Cola = {}
Cola.__index = Cola

local PRIORIDAD_GRACIA = 100

function Huddle.cola.nueva()
  return setmetatable({ filas = {}, orden = 0, caidos = {} }, Cola)
end

function Cola:prioridadCon(usuario, prioridad, graciaMin, ahoraMs)
  if not usuario then return prioridad end
  local caido = self.caidos[usuario]
  if caido and graciaMin > 0 and ahoraMs - caido <= graciaMin * 60000 then
    return math.max(prioridad, PRIORIDAD_GRACIA)
  end
  return prioridad
end

function Cola:caido(usuario, ahoraMs)
  if not usuario then return end
  self.caidos[usuario] = ahoraMs
  local n = 0
  for u, t in pairs(self.caidos) do
    if ahoraMs - t > 30 * 60000 then self.caidos[u] = nil else n = n + 1 end
  end
  if n > 4096 then self.caidos = { [usuario] = ahoraMs } end
end

function Cola:entrar(f, prioridad, staff, sitio)
  if not sitio then self.orden = self.orden + 1 end
  local fila = { f = f, p = prioridad, staff = staff == true, n = sitio or self.orden }
  for i, x in ipairs(self.filas) do
    if x.f == f then
      self.filas[i] = fila
      return fila
    end
  end
  self.filas[#self.filas + 1] = fila
  return fila
end

function Cola:salir(f)
  for i, x in ipairs(self.filas) do
    if x.f == f then
      table.remove(self.filas, i)
      return true
    end
  end
  return false
end

local function antes(a, b)
  if a.staff ~= b.staff then return a.staff end
  if a.p ~= b.p then return a.p > b.p end
  return a.n < b.n
end

function Cola:ordenadas()
  local copia = {}
  for i, x in ipairs(self.filas) do copia[i] = x end
  table.sort(copia, antes)
  return copia
end

function Cola:total()
  return #self.filas
end

function Cola:puesto(f)
  for i, x in ipairs(self:ordenadas()) do
    if x.f == f then return i end
  end
  return nil
end

function Cola:puedePasar(f, ocupadas, maximo, plazas)
  local libres = maximo - ocupadas
  if libres <= 0 then return false end
  for _, x in ipairs(self:ordenadas()) do
    local reservada = x.staff or x.p > 0
    if reservada or libres > plazas then return x.f == f end
  end
  return false
end
