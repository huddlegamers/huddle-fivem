Huddle = Huddle or {}

local K = {
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
}

local M = 0xffffffff

local function rrot(x, n)
  return ((x >> n) | (x << (32 - n))) & M
end

local function resumen(mensaje)
  local largo = #mensaje
  local relleno = mensaje .. "\128" .. string.rep("\0", (55 - largo) % 64) .. string.pack(">I8", largo * 8)
  local h1, h2, h3, h4 = 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a
  local h5, h6, h7, h8 = 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
  local w = {}
  for trozo = 1, #relleno, 64 do
    for i = 0, 15 do
      w[i] = string.unpack(">I4", relleno, trozo + i * 4)
    end
    for i = 16, 63 do
      local a, b = w[i - 15], w[i - 2]
      local s0 = rrot(a, 7) ~ rrot(a, 18) ~ (a >> 3)
      local s1 = rrot(b, 17) ~ rrot(b, 19) ~ (b >> 10)
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & M
    end
    local a, b, c, d, e, f, g, h = h1, h2, h3, h4, h5, h6, h7, h8
    for i = 0, 63 do
      local s1 = rrot(e, 6) ~ rrot(e, 11) ~ rrot(e, 25)
      local ch = (e & f) ~ ((~e & M) & g)
      local t1 = (h + s1 + ch + K[i + 1] + w[i]) & M
      local s0 = rrot(a, 2) ~ rrot(a, 13) ~ rrot(a, 22)
      local mayoria = (a & b) ~ (a & c) ~ (b & c)
      local t2 = (s0 + mayoria) & M
      h, g, f, e, d, c, b, a = g, f, e, (d + t1) & M, c, b, a, (t1 + t2) & M
    end
    h1, h2, h3, h4 = (h1 + a) & M, (h2 + b) & M, (h3 + c) & M, (h4 + d) & M
    h5, h6, h7, h8 = (h5 + e) & M, (h6 + f) & M, (h7 + g) & M, (h8 + h) & M
  end
  return string.pack(">I4I4I4I4I4I4I4I4", h1, h2, h3, h4, h5, h6, h7, h8)
end

local function hex(bytes)
  return (bytes:gsub(".", function(c) return string.format("%02x", string.byte(c)) end))
end

local function xorCon(clave, valor)
  return (clave:gsub(".", function(c) return string.char(string.byte(c) ~ valor) end))
end

Huddle.sha256 = function(mensaje)
  return hex(resumen(mensaje))
end

Huddle.hmac = function(clave, mensaje)
  local k = clave
  if #k > 64 then k = resumen(k) end
  k = k .. string.rep("\0", 64 - #k)
  return hex(resumen(xorCon(k, 0x5c) .. resumen(xorCon(k, 0x36) .. mensaje)))
end

Huddle.igualesSeguro = function(a, b)
  if type(a) ~= "string" or type(b) ~= "string" or #a ~= #b then return false end
  local d = 0
  for i = 1, #a do
    d = d | (string.byte(a, i) ~ string.byte(b, i))
  end
  return d == 0
end
