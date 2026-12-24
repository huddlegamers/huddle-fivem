fx_version "cerulean"
game "gta5"
lua54 "yes"
node_version "22"

name "huddle"
author "Huddle Gamers"
description "Huddle Gamers: server ownership check, account linking, allowlist by role, ACE groups by role, priority queue, txAdmin restart countdown, server notices in the community chat and a live link to Huddle, live player list, staff actions and signed bans that keep working when Huddle is down, and an optional live map for the staff"
version "1.8.0"
license "MIT"
repository "https://huddlegamers.com"

client_scripts {
  "cliente.lua"
}

server_scripts {
  "nucleo/sha256.lua",
  "nucleo/lista.lua",
  "nucleo/cola.lua",
  "nucleo/textos.lua",
  "nucleo/tarjetas.lua",
  "nucleo/ordenes.lua",
  "nucleo/staff.lua",
  "nucleo/sanciones.lua",
  "nucleo/mapa.lua",
  "adaptadores/ninguno.lua",
  "adaptadores/esx.lua",
  "adaptadores/qbcore.lua",
  "adaptadores/qbox.lua",
  "adaptadores/revivir.lua",
  "servidor.lua",
  "mapa.lua",
  "enlace.js"
}
