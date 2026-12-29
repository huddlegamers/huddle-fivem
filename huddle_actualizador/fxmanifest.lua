fx_version "cerulean"
game "gta5"
node_version "22"
server_only "yes"

name "huddle_actualizador"
author "Huddle Gamers"
description "Huddle Gamers: installs new versions of the huddle resource. Checks two signatures before touching any file, keeps a copy of the previous version and goes back to it if the new one does not work"
version "1.1.0"
license "MIT"
repository "https://huddlegamers.com"

server_scripts {
  "actualizador.js"
}
