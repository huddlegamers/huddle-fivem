fx_version "cerulean"
game "gta5"
lua54 "yes"
node_version "22"

name "huddle"
author "Huddle Gamers"
description "Huddle Gamers: server ownership check, account linking, allowlist by role, ACE groups by role, priority queue, txAdmin restart countdown, server notices in the community chat and a live link to Huddle, live player list, staff actions and signed bans that keep working when Huddle is down, player reports from the game with staff replies, staff announcements between Huddle and the game, ban appeals with a one-time code on the connection screen, an optional live map for the staff with zone alerts, optional start, stop and restart of the server resources by the owner, and optional server health readings, history between restarts, on-demand measuring, alerts and a token-protected metrics page"
version "1.17.0"
license "MIT"
repository "https://huddlegamers.com"

client_scripts {
  "cliente.lua"
}

server_scripts {
  "nucleo/*.lua",
  "adaptadores/*.lua",
  "servidor.lua",
  "mapa.lua",
  "enlace.js"
}
