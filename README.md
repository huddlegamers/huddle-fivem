# Recurso «huddle» para servidores de FiveM

[English](README.en.md)

**Guía completa, paso a paso y problemas frecuentes:** https://huddlegamers.com/ayuda/fivem/paso-a-paso

Recurso de servidor, en Lua y de código abierto, que conecta tu servidor de FiveM con tu comunidad de Huddle Gamers. Con él:

- **Vincular la cuenta del juego.** Quien conecta sin tener la cuenta vinculada ve un código en la pantalla de conexión y lo pega en Huddle Gamers. Si ya vinculó su cuenta de Cfx.re en Huddle, es miembro de tu comunidad y ha encendido «Que los servidores de FiveM de mis comunidades me reconozcan» (viene apagado; enseñar la cuenta en el perfil no basta), entra sin código. Si lo apaga, desvincula Cfx.re o sale de tu comunidad, Huddle borra al momento esos vínculos y vuelve a pedirle el código. El vínculo vale para los servidores de tu comunidad, no para los de otras: así ningún servidor puede hacerse pasar por alguien en otra comunidad.
- **Lista blanca por rol.** Solo entra quien tiene el rol que elijas en la comunidad. Quien no, recibe un mensaje que le dice qué le falta.
- **Si Huddle no responde**, el recurso usa la última lista buena guardada (firmada por Huddle). Esa lista solo incluye a quien ya ha entrado alguna vez en **ese** servidor con la cuenta vinculada: un miembro con el rol que nunca ha entrado no podrá entrar hasta que Huddle vuelva. El staff que esté en la lista entra siempre, aunque la lista haya caducado.
- **Roles a grupos ACE.** Cada rol de Huddle puede dar un grupo del juego (`group.hg_policia`, `group.hg_ems`…). Si cambias el rol de alguien en Huddle, el grupo cambia en unos 10 segundos (unos 2 minutos con el enlace permanente), sin que tenga que reconectar.
- **Cola con prioridad por rol**, con plazas reservadas para el staff y prioridad unos minutos para quien se cae.
- **Cuenta atrás del reinicio de txAdmin** en el lateral de la comunidad en Huddle.
- **Puesto de staff (desde la 1.4.0).** Si el dueño de la comunidad lo enciende en Huddle, el staff ve en directo quién está jugando (nombre, número, ping, tiempo de esta sesión y si tiene la cuenta vinculada), abre la ficha de cada jugador y puede mandarle un mensaje, avisarle, expulsarle, revivirle o congelarle desde Huddle.
- **Sanciones (desde la 1.5.0).** El staff suspende desde Huddle, con motivo, duración y pruebas. El recurso guarda la lista firmada y la aplica al conectar, también si Huddle no responde.
- **Mapa en directo (desde la 1.6.0).** Si lo enciendes, el staff con permiso ve en Huddle dónde está cada jugador mientras lo mira. Apagado de serie. Ninguna posición se guarda. Desde la 1.7.0, las calles se dibujan con el tráfico del propio juego.
- **Avisos en el chat con Huddle RP.** Los avisos de txAdmin (reinicio programado o cancelado, apagado, sanciones, expulsiones, avisos y anuncios) y las entradas y salidas del servidor, agrupadas cada 2 minutos, salen en los canales que elijas de tu comunidad.

Huddle Gamers es una herramienta para tu comunidad: el recurso no vende ventajas, no pone anuncios en el juego y no cobra por la lista blanca ni por la prioridad en la cola, que solo dependen de los roles que das tú. Huddle+ no da nada dentro de FiveM. Si cobras algo en tu servidor, sigue las normas de Cfx.re para creadores: nada de vender ventajas ni de poner anuncios o patrocinios dentro del juego.

## Cómo funciona

El recurso se conecta **él** a Huddle Gamers por HTTPS (`PerformHttpRequest`), con una clave de tu comunidad. Huddle nunca se conecta a tu servidor, así que no hay que abrir puertos ni choca con los límites de FXServer. Las peticiones se agrupan: como mucho una por segundo, con todas las conexiones nuevas de ese segundo, más un latido cada 10 segundos con los jugadores vinculados y una lista firmada cada 10 minutos.

