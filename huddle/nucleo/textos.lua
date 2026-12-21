Huddle = Huddle or {}

local TEXTOS = {
  es = {
    comprobando = "Huddle Gamers: comprobando tu cuenta…",
    sin_licencia = "No hemos podido leer tu licencia de Rockstar. Cierra FiveM, ábrelo otra vez y vuelve a conectar.",
    codigo_titulo = "Vincula tu cuenta con Huddle Gamers",
    codigo_pasos = "1. Abre Huddle Gamers y entra en la comunidad {comunidad}.\n2. En el lateral, abre el menú del servidor (botón derecho o pulsación larga en «Ahora mismo») o ve a «Servidores de FiveM», y elige «Vincular la cuenta del juego».\n3. Pega este código:",
    codigo_caduca = "El código vale {min} min. Esta pantalla se actualiza sola cuando lo pegues.",
    codigo_opcional = "Vincular es opcional en este servidor.",
    codigo_comprobar = "Ya lo he pegado",
    codigo_saltar = "Entrar sin vincular",
    codigo_caducado = "El código ha caducado. Vuelve a conectar para pedir otro.",
    fuera_no_miembro = "Para entrar tienes que estar en la comunidad {comunidad} de Huddle Gamers. Únete y vuelve a conectar.",
    fuera_sin_rol = "Este servidor tiene lista blanca: necesitas el rol de acceso en la comunidad {comunidad} de Huddle Gamers. Pídeselo al staff.",
    fuera_espera = "Hay muchas conexiones a la vez. Espera un minuto y vuelve a conectar.",
    fuera_sin_huddle = "Huddle Gamers no responde y no estás en la última lista guardada. Prueba en unos minutos.",
    cola_titulo = "Estás en la cola",
    cola_puesto = "Puesto {puesto} de {total}",
    cola_prioridad = "Tienes prioridad por tu rol en Huddle Gamers.",
    cola_espera = "Entrarás en cuanto quede una plaza libre. No cierres FiveM.",
    clave_mala = "[huddle] La clave no es válida. Crea una nueva en Huddle Gamers (Ajustes > Servidores de juego) y ponla en huddle_clave.",
    sin_clave = "[huddle] Falta la clave. Añade set huddle_clave \"...\" a server.cfg.",
    url_mala = "[huddle] huddle_url tiene que empezar por https://.",
    sin_permiso_ace = "[huddle] El recurso no puede cambiar grupos ACE. Añade a server.cfg: add_ace resource.{recurso} command.add_principal allow y add_ace resource.{recurso} command.remove_principal allow.",
    sin_huddle_rp = "[huddle] Los avisos en el chat necesitan el ayudante Huddle RP. Instálalo en Huddle Gamers: Ajustes > Servidores de juego.",
    verificar_pendiente = "[huddle] Este servidor aún no está verificado. Pon en server.cfg la línea sets huddle_verificacion que te da Huddle Gamers, reinicia y pulsa «Comprobar» en Ajustes > Servidores de juego. Mientras tanto, el recurso deja entrar a todos sin comprobar nada.",
    verificar_perdida = "[huddle] Este servidor ha dejado de estar verificado en Huddle Gamers. Vuelve a poner la línea sets huddle_verificacion en server.cfg y pulsa «Comprobar». Mientras tanto, el recurso deja entrar a todos sin comprobar nada.",
    quitado = "[huddle] Este servidor ya no está en ninguna comunidad de Huddle. Su dueño debe añadirlo otra vez y verificarlo.",
    orden_rechazada = "[huddle] Orden de Huddle rechazada ({tipo}: {motivo}). No se ha hecho nada.",
    enlace_sin_ws = "[huddle] Este servidor no puede abrir el enlace permanente con Huddle; el recurso sigue por HTTPS.",
    aviso_titulo = "Este servidor usa Huddle Gamers",
    aviso_texto = "{servidor} usa Huddle Gamers para su staff. Al entrar guardamos una ficha con tu nombre en el juego, huellas de tus identificadores y de tu equipo (nunca la IP) y la fecha de tu primera y última visita; se borra un año después de tu última visita. Mientras juegas, el staff ve tu nombre, ping y tiempo conectado; eso no se guarda. Los avisos, sanciones y reportes se guardan un tiempo limitado. Responsable: {comunidad}. Escribe /privacidad para ver más o borrar tu ficha.",
    aviso_entendido = "Entendido",
    priv_mas = "Más información: huddlegamers.com/privacidad#fivem. Para borrar tu ficha, escribe /privacidad borrar.",
    priv_codigo = "Tu código para borrar tu ficha: {codigo}. Úsalo en huddlegamers.com/privacidad/fivem antes de 30 minutos.",
    priv_sin_ficha = "Este servidor no guarda ninguna ficha tuya ahora mismo.",
    priv_espera = "Ahora no se puede pedir el código. Prueba dentro de unos minutos.",
    priv_sin_enlace = "Ahora mismo el servidor no está conectado con Huddle Gamers. Prueba dentro de unos minutos.",
    priv_apagado = "Este servidor no usa las herramientas de staff de Huddle Gamers.",
    staff_mensaje = "Mensaje del staff",
    staff_aviso = "Aviso del staff",
    staff_entendido = "Pulsa E para decir «Entendido»",
    staff_expulsado = "El staff te ha expulsado del servidor: {motivo}",
    staff_congelado = "El staff te ha congelado. Espera sus indicaciones.",
    staff_consola = "[huddle] {por} · {orden} · #{f} {nombre}{motivo}",
    orden_mensaje = "mensaje",
    orden_avisar = "aviso",
    orden_expulsar = "expulsión",
    orden_revivir = "revivir",
    orden_congelar = "congelar",
    orden_descongelar = "descongelar"
  },
  en = {
    comprobando = "Huddle Gamers: checking your account…",
    sin_licencia = "We couldn't read your Rockstar license. Close FiveM, open it again and reconnect.",
    codigo_titulo = "Link your account with Huddle Gamers",
    codigo_pasos = "1. Open Huddle Gamers and go to the {comunidad} community.\n2. In the sidebar, open the server menu (right-click or long-press it in “Right now”) or go to “FiveM servers”, and choose “Link game account”.\n3. Paste this code:",
    codigo_caduca = "The code works for {min} min. This screen updates by itself once you paste it.",
    codigo_opcional = "Linking is optional on this server.",
    codigo_comprobar = "I've pasted it",
    codigo_saltar = "Join without linking",
    codigo_caducado = "The code has expired. Reconnect to get a new one.",
    fuera_no_miembro = "To join, you need to be in the {comunidad} community on Huddle Gamers. Join it and reconnect.",
    fuera_sin_rol = "This server has an allowlist: you need the access role in the {comunidad} community on Huddle Gamers. Ask the staff for it.",
    fuera_espera = "Too many people are connecting at once. Wait a minute and reconnect.",
    fuera_sin_huddle = "Huddle Gamers isn't responding and you're not on the last saved list. Try again in a few minutes.",
    cola_titulo = "You're in the queue",
    cola_puesto = "Position {puesto} of {total}",
    cola_prioridad = "You have priority thanks to your Huddle Gamers role.",
    cola_espera = "You'll join as soon as a slot opens. Don't close FiveM.",
    clave_mala = "[huddle] The key isn't valid. Create a new one in Huddle Gamers (Settings > Game servers) and put it in huddle_clave.",
    sin_clave = "[huddle] The key is missing. Add set huddle_clave \"...\" to server.cfg.",
    url_mala = "[huddle] huddle_url must start with https://.",
    sin_permiso_ace = "[huddle] The resource can't change ACE groups. Add to server.cfg: add_ace resource.{recurso} command.add_principal allow and add_ace resource.{recurso} command.remove_principal allow.",
    sin_huddle_rp = "[huddle] Chat notices need the Huddle RP helper. Install it in Huddle Gamers: Settings > Game servers.",
    verificar_pendiente = "[huddle] This server isn't verified yet. Add the sets huddle_verificacion line Huddle Gamers gives you to server.cfg, restart and press \"Check\" in Settings > Game servers. Until then, the resource lets everyone in without checking anything.",
    verificar_perdida = "[huddle] This server is no longer verified on Huddle Gamers. Put the sets huddle_verificacion line back in server.cfg and press \"Check\". Until then, the resource lets everyone in without checking anything.",
    quitado = "[huddle] This server is no longer in any Huddle community. Its owner must add it again and verify it.",
    orden_rechazada = "[huddle] Huddle order rejected ({tipo}: {motivo}). Nothing was done.",
    enlace_sin_ws = "[huddle] This server cannot open the live link with Huddle; the resource keeps using HTTPS.",
    aviso_titulo = "This server uses Huddle Gamers",
    aviso_texto = "{servidor} uses Huddle Gamers for its staff. When you join we keep a record with your in-game name, fingerprints of your identifiers and device (never your IP) and the dates of your first and last visit; it's deleted one year after your last visit. While you play, staff can see your name, ping and time connected; that isn't stored. Warnings, sanctions and reports are kept for a limited time. Controller: {comunidad}. Type /privacy to learn more or delete your record.",
    aviso_entendido = "Got it",
    priv_mas = "More information: huddlegamers.com/en/privacidad#fivem. To delete your record, type /privacy delete.",
    priv_codigo = "Your code to delete your record: {codigo}. Use it at huddlegamers.com/en/privacidad/fivem within 30 minutes.",
    priv_sin_ficha = "This server doesn't keep any record about you right now.",
    priv_espera = "You can't ask for the code right now. Try again in a few minutes.",
    priv_sin_enlace = "The server isn't connected to Huddle Gamers right now. Try again in a few minutes.",
    priv_apagado = "This server doesn't use Huddle Gamers staff tools.",
    staff_mensaje = "Message from staff",
    staff_aviso = "Warning from staff",
    staff_entendido = "Press E to say \"Got it\"",
    staff_expulsado = "Staff removed you from the server: {motivo}",
    staff_congelado = "Staff has frozen you. Wait for their instructions.",
    staff_consola = "[huddle] {por} · {orden} · #{f} {nombre}{motivo}",
    orden_mensaje = "message",
    orden_avisar = "warning",
    orden_expulsar = "removal",
    orden_revivir = "revive",
    orden_congelar = "freeze",
    orden_descongelar = "unfreeze"
  }
}

function Huddle.textos(idioma)
  local tabla = TEXTOS[idioma] or TEXTOS.es
  return function(clave, datos)
    local texto = tabla[clave] or TEXTOS.es[clave] or clave
    if datos then
      texto = texto:gsub("{(%w+)}", function(k)
        local v = datos[k]
        return v ~= nil and tostring(v) or "{" .. k .. "}"
      end)
    end
    return texto
  end
end
