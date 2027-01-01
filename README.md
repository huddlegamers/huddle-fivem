# Recurso «huddle» para servidores de FiveM

[English](README.en.md)

**Guía completa, de principio a fin:** https://huddlegamers.com/ayuda/fivem/paso-a-paso

- [server.cfg de ejemplo para ESX, QBCore, Qbox y sin marco](https://huddlegamers.com/ayuda/fivem/server-cfg)
- [Todos los ajustes (convars)](https://huddlegamers.com/ayuda/fivem/convars)
- [Comprobación final y mensajes de la consola](https://huddlegamers.com/ayuda/fivem/comprobar-y-consola)
- [Recursos del servidor: encenderlo, protegidos y resultados](https://huddlegamers.com/ayuda/fivem/recursos-del-servidor)
- [Rendimiento del servidor: si va bien o mal, y qué hacer](https://huddlegamers.com/ayuda/fivem/rendimiento-del-servidor)
- [Reportes desde el juego](https://huddlegamers.com/ayuda/fivem/reportes)
- [Apelaciones](https://huddlegamers.com/ayuda/fivem/apelaciones)
- [Anuncios](https://huddlegamers.com/ayuda/fivem/anuncios)
- [Actualización automática](https://huddlegamers.com/ayuda/fivem/actualizacion-automatica)

Recurso de servidor, en Lua y de código abierto, que conecta tu servidor de FiveM con tu comunidad de Huddle Gamers. Con él:

- **Vincular la cuenta del juego.** Quien conecta sin tener la cuenta vinculada ve un código en la pantalla de conexión y lo pega en Huddle Gamers. Si ya vinculó su cuenta de Cfx.re en Huddle, es miembro de tu comunidad y ha encendido «Que los servidores de FiveM de mis comunidades me reconozcan» (viene apagado; enseñar la cuenta en el perfil no basta), entra sin código. Si lo apaga, desvincula Cfx.re o sale de tu comunidad, Huddle borra al momento esos vínculos y vuelve a pedirle el código. El vínculo vale para los servidores de tu comunidad, no para los de otras: así ningún servidor puede hacerse pasar por alguien en otra comunidad.
- **Lista blanca por rol.** Solo entra quien tiene el rol que elijas en la comunidad. Quien no, recibe un mensaje que le dice qué le falta.
- **Si Huddle no responde**, el recurso usa la última lista buena guardada (firmada por Huddle). Esa lista solo incluye a quien ya ha entrado alguna vez en **ese** servidor con la cuenta vinculada: un miembro con el rol que nunca ha entrado no podrá entrar hasta que Huddle vuelva. El staff que esté en la lista entra siempre, aunque la lista haya caducado.
- **Roles a grupos ACE.** Cada rol de Huddle puede dar un grupo del juego (`group.hg_policia`, `group.hg_ems`…). Si cambias el rol de alguien en Huddle, el grupo cambia en unos 10 segundos (unos 2 minutos con el enlace permanente), sin que tenga que reconectar.
- **Cola con prioridad por rol**, con plazas reservadas para el staff y prioridad unos minutos para quien se cae.
- **Cuenta atrás del reinicio de txAdmin** en el lateral de la comunidad en Huddle.
- **Puesto de staff (desde la 1.4.0).** Si el dueño de la comunidad lo enciende en Huddle, el staff ve en directo quién está jugando (nombre, número, ping, tiempo de esta sesión y si tiene la cuenta vinculada), abre la ficha de cada jugador y puede mandarle un mensaje, avisarle, expulsarle, revivirle o congelarle desde Huddle.
- **Sanciones (desde la 1.5.0).** El staff suspende desde Huddle, con motivo, duración y pruebas. El recurso guarda la lista firmada y la aplica al conectar, también si Huddle no responde.
- **Reportes desde el juego (desde la 1.14.0).** Quien juega escribe `/reporte` y qué ha pasado, y le llega al staff a Huddle, con dónde estaba y quién había cerca. La respuesta del staff sale en el juego.
- **Apelaciones (desde la 1.14.0).** Quien está suspendido ve en la pantalla de conexión un código de un solo uso para apelar en huddlegamers.com/apelar. Lo resuelve otra persona del staff y el resultado llega al juego al momento.
- **Mapa en directo (desde la 1.6.0).** Si lo enciendes, el staff con permiso ve en Huddle dónde está cada jugador mientras lo mira. Apagado de serie. Ninguna posición se guarda. Desde la 1.7.0, las calles se dibujan con el tráfico del propio juego. Desde la 1.10.0, el servidor puede avisar de lo que pasa en las zonas que elijas.
- **Recursos del servidor (desde la 1.11.0).** El dueño de la comunidad ve en Huddle los recursos del servidor y puede arrancarlos, pararlos y reiniciarlos. Apagado de serie.
- **Anuncios (desde la 1.16.0).** El staff escribe un anuncio en Huddle y lo ven todos los que están jugando, en una banda arriba y en el chat. Con `/anuncio`, publica en un canal de la comunidad desde el juego.
- **Rendimiento del servidor (desde la 1.15.0).** En Huddle ves si tu servidor va bien, regular o mal, y qué hacer. Desde la 1.17.0, también los atascos, los errores, qué recurso gasta más y un historial de un año. Apagado de serie.
- **Actualización automática (desde la 1.9.0).** Las versiones nuevas del recurso se instalan solas, con dos firmas que comprueba tu servidor. Viene encendida y se puede apagar.
- **Avisos en el chat con Huddle RP.** Los avisos de txAdmin (reinicio programado o cancelado, apagado, sanciones, expulsiones, avisos y anuncios) y las entradas y salidas del servidor, agrupadas cada 2 minutos, salen en los canales que elijas de tu comunidad.

Huddle Gamers es una herramienta para tu comunidad: el recurso no vende ventajas, no pone anuncios en el juego y no cobra por la lista blanca ni por la prioridad en la cola, que solo dependen de los roles que das tú. Huddle+ no da nada dentro de FiveM. Si cobras algo en tu servidor, sigue las normas de Cfx.re para creadores: nada de vender ventajas ni de poner anuncios o patrocinios dentro del juego.

## Cómo funciona

El recurso se conecta **él** a Huddle Gamers por HTTPS (`PerformHttpRequest`), con una clave de tu comunidad. Huddle nunca se conecta a tu servidor, así que no hay que abrir puertos ni choca con los límites de FXServer. Las peticiones se agrupan: como mucho una por segundo, con todas las conexiones nuevas de ese segundo, más un latido cada 10 segundos con los jugadores vinculados y una lista firmada cada 10 minutos.

**Enlace permanente (desde la 1.3.0).** Si el servidor está verificado, el recurso abre además un WebSocket saliente con Huddle (`enlace.js`). Para abrirlo pide por HTTPS, con la clave, un billete de un solo uso que vale 30 segundos y lo manda en la cabecera `Authorization` del WebSocket: ni la clave ni el billete van en la dirección. Usa Node 22 (`node_version "22"` en el `fxmanifest.lua`). Si Huddle le pide que espere (`espera`), retrasa el envío; si cierra con 4008 (demasiados mensajes seguidos) vuelve a intentarlo pasado al menos un minuto, y con 4029 (tope del día) pasada al menos una hora. Contra un Huddle sin enlace, lo vuelve a probar a los 5, 10, 20 y 40 minutos y luego cada hora. Por el enlace van las conexiones nuevas al momento y el latido cada 60 segundos, solo si algo cambió (con un repaso cada 2 minutos). Desde la 1.8.1 va también cuánta gente hay dentro y cuánta cabe, solo los dos números: al cambiar, como mucho cada 5 segundos, con un repaso cada minuto. El «sigo aquí» es el `ping` del propio protocolo cada 30 segundos. Si el enlace se cae, el recurso vuelve solo al HTTPS de siempre en menos de 15 segundos y lo intenta otra vez con esperas crecientes. Con `set huddle_enlace http` no se abre nunca. Por el enlace llegan también las órdenes de Huddle, firmadas, con 30 segundos de vida y comprobadas en el recurso. Desde la 1.4.0 se firman con una clave de órdenes que Huddle le da al recurso al abrir el enlace (sale de un secreto de Huddle y de la huella de tu clave): ni la clave ni lo que Huddle guarda de ella bastan para inventar una orden. El cliente WebSocket es una copia sin cambios de [`ws`](https://github.com/websockets/ws) 8.22.0 (MIT) en `vendor/ws`.

## Instalación

1. En Huddle Gamers, abre tu comunidad y, si aún no está, añade tu servidor con **Añadir servidor FiveM**, arriba del lateral (solo el dueño de la comunidad, con la verificación en dos pasos activada). En la ventana del servidor, entra en **Recurso y claves**. Pulsa **Crear la clave del recurso** y copia la línea que te enseña. Solo se enseña una vez.
2. Descarga el zip de la última versión en https://github.com/huddlegamers/huddle-fivem/releases/latest, descomprímelo y copia la carpeta `[huddle]`, con los corchetes, dentro de `resources` en tu servidor. Trae dos recursos: `huddle` y `huddle_actualizador`. Usa siempre ese zip y no **Code > Download ZIP**: el código suelto no trae la lista de ficheros que hace falta para actualizarse.
   Si ya tenías una versión anterior a la 1.9.0, borra antes la carpeta `huddle` vieja y quita de `server.cfg` el `ensure huddle` y las dos líneas `add_ace resource.huddle …`. La clave no cambia. Es la última vez que cambias la carpeta a mano.
3. Añade a `server.cfg`:

```cfg
set huddle_clave "hgfx.…"
sets huddle_verificacion "hgv-…"
exec @huddle_actualizador/huddle.cfg
```

Si tu servidor ya funciona, quita la cola de tu marco: con QBCore, saca la carpeta `resources/[standalone]/connectqueue` fuera de `resources` y pon `#` delante de `ensure hardcap`, y con Qbox, busca `set qbx:enableQueue "true"` y cambia `true` por `false` ahí mismo. Si no, chocan con la cola de Huddle: desde la 1.12.0, el recurso lo dice en la consola. El bloque de cada marco y su `server.cfg` entero están en la [guía](https://huddlegamers.com/ayuda/fivem/server-cfg).

La línea `exec` arranca los dos recursos y les da los permisos justos: a `huddle`, poner y quitar grupos ACE; a `huddle_actualizador`, refrescar la lista de recursos y escribir en la carpeta `huddle`, en ninguna otra. Va después de tu marco (ESX, QBCore o Qbox) y de todos los ajustes `set huddle_…`. No pongas además `ensure huddle` ni `ensure [huddle]`: `huddle` arrancaría antes de tener sus permisos.

Usa `set`, nunca `setr` ni `sets`, para la clave: así no se envía a los jugadores ni sale en la lista de servidores. La línea de verificación, en cambio, va con `sets`, porque tiene que salir en los datos públicos del servidor; no es secreta y la puedes dejar a la vista.

4. Reinicia el servidor entero. En Huddle, «Estado y primera configuración» pasará a «Conectado» en unos segundos. Pulsa **Comprobar** en «Propiedad y verificación»: la consola dirá «Servidor verificado y enlace con Huddle Gamers abierto».

## Actualización automática (desde la 1.9.0)

El recurso `huddle_actualizador` instala solo las versiones nuevas de `huddle`. Viene encendido y no tienes que hacer nada.

- **Cuándo:** pregunta a Huddle al arrancar, cada hora y cuando Huddle le avisa. Espera a que no haya nadie entrando ni en la cola, 10 minutos como mucho, y reinicia solo el recurso `huddle`. Quien está jugando no se desconecta. Quien estaba entrando vuelve a su sitio de la cola.
- **Qué comprueba antes de escribir:** dos firmas, la de quien construye la versión y la de quien la aprueba con la huella en su móvil. Las comprueba tu servidor con las claves de `llaves.json`, no Huddle: sin las dos no se instala nada, aunque alguien entrase en Huddle. También comprueba que la versión es más nueva, que no ha caducado y que cada fichero es el firmado.
- **Si sale mal:** guarda antes una copia. Si la versión nueva no arranca o no consigue hablar con Huddle, vuelve sola a la anterior. Solo si la nueva funciona pero no consigue hablar con Huddle, y la anterior ya no se permite por seguridad, se queda la nueva y se pone la siguiente cuando salga. Te avisamos en Huddle.
- **Si has cambiado ficheros de `huddle`:** no los pisa. En Huddle eliges **Actualizar y guardar una copia de mis cambios**, y la copia queda en `huddle_actualizador/cambiados`.
- **Cuántas al día:** para si en 24 horas fallan o se deshacen 3 versiones, o si se ponen 10 que van bien, y sigue solo al pasar ese tiempo. Es así desde la versión 1.1.0 de `huddle_actualizador`; las anteriores paraban a las 3, fueran bien o mal. El ayudante no se actualiza a sí mismo: para tener la nueva, copia una vez `[huddle]` del zip.
- **Si Huddle no responde:** no pasa nada, tu servidor sigue con la versión que tiene. Si acababa de poner una nueva, espera a que Huddle vuelva para darla por buena.

Para apagarla, en Huddle, **Recurso y claves > Actualización automática**, o en el propio servidor: deja en `server.cfg` una sola línea `set huddle_actualizar 0`, antes de la línea `exec`. La del servidor manda sobre la de Huddle.

**Si paras `huddle` con `stop huddle`** mientras se prueba una versión, el ayudante no lo arranca: repone los ficheros de la anterior y lo vuelve a intentar cuando `huddle` esté en marcha. **Si copias tú otra versión** de `[huddle]` encima, la respeta y sigue desde ella.

**Volver atrás a mano:** para el servidor, pon `set huddle_actualizar 0`, cambia la carpeta `[huddle]` por la del zip de la versión que quieras y enciende el servidor. Cuando quieras volver a recibir versiones, quita esa línea.

El ayudante no se actualiza a sí mismo ni toca `huddle.cfg`, `server.cfg` ni otros recursos. Si algún día hace falta cambiarlo, lo dirán las notas de la versión.

## Verificación de propiedad (desde la 1.2.0)

Huddle solo enlaza un servidor con una comunidad si su dueño demuestra que es suyo, con dos pruebas:

1. **La línea en `server.cfg`.** Huddle te da un testigo (`hgv-` y 20 letras y números). Con `sets huddle_verificacion "hgv-…"` sale en la lista de Cfx.re y en `/info.json`, y Huddle lo lee allí. Déjala puesta: se comprueba cada día.
2. **El recurso en el mismo servidor.** El recurso lee su propia convar `huddle_verificacion` y la manda en cada latido por su enlace con la clave. Si coincide con la del listado, la clave, el código y la configuración son del mismo servidor.

Con el sello **Verificado con Cfx.re**, además, la cuenta de Cfx.re que registró el servidor es la del dueño de la comunidad.

Mientras el servidor no está verificado, el recurso no comprueba nada: deja entrar a todos y escribe en la consola «Este servidor aún no está verificado». Si se quita el servidor de la comunidad, el recurso escribe «Este servidor ya no está en ninguna comunidad de Huddle», deja de llamar a Huddle y también deja entrar a todos.

## Puesto de staff (desde la 1.4.0)

Se enciende en Huddle, no en `server.cfg`: en la ventana del servidor, **Recurso y claves > Puesto de staff**, el dueño de la comunidad acepta el encargo de tratamiento y pulsa **Encender el puesto de staff**. Quien tenga en Huddle el permiso **Ver el puesto de staff** ve la lista de jugadores y sus fichas; con **Moderar en el servidor** puede además actuar. Mientras nadie del staff mira, el recurso no manda la lista.

- **Órdenes**, siempre a una sola persona: mensaje en pantalla y en el chat, aviso que hay que aceptar con «Entendido» (tecla E), expulsión con motivo, revivir y congelar o descongelar. Revivir usa el recurso de ambulancias de tu marco (`esx_ambulancejob`, `qb-ambulancejob` o `qbx_medical`); sin él no se ofrece. Congelar necesita OneSync. Cada orden deja una línea en la consola (`[huddle] Rafa · expulsión · #12 Moli: motivo`), así que también queda en los registros de txAdmin.
- **Script de cliente.** La 1.4.0 trae `cliente.lua`, sin NUI, que solo enseña los mensajes y avisos del staff y mantiene congelado a quien se congela. No lee nada del equipo del jugador.
- **Aviso al entrar.** La primera vez que alguien entra con el puesto encendido, la pantalla de conexión le enseña qué guarda el servidor, con el botón **Entendido** (como mucho 20 segundos; después sigue sola). El recurso recuerda en su `KVP` que lo vio, por huella de la licencia, y vuelve a enseñarlo si cambia el texto. Esa marca lleva el día y se borra sola si la persona no vuelve en un año. Dilo también en las normas de tu servidor.
- **`/privacidad`** (o `/privacy`) enseña ese texto y el enlace a la política. **`/privacidad borrar`** (o `/privacy delete`) da al jugador un código de 30 minutos para borrar su ficha en huddlegamers.com/privacidad/fivem, sin cuenta y sin dar más datos. Recibirás un aviso de cada borrado.

## Vincular con un número (desde la 1.7.0)

Quien pulsa «Entrar» en Huddle y conecta en los cinco minutos siguientes ve un número de dos cifras en la pantalla de conexión y lo elige en Huddle, sin copiar el código. Quien tiene permisos en el servidor lo escribe. Solo hay un intento por conexión; el código sigue debajo y es lo único que sale si fallan, si conectan más de dos personas a la vez o si nadie ha pulsado «Entrar».

Acertar el número no vincula todavía. El recurso enseña «Vas a entrar como {nombre} (@usuario) en Huddle Gamers» y espera: solo «Sí, soy yo» crea el vínculo. Con «No soy yo», al desconectar o si caduca, no se vincula nada y queda el código. La pregunta por el número sale solo con una o dos personas conectando a la vez; con más, Huddle lo explica y manda al código.

Un vínculo hecho con el número da la entrada, la lista blanca y la cola, pero no el puesto de staff ni grupos ACE. Si esa persona recibe después permisos en la comunidad, el recurso se lo dice en la tarjeta de conexión y, si ya está jugando, una sola vez en su chat: tiene que confirmar que es ella con el número escrito o con el código.

**Quitar un vínculo desde el juego.** Quien juega escribe `/huddle desvincular` en el chat y se borra, sin límite de tiempo, el vínculo hecho con el número de su propia cuenta del juego. El servidor usa la licencia de quien escribe, así que nadie puede quitar el de otra persona. Los vínculos hechos con el código o con Cfx.re se quitan en Huddle.

## Sanciones (desde la 1.5.0)

Van con el puesto de staff: no hay que tocar `server.cfg`. Se ponen, se acortan y se levantan en Huddle, y siempre las decide una persona.

- **Lista firmada.** Huddle manda cada suspensión activa con su referencia, el fin, el mensaje, las huellas de la persona y una firma HMAC-SHA256 con la misma clave que las órdenes. El recurso comprueba cada firma, guarda la lista en su `KVP` y la aplica él. Si una lista llega cortada, tocada o con la sal de otro servidor, la ignora, lo dice en la consola y sigue con la última buena. Con Huddle caído, cada suspensión acaba a su hora.
- **Al conectar**, antes de la lista blanca y de la cola, compara las huellas de quien entra. Si coincide un identificador o la cuenta de Huddle, no entra y ve el motivo, el fin y la referencia; sus huellas nuevas se añaden a la suspensión. Si solo coinciden 2 huellas de equipo, tampoco entra, pero sus huellas no se añaden. Si coincide una sola huella de equipo, entra y el staff recibe un aviso para decidir.
- **Equipos compartidos.** El recurso cuenta las personas distintas que han coincidido con una suspensión solo por equipo, aunque no estén a la vez y aunque se reinicie el servidor. Si son más de 3, las deja entrar a todas, tanto al conectar como a las que ya juegan, y el staff las ve en Sanciones. La IP no se usa nunca.
- **A quien está dentro** lo saca al recibir la suspensión, con las mismas reglas.
- **Sin conexión con Huddle**, los avisos y las copias de txAdmin se guardan en el `KVP` (200 como mucho) y salen al volver el enlace o por HTTPS.
- **Si algo falla** al comprobar las sanciones de alguien, le deja entrar y lo apunta en la consola: un error no deja fuera a todo el servidor.
- **txAdmin.** El recurso escucha `playerBanned`, `playerWarned`, `playerKicked` y `actionRevoked` y los copia en la ficha de Huddle con el motivo y quién lo puso. Los identificadores y tokens se convierten en huellas dentro del servidor. Huddle no crea ni levanta sanciones en txAdmin: son dos listas independientes.
- Si apagas **Sanciones** o el puesto de staff, o quitas el servidor, el recurso borra la lista: las personas suspendidas pueden volver a entrar. Apagar solo **Jugadores conectados y ficha** no toca las sanciones.

**Para actualizar desde la 1.4.0**, sigue los pasos de la instalación y reinicia el servidor. Con la 1.4.0, Huddle no deja sancionar; todo lo demás sigue igual.

## Apelaciones (desde la 1.14.0)

Van con las sanciones: no hay nada que encender ni líneas nuevas en `server.cfg`.

- **El código.** Al rechazar a alguien suspendido, el recurso pide a Huddle un código de 8 caracteres y lo enseña en una tarjeta. Vale 30 minutos y una sola vez, y la tarjeta avisa de no enseñarlo. Con él se ve solo esa sanción. Un código nuevo anula el anterior; al usarlo desde otra cuenta de Huddle, la que entró antes con un código deja de ver la sanción y no puede apelar. Al servidor de Huddle solo viajan huellas, y Huddle guarda el código como huella.
- **A quién le sale.** A quien coincide por un identificador o por su cuenta de Huddle. Si coincide solo por el equipo, no: la sanción puede ser de otra persona.
- **Si ya hay una apelación.** Si la envió una cuenta de Huddle sin vincular al juego, la tarjeta sigue dando código hasta que se revise: quien la envió entra con él desde la misma cuenta y no pierde nada; quien no, la cambia por la suya, una vez. Si ya se cambió, la tarjeta lo dice y pide avisar al staff con la referencia. Al revisarse, los códigos sin usar dejan de valer. Si la envió la cuenta vinculada, dice que está pendiente.
- **Topes.** 6 códigos por sanción y 120 por servidor cada hora. Reconectar enseña el mismo mientras le queden más de 5 minutos.
- **Sin el enlace permanente** (con `huddle_enlace http`, o si Huddle no responde en 4 segundos), sale el motivo sin código y se le dice que vuelva a conectar más tarde. Con la cuenta vinculada puede apelar desde Huddle.
- **El resultado.** Si se levanta, entra al volver a conectar; si se acorta, ve la fecha nueva; si se mantiene, la tarjeta lo dice, también con Huddle caído.

**Para actualizar desde la 1.12.0** no hay que cambiar nada. Las versiones anteriores siguen aplicando las sanciones, pero no enseñan el código.

## Reportes desde el juego (desde la 1.14.0)

Van con el puesto de staff: se encienden con él y se apagan en **Lista blanca y roles**, en **/reporte desde el juego**.

- **Enviar.** `/reporte` o `/report` y qué ha pasado. Si va de alguien, su número con `#`: `/reporte #12 embiste coches`. Uno cada 2 minutos, 3 sin cerrar por persona y 200 por servidor.
- **Qué lleva.** Quién lo envía, el texto, la hora, dónde estaba y quién había a menos de 30 metros en la misma instancia. La posición necesita OneSync. Sin captura de pantalla.
- **Si no llega,** el jugador lo sabe: sin conexión con Huddle, el juego dice que no se ha enviado y no gasta su turno.
- **Quien se acaba de ir** se recuerda 24 horas (1.000 personas como mucho) por su número, también después de un `restart` del recurso. Al reiniciar el servidor los números vuelven a empezar: en cuanto alguien estrena un número, el anterior se olvida. Para distinguirlo, el recurso pone al arrancar la convar `huddle_arranque`; no la escribas tú.
- **La respuesta del staff** sale en pantalla y en el chat. Si ya se fue, al volver a entrar en las 24 horas siguientes.
- **Otro recurso con el mismo comando.** Huddle no se lo quita: usa el que quede libre y lo dice en la consola. Para elegir otro nombre:

```cfg
set huddle_reporte "avisar"
```

- **Instantánea del movimiento.** Apagada de serie. Guarda en cada reporte 2 minutos de movimiento de quien reporta y de quien estuvo a menos de 100 metros. Necesita el mapa, que el dueño la encienda en **Reportes** y esta línea:

```cfg
set huddle_mapa_instantanea 1
```

Mientras esté encendida, el servidor guarda en su memoria las posiciones de los últimos 2 minutos. No salen de ahí si nadie reporta. El aviso al entrar se lo dice a los jugadores.

- **Si alguien de tu staff sale en un reporte,** Huddle le oculta quién lo envió, con [las condiciones de la guía](https://huddlegamers.com/ayuda/fivem/reportes#quien).

## Anuncios (desde la 1.16.0)

- **De Huddle al juego.** Botón **Anunciar** en la ventana del servidor, para quien tenga el permiso **Anunciar en el servidor**. Hasta 180 caracteres. **Aviso**: 8 segundos. **Urgente**: 12 segundos, en rojo y con sonido. Uno por minuto y 20 por hora en cada servidor.
- **Quién lo ve.** Todos los que están jugando, en una banda arriba y en el chat. Quien está cargando lo ve al terminar, si no han pasado 2 minutos. Con el menú del juego abierto, la banda espera hasta 5 minutos.
- **Con txAdmin.** Sus anuncios los sigue enseñando txAdmin; Huddle no los repite en pantalla. Si txAdmin acaba de anunciar algo, el de Huddle espera 10 segundos.
- **El texto** sale tal cual en el chat. En la banda se quitan los emojis, que la letra del juego no tiene, y se cambian `~` y `<`, que el juego usa para dar formato.
- **Del juego a Huddle.** `/anuncio` o `/announce` y el texto: lo publica Huddle RP en el canal que elija el dueño en **Avisos y canales**, siempre firmado con el nombre del juego. 10 por hora. Lo usa quien tenga el grupo ACE elegido allí o el permiso `huddle.anuncio`:

```cfg
add_ace group.admin huddle.anuncio allow
```

- **Otro recurso con el mismo comando.** Huddle no se lo quita: usa el que quede libre y lo dice en la consola. Para elegir otro nombre:

```cfg
set huddle_anuncio "tablon"
```

## Mapa en directo (desde la 1.6.0)

Está apagado de serie y hacen falta las dos cosas: que el dueño de la comunidad, con la verificación en dos pasos activada, encienda **Mapa en directo** en Huddle, en **Lista blanca y roles**, y poner esta línea en `server.cfg` antes de la línea `exec`:

```cfg
set huddle_mapa 1
```

Necesita el puesto de staff encendido y OneSync. En Huddle lo ve quien tenga los permisos **Ver el puesto de staff** y **Ver el mapa del servidor**, 5 personas a la vez como mucho. Abrirlo, cerrarlo, seguir a alguien y consultar un área queda en el **Registro**.

- **Qué lee.** De cada jugador, su posición, su rumbo, su velocidad, el tipo de vehículo (coche, moto, aeronave o barco) y su instancia (`routing bucket`), siempre desde el servidor. `cliente.lua` no interviene en la lectura.
- **Cuándo.** Solo mientras alguien del staff mira: cada 2 segundos hasta 500 jugadores, cada 3 hasta 1.000 y cada 5 con más. A quien se sigue, cada segundo. Sin nadie mirando no sale ninguna posición, ni con las alertas de zona encendidas.
- **Cuánto cuesta.** La lectura se reparte entre ticks, 250 jugadores como mucho en cada uno. Si el servidor va justo (3 ticks de más de 100 ms en 10 segundos, o uno de más de 250), el mapa descansa 30 segundos y lo dice en Huddle.
- **Aviso al entrar.** Con `huddle_mapa 1`, el texto dice también que el staff ve la posición en el mapa, así que sale una vez más a quien ya lo había visto. A quien ya está dentro cuando se enciende, se lo enseña una vez en pantalla y en el chat.

### Herramientas del mapa

Funcionan en Huddle con cualquier versión que tenga mapa, sin ajustes nuevos en el servidor:

- **Calor ahora**: dónde hay 3 personas o más juntas en este momento.
- **Ver quién hay en un área**: cuenta y enseña a quien está ahora dentro del rectángulo que dibujas. En el Registro queda la zona y cuántas personas, sin nombres.
- **Medir**: los metros en línea recta y el rumbo entre dos puntos.
- **Altura**: bajo tierra, a pie de calle, en alto o en el aire. Se calcula con las calles del plano trazado (1.7.0); donde aún no hay calles, no se sabe.
- **Rebobinar**: lo que ha pasado desde que abriste el mapa, 10 minutos como mucho. Está solo en la memoria de tu navegador y se borra al cerrar el mapa.

### Alertas de zona (desde la 1.10.0)

El servidor avisa cuando pasa algo en una zona, aunque nadie esté mirando el mapa. Están apagadas de serie y hacen falta las dos cosas: que el dueño encienda **Vigilar estas zonas aunque nadie esté mirando** en Huddle, en **Reglas de las alertas**, debajo del mapa, y poner esta línea en `server.cfg` junto a la del mapa, antes de la línea `exec`:

```cfg
set huddle_mapa 1
set huddle_mapa_alertas 1
```

- **Qué vigila.** Más de N personas en la zona, alguien que entra (con horario, si quieres), un vehículo a más de X km/h o alguien en una aeronave en marcha. Hasta 4 reglas por zona y 16 en todo el servidor.
- **Dónde se mira.** En tu servidor, cada 2 segundos (cada 3 o 5 con mucha gente), y se queda en su memoria. Cuentan los jugadores que salen en el plano, incluido el staff.
- **Qué manda.** Solo si salta una regla, y una vez por zona y minuto como mucho: qué regla es, cuántas personas la cumplen y el nombre en el juego y el número de hasta 10. Ninguna coordenada.
- **Qué guarda Huddle.** Esa alerta, 7 días a la vista y 8 como mucho. Sale en **Alertas de zona**, al lado del mapa. No manda mensajes al chat ni al móvil, y no sanciona a nadie.
- **Aviso al entrar.** Con `huddle_mapa_alertas 1`, el texto dice también que el servidor puede vigilar zonas y cuánto se guarda. A quien ya está dentro se lo enseña una vez.

### Plano trazado (desde la 1.7.0)

Con el mapa encendido, el recurso dibuja las calles de tu servidor a partir del **tráfico del juego**, no de los jugadores ni de imágenes del juego.

- **Qué lee.** Cada 5 segundos mira los coches, motos y peatones que crea el juego y se están moviendo. Descarta a los jugadores, los vehículos en los que va alguien (por eso mira en qué vehículo va cada jugador, sin guardarlo ni mandarlo), los aparcados, lo que crean los scripts y las demás instancias. De cada uno apunta solo la celda de 10 metros, la altura y si es coche o peatón.
- **Qué manda.** Una vez por hora (cada 6 en modo ahorro), un lote con esas celdas y sus cuentas, de 160 KB como mucho, y lo olvida. No lleva nombres, identificadores ni nada que diga quién jugaba.
- **Cuánto cuesta.** Se reparte entre ticks: 500 entidades como mucho en cada uno y 4.000 por muestra; con más, se turnan. Si el servidor va justo, también descansa.
- **Cuándo se ve.** Una celda sale en el plano cuando se ha visto tráfico en ella en **3 horas distintas**, y el plano cambia **una vez al día**: lo que llega a 3 hoy se ve mañana. Un viaje suelto no se ve. Lo que no llega a 3 no se enseña de ninguna forma y Huddle lo borra a los 30 días como mucho.
- **Qué se puede intuir.** El juego solo crea tráfico alrededor de los jugadores. En un servidor con una o dos personas, el plano deja intuir al staff las zonas a las que van siempre; nunca quién, a qué hora ni en qué orden.
- **Qué esperar.** Tarda. Los primeros días solo se ve la rejilla, y en modo ahorro tarda más, porque cada lote de 6 horas cuenta como una. Si tu servidor quita los coches y peatones del juego, no hay calles que dibujar.
- **Empezar de cero.** El dueño puede pulsar **Borrar el plano** en Huddle, en **Zonas del servidor**, debajo del mapa. Se borra también lo que aún no se enseña y lo que el recurso llevaba apuntado en esa hora. Al quitar el servidor de Huddle o traspasarlo a otra comunidad, se borra solo.

**Para actualizar desde la 1.5.0 o la 1.6.0**, sigue los pasos de la instalación y reinicia el servidor; no hay ajustes nuevos. Con la 1.6.0 el mapa sigue funcionando con la rejilla; la capa de paso que mandaba esa versión ya no se usa y Huddle la descarta. Con una versión anterior, Huddle dice que el mapa necesita la 1.6.0 y todo lo demás sigue igual.

### Tu propio mapa (desde la 1.8.0)

En Huddle puedes poner como base del mapa una imagen o unos mosaicos **que ya tengas en tu web**. Huddle no los descarga ni los guarda: los pide el navegador de tu staff a tu web. Solo lo configura el dueño de la comunidad, con la verificación en dos pasos.

- **Calibrar desde el juego.** Con la ventana de calibración abierta en Huddle, ve a un sitio fácil de reconocer y escribe `/huddle_punto 1` en el chat (después `2` y, si quieres, `3`). Tu posición X, Y pasa a la tabla de Huddle; después marca ese mismo sitio en tu imagen.
- **Quién puede.** Solo el dueño, con su cuenta del juego vinculada y mientras calibra. A cualquier otra persona el comando le contesta que no le sirve y no sale nada del servidor.
- **Qué manda.** El número del punto, X, Y, tu número en el servidor y una huella de tu licencia para comprobar que eres tú. Nada más, y solo cuando lo escribes.

**Para actualizar desde la 1.6.0 o la 1.7.0**, sigue los pasos de la instalación y reinicia el servidor; no hay ajustes nuevos. Con esas versiones tu mapa también funciona: solo tienes que escribir a mano las coordenadas.

## Recursos del servidor (desde la 1.11.0)

Está apagado de serie y solo lo usa **el dueño de la comunidad**. Hacen falta las tres cosas: la verificación en dos pasos en su cuenta, marcar **Recursos del servidor** en Huddle, en **Lista blanca y roles**, y poner estas líneas en `server.cfg`:

```cfg
set huddle_consola 1
set huddle_consola_protegidos "oxmysql,es_extended"
add_ace resource.huddle command.ensure allow
add_ace resource.huddle command.stop allow
add_ace resource.huddle command.restart allow
add_ace resource.huddle command.refresh allow
```

Sin alguna de ellas, Huddle explica cuál falta y no manda ninguna orden. Así, quien entrara en tu cuenta de Huddle no podría tocar un servidor que no las tenga.

- **Qué se ve.** En **Servidor**, cada recurso con su estado, su versión, su autor y su descripción, que salen de su `fxmanifest.lua`.
- **Qué se puede hacer.** Arrancar, parar, reiniciar y buscar recursos nuevos. No hay consola: el recurso solo acepta esas órdenes, firmadas, y un nombre que él mismo acaba de listar. Parar pide escribir el nombre y un código de la verificación en dos pasos; reiniciar, también si hay alguien jugando.
- **Qué no se puede tocar.** `huddle`, `huddle_actualizador`, `monitor` (txAdmin), los que FXServer no deja parar desde un script (`chat`, `spawnmanager`, `mapmanager`, `baseevents` y `sessionmanager`), los que pongas en `huddle_consola_protegidos` (por su nombre o por uno que ofrezcan con `provide`, como `mysql-async`) y aquellos de los que dependa uno protegido que esté en marcha. Cambia los nombres del ejemplo por los de tu base de datos y tu marco.
- **Los que dependen de otro.** Al parar un recurso, FXServer para también los que lo llevan como `dependency` en su manifiesto y no los vuelve a arrancar. Huddle te los enseña antes de confirmar y, al reiniciar, el recurso los arranca otra vez.
- **Qué ha pasado de verdad.** El recurso mira el estado después de cada orden y dice si ha arrancado, si no o si se ha parado enseguida. Al parar, nombra solo los que han caído con él, y aparte los que no estaban avisados. Si el servidor se cae a mitad de una orden, en el Registro queda «sin respuesta del servidor» en un minuto como mucho. Un recurso con un error en un script puede seguir «En marcha»: el error sale en la consola del servidor.
- **Límites.** 30 órdenes por hora en cada servidor. Las que tu servidor rechaza sin hacer nada (ya estaba en marcha, está protegido, falta un permiso…) no cuentan; las que se quedan sin respuesta, sí. Ninguna mientras se pone una versión nueva de `huddle`.
- **Qué queda apuntado.** Quién, qué recurso, cuándo y cómo ha acabado, en el **Registro**, y una línea con `[huddle]` en la consola del servidor.
- **Cuánto cuesta.** Nada si nadie tiene la pestaña abierta. Con ella abierta, el recurso repasa los estados cada 5 segundos y solo manda lo que cambia.

**Para actualizar desde la 1.10.0**, no hay que tocar nada si no quieres usarlo.

## Rendimiento del servidor (desde la 1.15.0)

En **Servidor > Salud** ves si tu servidor va bien, regular o mal. Para encenderlo:

1. Activa la verificación en dos pasos en tu cuenta de Huddle.
2. En **Lista blanca y roles**, marca **Rendimiento del servidor (sonda)**. Solo puede el dueño de la comunidad.
3. Añade esta línea a `server.cfg`, encima de las de Huddle que ya tienes, y reinicia el servidor:

```cfg
set huddle_sonda 1
```

- **Qué mide.** Los tres hilos de FXServer (leyendo `/perf/` en `127.0.0.1`), el tiempo entre ticks, la memoria del proceso y la que queda en la máquina, cuántos vehículos, peatones y objetos hay, el ping sin nombres, cuántos recursos están en marcha y siete ajustes de `server.cfg`: `sv_maxclients`, `sv_enforceGameBuild`, `onesync`, `sv_pureLevel`, `sv_endpointPrivacy`, `sv_scriptHookAllowed` y `sv_filterRequestControl`. Para saber dónde está `/perf/` lee también `netPort`.
- **Si `/perf/` tiene contraseña**, pon `set huddle_sonda_perf "usuario:contraseña"` con los mismos datos. Se usa solo en la propia máquina y no se manda a Huddle. Al empezar y cada 5 minutos prueba sin contraseña: si `/perf/` contesta, Huddle te avisa de que está abierto. No sigue redirecciones.
- **La salud solo se mide mientras alguien mira.** Para al cerrar u ocultar la pestaña y a los 10 minutos sin tocar nada. Va a trozos de 1 ms como mucho, mide lo que gasta y se frena si pasa de 0,5 ms por tick de media. Si un tick tarda más de 100 ms, para 30 segundos, aunque alguien cierre y vuelva a abrir la pestaña. Hay cosas que FXServer no deja trocear: contar cada tipo de entidad y sacar la lista de recursos. Si una tarda más de 1 ms, espera 5 minutos; si tarda más de 5 ms, no la repite hasta que se vuelva a abrir la pestaña.
- **La moderación va siempre primero.** La sonda no manda nada mientras haya lotes, sanciones o fichas por enviar, y tiene su propio cupo en Huddle. Cada persona que mira tiene además el suyo.
- **Si falla, solo se apaga ella.** A los 3 fallos se apaga, lo dice en la consola y en Huddle, y vuelve al reiniciar `huddle`. Lo demás sigue igual.
- **No ejecuta nada en la consola ni abre ficheros del servidor**, salvo si enciendes «Medir» o el registro de txAdmin, que van abajo. En las medidas no van nombres, licencias ni IP. De los errores se quitan los que reconoce. Huddle no guarda las medidas de «Salud».

### Atascos, errores, historial y medir (desde la 1.17.0)

- **Atascos.** Cuando el servidor se queda parado más de 150 ms, apunta la hora, cuánto duró y qué pasó en los 30 segundos de antes: recursos que arrancaron o se pararon, cuánta gente entró o salió y errores. Lo manda agrupado: cada minuto si alguien mira y, si no, cada 15 minutos. Huddle lo guarda 7 días.
- **Errores.** Los de la base de datos los avisa oxmysql con su evento `oxmysql:error`. Los de los scripts están en el registro de txAdmin. Para leerlo, añade `set huddle_sonda_registro "auto"`, o la ruta completa de tu `fxserver.log`. **Las versiones de FXServer de 2026 no dejan que un recurso lea ficheros fuera de su carpeta.** Si la tuya es una de ellas, Huddle lo dice y no lo vuelve a intentar. Antes de salir de tu servidor se quitan las IP, los identificadores, los correos, los enlaces, las contraseñas y las rutas de usuario que el recurso reconoce. Alguno puede escaparse, y el nombre de una persona escrito dentro de un error también. Huddle los guarda 7 días, y el dueño puede borrarlos antes.
- **Historial.** Lo enciende el dueño en **Servidor > Historial**. Cada 15 minutos resume los hilos, la memoria, los jugadores y las entidades, y manda un mensaje por hora. Si Huddle no contesta, guarda hasta un día y lo manda al volver. También apunta los reinicios y qué recursos cambian de versión. Huddle guarda 90 días por horas y 1 año por días. No lleva nombres.
- **Medir.** Dice qué recurso gasta más tiempo, con el medidor de FXServer. Lo pide el dueño, con la verificación en dos pasos, como mucho una vez cada 10 minutos. Necesita estas dos líneas:

```cfg
set huddle_sonda_medir 1
add_ace resource.huddle command.profiler allow
```

  Con ellas, `huddle` ejecuta `profiler record`, `profiler resource`, `profiler record stop` y `profiler save`, y nada más. El resultado se escribe en su propia carpeta, se resume allí mismo y se borra. A Huddle solo va el resumen, y lo guarda 30 días. En FiveM Enhanced el resultado puede quedar en otra carpeta; si no se puede leer, Huddle lo dice.

- **Medir las funciones de un recurso.** Con las mismas dos líneas, el dueño puede pedir 10 segundos con las funciones de un recurso en Lua: `profiler resource <recurso>`. El nombre tiene que ser el de un recurso en marcha; cualquier otro texto se rechaza.
- **Medición diaria.** El dueño elige una franja y 10 o 25 segundos. Mide como mucho una vez al día, y se la salta si hay más de la mitad de las plazas ocupadas o si el servidor se atasca.
- **Alertas.** Las enciende el dueño, una a una, en **Servidor > Alertas**. Las mira el recurso con lo que ya mide, sin conexiones nuevas. Avisa una vez al empezar y otra al pasarse, con 15 minutos de calma entre medias. Huddle publica 20 al día como mucho. No llevan nombres.
- **Salida a Prometheus.** Con `set huddle_sonda_metricas 1` y un testigo creado en Huddle, el servidor enseña sus medidas en `/huddle/metricas`, en el puerto del juego. El testigo va en la cabecera `Authorization: Bearer`, nunca en la dirección. El recurso solo conoce su huella. Sin la línea o sin testigo creado contesta 404; con uno malo, 401. Admite 5 lecturas por segundo, y quien prueba testigos malos no gasta las del bueno. Al anularlo en Huddle, el servidor deja de aceptarlo en cuanto conecta con Huddle. Si la comunidad cambia de dueño, se anula solo. Va sin cifrar: léelo desde la misma máquina o por una red tuya. A Huddle no le llega nada de esto.

Lo ven el dueño y quien tenga el permiso «Ver el rendimiento del servidor», los dos con la verificación en dos pasos. [Qué significa cada dato](https://huddlegamers.com/ayuda/fivem/rendimiento-del-servidor).

## Ajustes en `server.cfg`

| Convar | Para qué sirve | Valores | De serie | ¿Reiniciar el servidor? |
|---|---|---|---|---|
| `huddle_clave` | La clave que une tu servidor con tu comunidad. Obligatoria. Va con `set`. | La que te da Huddle: empieza por `hgfx.` | (vacía) | Sí |
| `huddle_verificacion` | La prueba de que el servidor es tuyo. Obligatoria. Va con `sets`, porque tiene que verse desde fuera. | La que te da Huddle: empieza por `hgv-` | (vacía) | No, si la escribes también en la consola |
| `huddle_idioma` | Idioma de lo que lee el jugador y de los mensajes de la consola. | `es` (español) o `en` (inglés), en minúsculas | `es` | Sí |
| `huddle_marco` | El marco de roleplay que usa tu servidor. | `auto` (lo busca solo), `ninguno`, `esx`, `qbcore` o `qbox` | `auto` | No, si la escribes también en la consola |
| `huddle_esx_grupos` | Solo con ESX: los grupos de ESX que gestiona Huddle. | Nombres separados por comas, del más alto al más bajo: `superadmin,admin` | `admin` | No, si la escribes también en la consola |
| `huddle_si_cae` | Qué hacer si Huddle no responde y aún no hay lista guardada. En cuanto la hay, decide la lista. | `cerrar` (no entra nadie, ni el staff, hasta que Huddle responda por primera vez) o `abrir` (entra cualquiera) | `cerrar` | Sí |
| `huddle_zona` | Zona horaria con la que sale el fin de una suspensión en el juego. | El nombre de la tuya: `America/Mexico_City` es solo un ejemplo. Si no existe, se usa la de serie | `Europe/Madrid` | Sí |
| `huddle_mapa` | Permite el mapa en directo. Además hay que encenderlo en Huddle. | `1` lo permite; `0`, no | `0` | No, si la escribes también en la consola |
| `huddle_mapa_alertas` | Permite las alertas de zona. Necesita `huddle_mapa` en `1` y encenderlas en Huddle. | `1` las permite; `0`, no | `0` | No, si la escribes también en la consola |
| `huddle_mapa_instantanea` | Permite guardar en cada reporte 2 minutos de movimiento de quien estaba cerca. Necesita `huddle_mapa` en `1` y encenderlo en Huddle. | `1` lo permite; `0`, no | `0` | No, si la escribes también en la consola |
| `huddle_reporte` | El comando para reportar, si no quieres `/reporte` y `/report` o los usa otro recurso. | Hasta 3 nombres separados por comas, sin la barra: `avisar,soporte` | (vacía) | Sí |
| `huddle_anuncio` | El comando para anunciar en Huddle desde el juego, si no quieres `/anuncio` y `/announce` o los usa otro recurso. | Hasta 3 nombres separados por comas, sin la barra: `tablon,pregon` | (vacía) | Sí |
| `huddle_consola` | Permite gestionar los recursos del servidor desde Huddle. Además hay que encenderlo en Huddle y dar los permisos. | `1` lo permite; `0`, no | `0` | No, si la escribes también en la consola |
| `huddle_consola_protegidos` | Los recursos que no se pueden arrancar, parar ni reiniciar desde Huddle. | Nombres separados por comas: `oxmysql,es_extended` | (vacía) | No, si la escribes también en la consola |
| `huddle_sonda` | Permite ver en Huddle cómo va el servidor. Además hay que encenderlo en Huddle. | `1` lo permite; `0`, no | `0` | No, si la escribes también en la consola |
| `huddle_sonda_perf` | El usuario y la contraseña de `/perf/`, si se los has puesto. No sale de tu servidor. | `usuario:contraseña`, los mismos de `sv_prometheusBasicAuthUser` y `sv_prometheusBasicAuthPassword` | (vacía) | No, si la escribes también en la consola |
| `huddle_sonda_medir` | Deja que el dueño mida desde Huddle qué recurso gasta más tiempo. | `1` lo permite; `0`, no. Necesita también `add_ace resource.huddle command.profiler allow` | `0` | No, si la escribes también en la consola |
| `huddle_sonda_registro` | Dónde está el registro de txAdmin, para ver en Huddle los errores de los scripts. | `auto` lo busca; o la ruta completa de `fxserver.log` | (vacía) | No, si la escribes también en la consola |
| `huddle_sonda_metricas` | Enseña las medidas del servidor a tu propio Prometheus o Grafana. Además hay que crear un testigo en Huddle. | `1` lo permite; `0`, no | `0` | No, si la escribes también en la consola |
| `huddle_actualizar` | La actualización automática del recurso. Esta línea manda sobre lo que diga Huddle. | `1` (déjala así) o `0`, que la apaga | `1` | No, si la escribes también en la consola |
| `huddle_enlace` | La conexión permanente con Huddle. El puesto de staff y el mapa la necesitan. | `auto` (déjala así) o `http`, que la apaga | `auto` | Sí |
| `huddle_url` | La dirección de Huddle Gamers. No la pongas salvo que te lo pidamos. | Solo direcciones que empiecen por `https://` | `https://huddlegamers.com` | Sí |
| `sv_maxclients` | Las plazas del servidor. Es de FXServer; la cola de Huddle cuenta con este número. | Un número, del 1 al 2048. Se escribe sin `set`. txAdmin pone `48` al crear el servidor | `30` | Sí |
| `onesync` | OneSync, de FXServer. Hace falta para congelar a alguien, para el mapa y para `/huddle_punto`. | `on` (déjala así) u `off`, que lo apaga. Con txAdmin se cambia en sus ajustes, no en `server.cfg` | `on` | Sí |

Los valores se escriben en minúsculas. Tras cambiar `server.cfg`, reinicia el servidor entero: `restart huddle` no lo vuelve a leer.

El resto se ajusta en Huddle, en la ventana del servidor («Lista blanca y roles» y «Cola»): qué puede hacer la clave, el rol de la lista blanca, los roles de staff, los grupos ACE, la prioridad, las plazas reservadas y los minutos de prioridad tras caerse.

## Grupos ACE

Para cada rol que elijas, el recurso ejecuta `add_principal identifier.license:… group.<nombre>` al entrar y `remove_principal` al salir o al cambiar el rol. Si el recurso se para o se reinicia (`restart huddle`, o se cae), al arrancar quita los grupos que había puesto y los vuelve a dar en unos segundos a quien sigue dentro y aún tiene el rol. Recomendaciones:

- Usa grupos que **solo** gestione Huddle (por ejemplo `hg_policia`) y dales en `server.cfg` solo los comandos que necesitan, uno a uno (`add_ace group.hg_policia command.algo allow`), no todos (`command`).
- Quien tiene el permiso de gestionar la comunidad en Huddle decide qué rol da qué grupo. No asocies roles a grupos que no quieras delegar, como `admin` (`group.admin`), y no delegues nunca `add_ace`, `add_principal`, `exec`, `stop`, `ensure` ni `quit`.
- No pongas esos mismos grupos a mano con `add_principal` en `server.cfg`: al salir el jugador, el recurso los quita.
- Los nombres de grupo solo pueden tener minúsculas, números, `-` y `_`, hasta 32 caracteres. El recurso comprueba la licencia y el nombre antes de tocar la consola.

## Marcos de roleplay

Los adaptadores están en `adaptadores/` y son pequeños a propósito:

- **ninguno**: solo ACE.
- **QBCore**: ACE y, al cambiar grupos, `QBCore.Commands.Refresh` para que se actualicen los comandos. Los permisos de QBCore son grupos propios (`qbcore.god`, `qbcore.admin`, `qbcore.mod`): para que un grupo de Huddle los herede, usa `add_principal group.hg_mod qbcore.mod` (con `add_principal`, no con `add_ace`). Da todos los comandos de ese nivel a quien tenga el rol.
- **Qbox**: Qbox ya comprueba los permisos con ACE; no hace falta nada más.
- **ESX**: ACE y, si un grupo de `huddle_esx_grupos` está entre los del jugador, `xPlayer.setGroup()` con el más alto (o `user` si ya no tiene ninguno). Solo toca a jugadores cuyo grupo de ESX es `user` o uno de esa lista. ESX carga al jugador después de que entre: el grupo se pone al llegar `esx:playerLoaded` y, si ese aviso no llega, en el siguiente latido.
- En **QBCore**, los comandos se refrescan cuando llega `QBCore:Server:PlayerLoaded`.

## Avisos en el chat (Huddle RP)

Los publica **Huddle RP**, el ayudante oficial de Huddle Gamers. Es uno solo para todas las comunidades y lo hace funcionar Huddle: no hay programa aparte ni token que guardar.

1. En Huddle Gamers, abre la ventana de tu servidor, entra en **Avisos y canales** y pulsa **Instalar Huddle RP**. Verás sus permisos (ver canales y escribir en ellos) antes de aceptar. Hace falta el permiso de gestionar ayudantes.
2. Marca **Avisos en el chat con Huddle RP**, elige el canal de avisos de txAdmin, el canal de entradas y salidas y qué avisos quieres, y guarda.
3. No hay nada que cambiar en `server.cfg`: el recurso manda los avisos en sus envíos de siempre. Si Huddle RP no está instalado, la consola lo dice una vez.

Lo de un servidor solo sale en su comunidad. Si quitas Huddle RP en Ajustes > Ayudantes, deja de publicar al momento. Huddle corta a 60 mensajes por hora y servidor.

## Datos

El recurso manda a Huddle la licencia de Rockstar (`license:`) y, si existe, el identificador de Cfx.re (`fivem:`) de quien conecta, y la lista de jugadores vinculados que están dentro (su número de jugador y su identificador de Huddle). Con los avisos en el chat encendidos manda además los avisos de txAdmin tal como los da txAdmin (quién los pone, el motivo y el nombre en el juego de la persona afectada) y quién entra y sale (solo su identificador de Huddle, si lo tiene). Nada más: ni IP, ni chat del juego. Huddle solo usa esa lista de jugadores y esas entradas y salidas para quien tiene la cuenta vinculada en tu comunidad y ya ha entrado en ese servidor; de los demás no da nombre ni roles. Para quitar los grupos tras un reinicio, el recurso guarda en tu servidor (en su almacén `KVP`) el número de jugador, la licencia, el identificador de Huddle y los grupos de quien está dentro, y lo borra cuando no queda nadie. La lista guardada en `cache-lista.json` solo tiene huellas SHA-256 de las licencias, firmadas por Huddle con una clave que sale de la tuya: si alguien la toca, el recurso la descarta. Con el puesto de staff encendido manda además, de cada jugador que entra, su nombre en el juego y **huellas** de sus identificadores (licencia, licencia 2, Discord, Cfx.re y Steam) y de hasta 6 tokens de su equipo: el recurso calcula en tu servidor un SHA-256 de cada uno mezclado con una sal propia de tu servidor que le da Huddle, y solo manda 16 bytes; nunca la IP ni los identificadores en claro. Con eso Huddle guarda una ficha mínima que se borra un año después de la última visita. Mientras alguien del staff mira, manda la lista de jugadores (número, nombre, ping, segundos de esta sesión, los 8 primeros caracteres de la huella de la licencia y si tiene la cuenta vinculada), que Huddle no guarda. Con el mapa encendido manda además, mientras alguien del staff lo mira, la posición, el rumbo, la velocidad, el tipo de vehículo y la instancia de cada jugador, que Huddle tampoco guarda, y una vez por hora las celdas de 10 metros por las que pasó el tráfico del juego, que no son personas (ver «Plano trazado»). Con las alertas de zona encendidas manda además, solo cuando salta una, la regla, cuántas personas la cumplen y el nombre en el juego y el número de hasta 10, que Huddle guarda 7 días (8 como mucho). Con cada reporte manda el texto, dónde estaba quien lo envía y el nombre y el número de quien había a menos de 30 metros y, con la instantánea encendida, 2 minutos de movimiento de quien estuvo a menos de 100; Huddle lo guarda 90 días desde que se cierra. Más detalles en la política de privacidad de Huddle Gamers, apartados 2.18 y 2.19.

Con los anuncios desde el juego encendidos, cada `/anuncio` manda el texto y el número y el nombre en el juego de quien lo escribe, nunca su cuenta de Huddle. El texto se publica en el canal elegido con ese nombre y queda en el registro. Lo que el staff envía desde Huddle no trae de vuelta nada de los jugadores, solo a cuántos se les ha enseñado.

Con los recursos del servidor encendidos, y solo mientras el dueño los mira, manda la lista de recursos (nombre, estado, versión, autor y descripción). No lleva nada de los jugadores y Huddle no la guarda; en el Registro queda solo cada orden.

Con el rendimiento encendido, y mientras alguien con permiso lo mira, manda las medidas del servidor (tiempos de los hilos, memoria, número de entidades, de recursos y de jugadores, y el ping en conjunto) y siete ajustes de `server.cfg`. No lleva nombres, licencias ni IP, y Huddle no las guarda. Aunque nadie mire, manda los atascos y los errores, sin los datos que reconoce, y Huddle los guarda 7 días. Si enciendes el historial, manda además un resumen por hora sin nombres.

Desde la 1.9.0, `huddle` dice a Huddle si `huddle_actualizador` está en marcha, y `huddle_actualizador` manda a Huddle la versión puesta y cuándo se puso, la versión de la copia guardada, si la actualización está encendida, cómo fue la última y por qué falló, y los nombres (hasta 20) de los ficheros de `huddle` que hayas cambiado, nunca su contenido. No manda nada de los jugadores. Se borra al desconectar el recurso en Huddle.

## Problemas frecuentes

- **«La clave no es válida»**: la clave se cambió o se desconectó el recurso en Huddle. Crea otra y cámbiala en `server.cfg`.
- **«El servidor no llega a Huddle Gamers»**: no contesta en tres intentos seguidos. Comprueba que el cortafuegos deja salir a `huddlegamers.com`. Sale una vez y sigue probando solo.
- **«Huddle Gamers contesta, pero con un error suyo»**: el fallo es de Huddle, no de tu servidor ni de tu cortafuegos. Sale una vez y se reintenta solo.
- **«Alguien ha contestado con el código 403»** (o 404, 407…): puede que `huddle_url` esté mal puesta o que haya un cortafuegos o un proxy en medio. Quita `huddle_url` de `server.cfg` si la has puesto; si no, pregunta en tu alojamiento qué filtra la salida a `huddlegamers.com` por el puerto 443. Sale una vez y sigue probando solo.
- **«No se puede escribir cache-lista.json»**: da permiso de escritura a la carpeta `huddle`.
- **«Este servidor aún no está verificado»**: falta `sets huddle_verificacion "hgv-…"` en `server.cfg`, o no has pulsado **Comprobar** en Huddle. Usa `sets` (no `set`) y reinicia.
- **«Este servidor ya no está en ninguna comunidad de Huddle»**: se quitó de la comunidad, por ejemplo al llegar la verificación de propiedad. El dueño tiene que añadirlo otra vez y verificarlo; la clave vieja ya no vale.
- **«El recurso no puede cambiar grupos ACE»**: falta la línea `exec @huddle_actualizador/huddle.cfg` de la instalación. Ponla al final de `server.cfg` y reinicia el servidor.
- **El recurso no se actualiza**: mira **Recurso y claves > Actualización automática** en Huddle; ahí sale el motivo. Lo más normal: `huddle_actualizador` no está en marcha (falta la carpeta o la línea `exec`), hay ficheros cambiados o el servidor no deja escribir en `huddle`.
- **«El recurso huddle no funciona» después de una actualización**: reinicia el servidor. Si sigue igual, copia `[huddle]` del zip encima de la tuya y reinícialo otra vez. No borres nada: `huddle_actualizador` reconoce la copia y las actualizaciones siguen solas.
- **«No se puede leer estado.json»**: borra ese fichero de `huddle_actualizador` y reinicia el servidor. No pierdes la versión puesta ni tus ajustes. Se olvida qué versiones fallaron o se retiraron, así que puede volver a probar alguna, siempre con sus dos firmas.
- **«La versión está puesta, pero no consigue hablar con Huddle»**: el recurso sigue con los últimos datos guardados (la lista blanca, 7 días), pero no le llega lo que cambies en Huddle. Reinicia el servidor, mira en la consola las líneas que empiezan por `[huddle]` y comprueba que el cortafuegos deja salir a `huddlegamers.com`.
- **Falta o está dañado `instalada.json` o `llaves.json`**: copia `[huddle]` del zip encima de la tuya y reinicia el servidor.
- **Nadie entra cuando Huddle no responde**: es la primera vez que arranca y aún no hay lista guardada. Espera a que se conecte una vez o pon `huddle_si_cae abrir` mientras tanto, y vuelve a `cerrar` cuando funcione: con `abrir`, mientras no haya lista guardada, entra cualquiera.
- **Alguien con el rol no entra cuando Huddle no responde**: nunca había entrado en este servidor con la cuenta vinculada, así que no está en la lista guardada. Entrará cuando Huddle vuelva.
- **Huddle cae mientras alguien ve el código para vincular**: tras dos intentos sin respuesta, el recurso decide con la lista guardada en vez de esperar los 10 minutos del código.
- **El mapa dice que falta una línea en `server.cfg`**: pon `set huddle_mapa 1` antes de la línea `exec` y reinicia el servidor entero.
- **Las alertas de zona dicen que falta una línea en `server.cfg`**: pon `set huddle_mapa_alertas 1` junto a `set huddle_mapa 1` y reinicia el servidor entero.
- **El mapa dice que necesita OneSync**: OneSync viene encendido de serie, así que alguien lo apagó. Con txAdmin, enciéndelo en Settings > FXServer, en los ajustes avanzados (si lo pones en `server.cfg`, txAdmin apaga esa línea). Sin txAdmin, pon `set onesync on` en `server.cfg`. Después, reinicia el servidor. Sin OneSync, el servidor no sabe dónde está cada jugador.

## Pruebas

`pruebas/pruebas.lua` ejecuta el recurso entero con un arnés que imita las funciones de FXServer (sin el juego ni el servidor). Necesita Lua 5.4 o más:

```sh
lua pruebas/pruebas.lua
lua pruebas/sonda.lua
```

Las pruebas de `enlace.js` (reconexión, `ping` y caída a HTTPS) están en el repositorio de Huddle, con Node.

## Licencia

MIT, © Huddle Gamers. Puedes usarlo, leerlo, cambiarlo y adaptarlo a tu servidor; el texto completo está en [LICENSE](LICENSE). `vendor/ws` es de sus autores, también con licencia MIT ([vendor/ws/LICENSE](huddle/vendor/ws/LICENSE)).
