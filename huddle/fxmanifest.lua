fx_version "cerulean"
game "gta5"
lua54 "yes"
node_version "22"

name "huddle"
author "Huddle Gamers"
description "Huddle Gamers: server ownership check, account linking, allowlist by role, ACE groups by role, priority queue, txAdmin restart countdown, server notices in the community chat and a live link to Huddle"
version "1.3.0"
license "MIT"
repository "https://huddlegamers.com"

server_scripts {
  "nucleo/sha256.lua",
  "nucleo/lista.lua",
  "nucleo/cola.lua",
  "nucleo/textos.lua",
  "nucleo/tarjetas.lua",
  "nucleo/ordenes.lua",
  "adaptadores/ninguno.lua",
  "adaptadores/esx.lua",
  "adaptadores/qbcore.lua",
  "adaptadores/qbox.lua",
  "servidor.lua",
  "enlace.js"
}