**Enlace permanente (desde la 1.3.0).** Si el servidor está verificado, el recurso abre además un WebSocket saliente con Huddle (`enlace.js`). Para abrirlo pide por HTTPS, con la clave, un billete de un solo uso que vale 30 segundos y lo manda en la cabecera `Authorization` del WebSocket: ni la clave ni el billete van en la dirección. Usa Node 22 (`node_version "22"` en el `fxmanifest.lua`). Si Huddle le pide que espere (`espera`), retrasa el envío; si cierra con 4008 (demasiados mensajes seguidos) vuelve a intentarlo pasado al menos un minuto, y con 4029 (tope del día) pasada al menos una hora. Contra un Huddle sin enlace, lo vuelve a probar a los 5, 10, 20 y 40 minutos y luego cada hora. Por el enlace van las conexiones nuevas al momento y el latido cada 60 segundos, solo si algo cambió (con un repaso cada 2 minutos). Desde la 1.8.1 va también cuánta gente hay dentro y cuánta cabe, solo los dos números: al cambiar, como mucho cada 5 segundos, con un repaso cada minuto. El «sigo aquí» es el `ping` del propio protocolo cada 30 segundos. Si el enlace se cae, el recurso vuelve solo al HTTPS de siempre en menos de 15 segundos y lo intenta otra vez con esperas crecientes. Con `set huddle_enlace http` no se abre nunca. Por el enlace llegan también las órdenes de Huddle, firmadas, con 30 segundos de vida y comprobadas en el recurso. Desde la 1.4.0 se firman con una clave de órdenes que Huddle le da al recurso al abrir el enlace (sale de un secreto de Huddle y de la huella de tu clave): ni la clave ni lo que Huddle guarda de ella bastan para inventar una orden. El cliente WebSocket es una copia sin cambios de [`ws`](https://github.com/websockets/ws) 8.22.0 (MIT) en `vendor/ws`.

## Instalación

1. En Huddle Gamers, abre tu comunidad, **Ajustes > Servidores de juego** y, si aún no está, añade tu servidor de FiveM con **Añadir y verificar** (solo el dueño de la comunidad, con la verificación en dos pasos activada). Abre **Recurso de Huddle**. Pulsa **Crear la clave del recurso** y copia la línea que te enseña. Solo se enseña una vez.
2. Descarga el zip de la última versión en https://github.com/huddlegamers/huddle-fivem/releases/latest, descomprímelo y copia la carpeta `huddle` dentro de `resources` en tu servidor. Si no hay ninguna versión publicada, usa **Code > Download ZIP** y copia la subcarpeta `huddle`, no `huddle-fivem-main` entera.
3. Añade a `server.cfg`:

```cfg
set huddle_clave "hgfx.…"
sets huddle_verificacion "hgv-…"
ensure huddle

add_ace resource.huddle command.add_principal allow
add_ace resource.huddle command.remove_principal allow
```

Usa `set`, nunca `setr` ni `sets`, para la clave: así no se envía a los jugadores ni sale en la lista de servidores. La línea de verificación, en cambio, va con `sets`, porque tiene que salir en los datos públicos del servidor; no es secreta y la puedes dejar a la vista.

4. Reinicia el servidor. En Huddle, el recurso pasará a «conectado» en unos segundos. Pulsa **Comprobar** en «Demuestra que el servidor es tuyo».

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

**Para actualizar desde la 1.4.0**, cambia la carpeta `huddle` y reinicia el servidor. Con la 1.4.0, Huddle no deja sancionar; todo lo demás sigue igual.

## Mapa en directo (desde la 1.6.0)

Está apagado de serie y hacen falta las dos cosas: que el dueño de la comunidad, con la verificación en dos pasos activada, encienda **Mapa en directo** en Huddle, en **Lista blanca y roles**, y poner esta línea en `server.cfg` antes de `ensure huddle`:

```cfg
set huddle_mapa 1
```

Necesita el puesto de staff encendido y OneSync. En Huddle lo ve quien tenga los permisos **Ver el puesto de staff** y **Ver el mapa del servidor**, 5 personas a la vez como mucho. Abrirlo, cerrarlo y seguir a alguien queda en el **Registro**.

- **Qué lee.** De cada jugador, su posición, su rumbo, su velocidad, el tipo de vehículo (coche, moto, aeronave o barco) y su instancia (`routing bucket`), siempre desde el servidor. `cliente.lua` no interviene en la lectura.
- **Cuándo.** Solo mientras alguien del staff mira: cada 2 segundos hasta 500 jugadores, cada 3 hasta 1.000 y cada 5 con más. A quien se sigue, cada segundo. Sin nadie mirando no sale ninguna posición.
- **Cuánto cuesta.** La lectura se reparte entre ticks, 250 jugadores como mucho en cada uno. Si el servidor va justo (3 ticks de más de 100 ms en 10 segundos, o uno de más de 250), el mapa descansa 30 segundos y lo dice en Huddle.
- **Aviso al entrar.** Con `huddle_mapa 1`, el texto dice también que el staff ve la posición en el mapa, así que sale una vez más a quien ya lo había visto. A quien ya está dentro cuando se enciende, se lo enseña una vez en pantalla y en el chat.

### Plano trazado (desde la 1.7.0)

Con el mapa encendido, el recurso dibuja las calles de tu servidor a partir del **tráfico del juego**, no de los jugadores ni de imágenes del juego.

- **Qué lee.** Cada 5 segundos mira los coches, motos y peatones que crea el juego y se están moviendo. Descarta a los jugadores, los vehículos en los que va alguien (por eso mira en qué vehículo va cada jugador, sin guardarlo ni mandarlo), los aparcados, lo que crean los scripts y las demás instancias. De cada uno apunta solo la celda de 10 metros, la altura y si es coche o peatón.
- **Qué manda.** Una vez por hora (cada 6 en modo ahorro), un lote con esas celdas y sus cuentas, de 160 KB como mucho, y lo olvida. No lleva nombres, identificadores ni nada que diga quién jugaba.
- **Cuánto cuesta.** Se reparte entre ticks: 500 entidades como mucho en cada uno y 4.000 por muestra; con más, se turnan. Si el servidor va justo, también descansa.
- **Cuándo se ve.** Una celda sale en el plano cuando se ha visto tráfico en ella en **3 horas distintas**, y el plano cambia **una vez al día**: lo que llega a 3 hoy se ve mañana. Un viaje suelto no se ve. Lo que no llega a 3 no se enseña de ninguna forma y Huddle lo borra a los 30 días como mucho.
- **Qué se puede intuir.** El juego solo crea tráfico alrededor de los jugadores. En un servidor con una o dos personas, el plano deja intuir al staff las zonas a las que van siempre; nunca quién, a qué hora ni en qué orden.
- **Qué esperar.** Tarda. Los primeros días solo se ve la rejilla, y en modo ahorro tarda más, porque cada lote de 6 horas cuenta como una. Si tu servidor quita los coches y peatones del juego, no hay calles que dibujar.
- **Empezar de cero.** El dueño puede pulsar **Borrar el plano** en Huddle, en **Zonas del servidor**, debajo del mapa. Se borra también lo que aún no se enseña y lo que el recurso llevaba apuntado en esa hora. Al quitar el servidor de Huddle o traspasarlo a otra comunidad, se borra solo.

**Para actualizar desde la 1.5.0 o la 1.6.0**, cambia la carpeta `huddle` y reinicia el servidor; no hay ajustes nuevos. Con la 1.6.0 el mapa sigue funcionando con la rejilla; la capa de paso que mandaba esa versión ya no se usa y Huddle la descarta. Con una versión anterior, Huddle dice que el mapa necesita la 1.6.0 y todo lo demás sigue igual.

### Tu propio mapa (desde la 1.8.0)

En Huddle puedes poner como base del mapa una imagen o unos mosaicos **que ya tengas en tu web**. Huddle no los descarga ni los guarda: los pide el navegador de tu staff a tu web. Solo lo configura el dueño de la comunidad, con la verificación en dos pasos.

- **Calibrar desde el juego.** Con la ventana de calibración abierta en Huddle, ve a un sitio fácil de reconocer y escribe `/huddle_punto 1` en el chat (después `2` y, si quieres, `3`). Tu posición X, Y pasa a la tabla de Huddle; después marca ese mismo sitio en tu imagen.
- **Quién puede.** Solo el dueño, con su cuenta del juego vinculada y mientras calibra. A cualquier otra persona el comando le contesta que no le sirve y no sale nada del servidor.
- **Qué manda.** El número del punto, X, Y, tu número en el servidor y una huella de tu licencia para comprobar que eres tú. Nada más, y solo cuando lo escribes.

**Para actualizar desde la 1.6.0 o la 1.7.0**, cambia la carpeta `huddle` y reinicia el servidor; no hay ajustes nuevos. Con esas versiones tu mapa también funciona: solo tienes que escribir a mano las coordenadas.

## Ajustes en `server.cfg`

| Convar | Por defecto | Qué hace |
|---|---|---|
| `huddle_clave` | (vacía) | La clave del recurso. Sin ella, el recurso no se conecta |
| `huddle_verificacion` | (vacío) | El testigo de verificación que te da Huddle. Va con `sets`, no con `set` |
| `huddle_url` | `https://huddlegamers.com` | Dirección de Huddle Gamers. Solo `https://` (o `http://127.0.0.1` para pruebas) |
| `huddle_idioma` | `es` | Idioma de los mensajes del juego: `es` o `en` |
| `huddle_marco` | `auto` | Marco de roleplay: `auto`, `ninguno`, `esx`, `qbcore` o `qbox` |
| `huddle_si_cae` | `cerrar` | Qué hacer si Huddle no responde **y** aún no hay lista guardada: `cerrar` (no entra nadie, ni el staff, hasta que Huddle responda por primera vez) o `abrir` (entra cualquiera). En cuanto hay lista guardada, decide la lista: mientras no caduca (7 días) entran quienes están en ella, y después solo su staff |
| `huddle_enlace` | `auto` | `auto` abre el enlace permanente con Huddle cuando el servidor está verificado; `http` lo apaga y el recurso solo usa HTTPS |
| `huddle_esx_grupos` | `admin` | Solo con ESX: grupos de ESX que gestiona Huddle, del más alto al más bajo (por ejemplo `superadmin,admin`) |
| `huddle_zona` | `Europe/Madrid` | Zona horaria con la que sale el fin de una suspensión (por ejemplo `America/Mexico_City`) |
| `huddle_mapa` | `0` | Con `1`, permite el mapa en directo. Hace falta además encenderlo en Huddle |

El resto se ajusta en Huddle, en **Recurso de Huddle**: qué puede hacer la clave, el rol de la lista blanca, los roles de staff, los grupos ACE, la prioridad, las plazas reservadas y los minutos de prioridad tras caerse.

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

1. En Huddle Gamers, abre **Ajustes > Servidores de juego**, despliega «Recurso de Huddle» en tu servidor y pulsa **Instalar Huddle RP**. Verás sus permisos (ver canales y escribir en ellos) antes de aceptar. Hace falta el permiso de gestionar ayudantes.
2. Marca **Avisos en el chat con Huddle RP**, elige el canal de avisos de txAdmin, el canal de entradas y salidas y qué avisos quieres, y guarda.
3. No hay nada que cambiar en `server.cfg`: el recurso manda los avisos en sus envíos de siempre. Si Huddle RP no está instalado, la consola lo dice una vez.

Lo de un servidor solo sale en su comunidad. Si quitas Huddle RP en Ajustes > Ayudantes, deja de publicar al momento. Huddle corta a 60 mensajes por hora y servidor.

## Datos

El recurso manda a Huddle la licencia de Rockstar (`license:`) y, si existe, el identificador de Cfx.re (`fivem:`) de quien conecta, y la lista de jugadores vinculados que están dentro (su número de jugador y su identificador de Huddle). Con los avisos en el chat encendidos manda además los avisos de txAdmin tal como los da txAdmin (quién los pone, el motivo y el nombre en el juego de la persona afectada) y quién entra y sale (solo su identificador de Huddle, si lo tiene). Nada más: ni IP, ni chat del juego. Huddle solo usa esa lista de jugadores y esas entradas y salidas para quien tiene la cuenta vinculada en tu comunidad y ya ha entrado en ese servidor; de los demás no da nombre ni roles. Para quitar los grupos tras un reinicio, el recurso guarda en tu servidor (en su almacén `KVP`) el número de jugador, la licencia, el identificador de Huddle y los grupos de quien está dentro, y lo borra cuando no queda nadie. La lista guardada en `cache-lista.json` solo tiene huellas SHA-256 de las licencias, firmadas por Huddle con una clave que sale de la tuya: si alguien la toca, el recurso la descarta. Con el puesto de staff encendido manda además, de cada jugador que entra, su nombre en el juego y **huellas** de sus identificadores (licencia, licencia 2, Discord, Cfx.re y Steam) y de hasta 6 tokens de su equipo: el recurso calcula en tu servidor un SHA-256 de cada uno mezclado con una sal propia de tu servidor que le da Huddle, y solo manda 16 bytes; nunca la IP ni los identificadores en claro. Con eso Huddle guarda una ficha mínima que se borra un año después de la última visita. Mientras alguien del staff mira, manda la lista de jugadores (número, nombre, ping, segundos de esta sesión, los 8 primeros caracteres de la huella de la licencia y si tiene la cuenta vinculada), que Huddle no guarda. Con el mapa encendido manda además, mientras alguien del staff lo mira, la posición, el rumbo, la velocidad, el tipo de vehículo y la instancia de cada jugador, que Huddle tampoco guarda, y una vez por hora las celdas de 25 metros por las que pasaron 3 personas distintas o más, sin decir quiénes. Más detalles en la política de privacidad de Huddle Gamers, apartados 2.18 y 2.19.

## Problemas frecuentes

- **«La clave no es válida»**: la clave se cambió o se desconectó el recurso en Huddle. Crea otra y cámbiala en `server.cfg`.
- **«Este servidor aún no está verificado»**: falta `sets huddle_verificacion "hgv-…"` en `server.cfg`, o no has pulsado **Comprobar** en Huddle. Usa `sets` (no `set`) y reinicia.
- **«Este servidor ya no está en ninguna comunidad de Huddle»**: se quitó de la comunidad, por ejemplo al llegar la verificación de propiedad. El dueño tiene que añadirlo otra vez y verificarlo; la clave vieja ya no vale.
- **«El recurso no puede cambiar grupos ACE»**: faltan las dos líneas `add_ace resource.huddle command.…` de la instalación.
- **Nadie entra cuando Huddle no responde**: es la primera vez que arranca y aún no hay lista guardada. Espera a que se conecte una vez o pon `huddle_si_cae abrir` mientras tanto, y vuelve a `cerrar` cuando funcione: con `abrir`, mientras no haya lista guardada, entra cualquiera.
- **Alguien con el rol no entra cuando Huddle no responde**: nunca había entrado en este servidor con la cuenta vinculada, así que no está en la lista guardada. Entrará cuando Huddle vuelva.
- **Huddle cae mientras alguien ve el código para vincular**: tras dos intentos sin respuesta, el recurso decide con la lista guardada en vez de esperar los 10 minutos del código.
- **El mapa dice que falta una línea en `server.cfg`**: pon `set huddle_mapa 1` antes de `ensure huddle` y reinicia el recurso.
- **El mapa dice que necesita OneSync**: enciéndelo con `set onesync on` y reinicia el servidor. Sin OneSync, el servidor no sabe dónde está cada jugador.

## Pruebas

`pruebas/pruebas.lua` ejecuta el recurso entero con un arnés que imita las funciones de FXServer (sin el juego ni el servidor). Necesita Lua 5.4 o más:

```sh
lua pruebas/pruebas.lua
```

Las pruebas de `enlace.js` (reconexión, `ping` y caída a HTTPS) están en el repositorio de Huddle, con Node.

## Licencia

MIT, © Huddle Gamers. Puedes usarlo, leerlo, cambiarlo y adaptarlo a tu servidor; el texto completo está en [LICENSE](LICENSE). `vendor/ws` es de sus autores, también con licencia MIT ([vendor/ws/LICENSE](huddle/vendor/ws/LICENSE)).
