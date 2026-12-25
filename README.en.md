# “huddle” resource for FiveM servers

[Español](README.md)

**Full guide, step by step and troubleshooting:** https://huddlegamers.com/en/help/fivem/step-by-step

Open-source Lua server resource that connects your FiveM server to your Huddle Gamers community. With it:

- **Link game accounts.** People who connect without a linked account see a code on the connection screen and paste it into Huddle Gamers. If they already linked their Cfx.re account on Huddle, are members of your community and have turned on “Let my communities' FiveM servers recognize me” (it starts off; showing the account on their profile isn't enough), they join without a code. If they turn it off, unlink Cfx.re or leave your community, Huddle deletes those links right away and asks them for the code again. The link works on your community's servers, not other communities', so no server can impersonate someone in another community.
- **Allowlist by role.** Only people with the role you choose in the community can join. Everyone else gets a message telling them what's missing.
- **If Huddle isn't responding**, the resource uses the last good saved list (signed by Huddle). That list only includes people who have already joined **that** server with a linked account: a member with the role who has never joined can't get in until Huddle is back. Staff on the list always get in, even if the list has expired.
- **Roles to ACE groups.** Each Huddle role can grant an in-game group (`group.hg_police`, `group.hg_ems`…). If you change someone's role on Huddle, the group changes within about 10 seconds (about 2 minutes with the live link), without reconnecting.
- **Priority queue by role**, with reserved slots for staff and a few minutes of priority for people who drop.
- **txAdmin restart countdown** in the community sidebar on Huddle.
- **Staff desk (from 1.4.0).** If the community owner turns it on in Huddle, staff see live who's playing (name, number, ping, time on this session and whether they've linked their account), open each player's record and can message, warn, remove, revive or freeze them from Huddle.
- **Sanctions (from 1.5.0).** Staff suspend from Huddle, with a reason, a duration and evidence. The resource stores the signed list and applies it on connect, even if Huddle doesn't respond.
- **Live map (from 1.6.0).** If you turn it on, staff with permission see in Huddle where each player is while they're looking. Off by default. No position is stored. From 1.7.0, roads are drawn from the game's own traffic.
- **Chat notices with Huddle RP.** txAdmin notices (scheduled or cancelled restart, shutdown, bans, kicks, warnings and announcements) and server joins and leaves, grouped every 2 minutes, show up in the channels you pick in your community.

Huddle Gamers is a tool for your community: the resource doesn't sell advantages, doesn't show in-game ads and doesn't charge for the allowlist or queue priority, which only depend on the roles you give. Huddle+ gives nothing inside FiveM. If you charge for anything on your server, follow the Cfx.re creator rules: no selling advantages and no ads or sponsorships inside the game.

## How it works

The resource connects **to** Huddle Gamers over HTTPS (`PerformHttpRequest`) with a key from your community. Huddle never connects to your server, so no ports need opening and it doesn't run into FXServer's limits. Requests are batched: at most one per second, carrying every new connection from that second, plus a heartbeat every 10 seconds with linked players and a signed list every 10 minutes.

**Live link (from 1.3.0).** If the server is verified, the resource also opens an outgoing WebSocket to Huddle (`enlace.js`). To open it, it asks over HTTPS, with the key, for a single-use ticket that lasts 30 seconds and sends it in the WebSocket `Authorization` header: neither the key nor the ticket goes in the address. It runs on Node 22 (`node_version "22"` in `fxmanifest.lua`). If Huddle asks it to wait (`espera`), it holds back what it sends; if Huddle closes with 4008 (too many messages in a row) it tries again after at least a minute, and with 4029 (daily cap) after at least an hour. Against a Huddle without the link, it tries again after 5, 10, 20 and 40 minutes and then every hour. New connections go over the link straight away, and the heartbeat every 60 seconds, only if something changed (with a refresh every 2 minutes). From 1.8.1 it also sends how many people are in and how many fit, just the two numbers: when they change, at most every 5 seconds, with a refresh every minute. The keep-alive is the protocol's own `ping` every 30 seconds. If the link drops, the resource goes back to the usual HTTPS on its own within 15 seconds and tries again with growing waits. With `set huddle_enlace http` it never opens. Huddle's orders also come over the link, signed, valid for 30 seconds and checked in the resource. From 1.4.0 they're signed with an order key that Huddle gives the resource when the link opens (derived from a Huddle secret and your key's fingerprint): neither the key nor what Huddle stores about it is enough to forge an order. The WebSocket client is an unmodified copy of [`ws`](https://github.com/websockets/ws) 8.22.0 (MIT) in `vendor/ws`.

## Installation

1. On Huddle Gamers, open your community, **Settings > Game servers** and, if it isn't there yet, add your FiveM server with **Add and verify** (only the community owner, with two-step verification turned on). Open **Huddle resource**. Select **Create resource key** and copy the line it shows. It's only shown once.
2. Download the zip of the latest release from https://github.com/huddlegamers/huddle-fivem/releases/latest, unzip it and copy the `huddle` folder into your server's `resources`. If there's no release yet, use **Code > Download ZIP** and copy the `huddle` subfolder, not the whole `huddle-fivem-main` folder.
3. Add to `server.cfg`:

```cfg
set huddle_clave "hgfx.…"
sets huddle_verificacion "hgv-…"
ensure huddle

add_ace resource.huddle command.add_principal allow
add_ace resource.huddle command.remove_principal allow
```

Use `set`, never `setr` or `sets`, for the key, so it isn't sent to players or shown in the server list. The verification line, on the other hand, goes with `sets`, because it has to show in the server's public data; it isn't secret and can stay visible.

4. Restart the server. On Huddle, the resource switches to “connected” within a few seconds. Press **Check** under “Prove the server is yours”.

## Ownership check (from 1.2.0)

Huddle only links a server to a community if its owner proves it's theirs, with two proofs:

1. **The line in `server.cfg`.** Huddle gives you a token (`hgv-` and 20 letters and digits). With `sets huddle_verificacion "hgv-…"` it shows on the Cfx.re list and at `/info.json`, and Huddle reads it there. Leave it in place: it's checked every day.
2. **The resource on the same server.** The resource reads its own `huddle_verificacion` convar and sends it with every heartbeat over its keyed link. If it matches the listing, the key, the code and the configuration belong to the same server.

With the **Verified with Cfx.re** badge, the Cfx.re account that registered the server is also the community owner's.

While the server isn't verified, the resource doesn't check anything: it lets everyone in and prints “This server isn't verified yet” in the console. If the server is removed from the community, the resource prints “This server is no longer in any Huddle community”, stops calling Huddle and also lets everyone in.

## Staff desk (from 1.4.0)

It's turned on in Huddle, not in `server.cfg`: in the server window, **Resource and keys > Staff desk**, the community owner accepts the data processing terms and presses **Turn on the staff desk**. Anyone with the Huddle permission **View the staff desk** sees the player list and their records; with **Moderate in the server** they can also act. While no staff member is looking, the resource doesn't send the list.

- **Actions**, always on a single person: an on-screen and chat message, a warning they must accept with "Got it" (E key), removal with a reason, revive and freeze or unfreeze. Revive uses your framework's ambulance resource (`esx_ambulancejob`, `qb-ambulancejob` or `qbx_medical`); without it, it isn't offered. Freezing needs OneSync. Each action writes a console line (`[huddle] Rafa · removal · #12 Moli: reason`), so it also ends up in txAdmin's logs.
- **Client script.** 1.4.0 ships `cliente.lua`, without NUI, which only shows staff messages and warnings and keeps frozen players frozen. It reads nothing from the player's device.
- **Notice on join.** The first time someone joins with the desk on, the connection screen tells them what the server keeps, with a **Got it** button (20 seconds at most; then it carries on by itself). The resource remembers in its `KVP` that they saw it, by license fingerprint, and shows it again if the text changes. That mark carries the date and is deleted by itself if the person doesn't come back within a year. Say it in your server rules too.
- **`/privacy`** (or `/privacidad`) shows that text and the link to the policy. **`/privacy delete`** (or `/privacidad borrar`) gives the player a 30-minute code to delete their record at huddlegamers.com/en/privacidad/fivem, without an account and without giving any more data. You'll get a notice for every deletion.

## Linking with a number (from 1.7.0)

Anyone who presses “Join” in Huddle and connects within the next five minutes sees a two-digit number on the connection screen and chooses it in Huddle, without copying the code. People with permissions on the server type it instead. There is only one try per connection; the code stays below and is all that shows if they miss, if more than two people connect at once or if nobody has pressed “Join”.

Getting the number right doesn't link anything yet. The resource shows “You're about to join as {name} (@username) on Huddle Gamers” and waits: only “Yes, that's me” creates the link. With “That's not me”, on disconnecting or if it expires, nothing is linked and the code remains. The number question only shows up with one or two people connecting at once; with more, Huddle explains it and points to the code.

A link made with the number gives access, the allowlist and the queue, but not staff status or ACE groups. If that person later gets permissions in the community, the resource tells them on the connection card and, if they're already playing, once in their chat: they have to confirm it's them by typing the number or with the code.

**Removing a link from the game.** A player types `/huddle unlink` in the chat and the number link of their own game account is deleted, with no time limit. The server uses the license of whoever types it, so nobody can remove someone else's. Links made with the code or with Cfx.re are removed in Huddle.

## Sanctions (from 1.5.0)

They come with the staff desk: you don't need to touch `server.cfg`. They're issued, shortened and lifted on Huddle, and a person always decides.

- **Signed list.** Huddle sends each active suspension with its reference, end, message, the person's fingerprints and an HMAC-SHA256 signature with the same key as orders. The resource checks every signature, stores the list in its `KVP` and applies it itself. If a list arrives cut short, tampered with or with another server's salt, it's ignored, the console says so and the last good one stays. With Huddle down, each suspension ends on time.
- **On connect**, before the allowlist and the queue, it compares the fingerprints of whoever joins. If an identifier or their Huddle account matches, they can't join and see the reason, the end and the reference; their new fingerprints are added to the suspension. If only 2 device fingerprints match, they can't join either, but their fingerprints aren't added. If a single device fingerprint matches, they join and staff get a notice to decide.
- **Shared computers.** The resource counts the different people who have matched a suspension by device only, even if they aren't there at the same time and across restarts. If there are more than 3, it lets them all in, both on connect and those already playing, and staff see them in Sanctions. The IP is never used.
- **Someone who is inside** is removed when the suspension arrives, with the same rules.
- **Without a connection to Huddle**, notices and txAdmin copies are kept in the `KVP` (200 at most) and sent when the link is back or over HTTPS.
- **If something fails** while checking someone's sanctions, they're let in and the console says so: an error doesn't lock everyone out.
- **txAdmin.** The resource listens to `playerBanned`, `playerWarned`, `playerKicked` and `actionRevoked` and copies them to the Huddle record with the reason and who issued it. Identifiers and tokens are turned into fingerprints inside the server. Huddle doesn't create or lift bans in txAdmin: they're two separate lists.
- If you turn off **Sanctions** or the staff desk, or remove the server, the resource deletes the list: suspended people can join again. Turning off only **Connected players and profile** doesn't affect sanctions.

**To update from 1.4.0**, replace the `huddle` folder and restart the server. With 1.4.0, Huddle doesn't let you sanction; everything else stays the same.

## Live map (from 1.6.0)

It's off by default and needs both things: the community owner, with two-step verification on, turning on **Live map** in Huddle, under **Allowlist and roles**, and this line in `server.cfg` before `ensure huddle`:

```cfg
set huddle_mapa 1
```

It needs the staff desk on and OneSync. In Huddle, people with the **View the staff desk** and **View the server map** permissions can see it, 5 at a time at most. Opening it, closing it and following someone go into the **Log**.

- **What it reads.** Each player's position, heading, speed, vehicle type (car, motorbike, aircraft or boat) and instance (`routing bucket`), always from the server. `cliente.lua` isn't involved in reading it.
- **When.** Only while someone on staff is looking: every 2 seconds up to 500 players, every 3 up to 1,000 and every 5 above that. Someone being followed, every second. With nobody looking, no position leaves the server.
- **What it costs.** Reading is spread across ticks, 250 players at most in each. If the server is struggling (3 ticks over 100 ms within 10 seconds, or one over 250), the map rests for 30 seconds and says so in Huddle.
- **Notice on join.** With `huddle_mapa 1`, the text also says that staff see your position on the map, so it's shown once more to people who had already seen it. Anyone already inside when the map is turned on sees it once on screen and in the chat.

### Traced plan (from 1.7.0)

With the map on, the resource draws your server's roads from the **game's traffic**, not from players or images of the game.

- **What it reads.** Every 5 seconds it looks at the cars, motorbikes and pedestrians the game creates that are moving. It skips players, vehicles with someone in them (that's why it checks which vehicle each player is in, without storing or sending it), parked ones, anything created by scripts and other instances. For each one it only notes the 10-metre cell, the height and whether it's a car or a pedestrian.
- **What it sends.** Once an hour (every 6 in saving mode), a batch with those cells and their counts, 160 KB at most, and then it forgets it. It has no names, identifiers or anything that says who was playing.
- **What it costs.** It's spread across ticks: 500 entities at most in each and 4,000 per sample; with more, they take turns. If the server is struggling, it rests too.
- **When it shows.** A cell appears on the plan once traffic has been seen there in **3 different hours**, and the plan changes **once a day**: what reaches 3 today is shown tomorrow. A one-off trip is never shown. Anything that doesn't reach 3 isn't shown in any way, and Huddle deletes it after 30 days at most.
- **What can be guessed.** The game only creates traffic around players. On a server with one or two people, the plan lets staff guess the areas they always go to; never who, at what time or in what order.
- **What to expect.** It takes time. For the first few days you only see the grid, and saving mode takes longer because each 6-hour batch counts as one. If your server removes the game's cars and pedestrians, there are no roads to draw.
- **Starting again.** The owner can press **Delete the plan** in Huddle, in **Server zones**, below the map. That also deletes what isn't shown yet and what the resource had noted in that hour. If you remove the server from Huddle or transfer it to another community, it's deleted too.

**To update from 1.5.0 or 1.6.0**, replace the `huddle` folder and restart the server; there are no new settings. With 1.6.0 the map keeps working with the grid; the footfall layer that version sent is no longer used and Huddle discards it. With an earlier version, Huddle says the map needs 1.6.0 and everything else stays the same.

### Your own map (from 1.8.0)

In Huddle you can use an image or tiles **you already have on your website** as the map base. Huddle doesn't download or store them: your staff's browser asks your website for them. Only the community owner can set it up, with two-step verification.

- **Calibrating from the game.** With the calibration window open in Huddle, go to a spot that's easy to recognise and type `/huddle_punto 1` in the chat (then `2` and, if you like, `3`). Your X, Y position goes into the table in Huddle; then mark that same spot on your image.
- **Who can use it.** Only the owner, with their game account linked and while calibrating. For anyone else, the command answers that it isn't for them and nothing leaves the server.
- **What it sends.** The point number, X, Y, your number on the server and a fingerprint of your license to check it's you. Nothing else, and only when you type it.

**To update from 1.6.0 or 1.7.0**, replace the `huddle` folder and restart the server; there are no new settings. Your map works with those versions too: you just have to type the coordinates by hand.

## Settings in `server.cfg`

| Convar | Default | What it does |
|---|---|---|
| `huddle_clave` | (empty) | The resource key. Without it, the resource doesn't connect |
| `huddle_verificacion` | (empty) | The verification token Huddle gives you. It goes with `sets`, not `set` |
| `huddle_url` | `https://huddlegamers.com` | Huddle Gamers address. `https://` only (or `http://127.0.0.1` for testing) |
| `huddle_idioma` | `es` | Language for in-game messages: `es` or `en` |
| `huddle_marco` | `auto` | Roleplay framework: `auto`, `ninguno` (none), `esx`, `qbcore` or `qbox` |
| `huddle_si_cae` | `cerrar` | What to do if Huddle isn't responding **and** there's no saved list yet: `cerrar` (nobody gets in, not even staff, until Huddle responds for the first time) or `abrir` (anyone gets in). Once there's a saved list, the list decides: until it expires (7 days) the people on it can join, and after that only its staff |
| `huddle_enlace` | `auto` | `auto` opens the live link to Huddle when the server is verified; `http` turns it off and the resource only uses HTTPS |
| `huddle_esx_grupos` | `admin` | ESX only: ESX groups Huddle manages, highest first (for example `superadmin,admin`) |
| `huddle_zona` | `Europe/Madrid` | Time zone used to show when a suspension ends (for example `America/New_York`) |
| `huddle_mapa` | `0` | With `1`, allows the live map. You also have to turn it on in Huddle |

Everything else is set on Huddle, under **Huddle resource**: what the key can do, the allowlist role, staff roles, ACE groups, priority, reserved slots and priority minutes after a drop.

## ACE groups

For each role you choose, the resource runs `add_principal identifier.license:… group.<name>` on join and `remove_principal` on leave or when the role changes. If the resource stops or restarts (`restart huddle`, or a crash), on start it removes the groups it had granted and grants them again within a few seconds to anyone still in who still has the role. Recommendations:

- Use groups **only** Huddle manages (for example `hg_police`) and give them in `server.cfg` only the commands they need, one by one (`add_ace group.hg_police command.something allow`), not all of them (`command`).
- Whoever has the manage community permission on Huddle decides which role grants which group. Don't map roles to groups you don't want to delegate, such as `admin` (`group.admin`), and never delegate `add_ace`, `add_principal`, `exec`, `stop`, `ensure` or `quit`.
- Don't also add those groups by hand with `add_principal` in `server.cfg`: the resource removes them when the player leaves.
- Group names may only contain lowercase letters, numbers, `-` and `_`, up to 32 characters. The resource checks the license and the name before touching the console.

## Roleplay frameworks

Adapters live in `adaptadores/` and are deliberately small:

- **ninguno** (none): ACE only.
- **QBCore**: ACE and, when groups change, `QBCore.Commands.Refresh` so commands update. QBCore permissions are its own groups (`qbcore.god`, `qbcore.admin`, `qbcore.mod`): to make a Huddle group inherit one, use `add_principal group.hg_mod qbcore.mod` (with `add_principal`, not `add_ace`). It gives everyone with the role all the commands of that level.
- **Qbox**: Qbox already checks permissions with ACE; nothing else is needed.
- **ESX**: ACE and, if one of the `huddle_esx_grupos` groups is among the player's, `xPlayer.setGroup()` with the highest one (or `user` if none is left). It only touches players whose ESX group is `user` or one in that list. ESX loads the player after they join: the group is set when `esx:playerLoaded` arrives and, if that event never comes, on the next heartbeat.
- On **QBCore**, commands are refreshed when `QBCore:Server:PlayerLoaded` arrives.

## Chat notices (Huddle RP)

They're posted by **Huddle RP**, the official Huddle Gamers helper. There's one for every community and Huddle runs it: no separate program and no token to keep.

1. In Huddle Gamers, open **Settings > Game servers**, expand “Huddle resource” on your server and select **Install Huddle RP**. You'll see its permissions (see channels and write in them) before you accept. You need the manage helpers permission.
2. Tick **Chat notices with Huddle RP**, choose the channel for txAdmin notices, the channel for joins and leaves and which notices you want, then save.
3. Nothing changes in `server.cfg`: the resource sends the notices with its usual requests. If Huddle RP isn't installed, the console says so once.

A server's notices only go to its own community. If you remove Huddle RP in Settings > Helpers, it stops posting right away. Huddle caps it at 60 messages per hour per server.

## Data

The resource sends Huddle the Rockstar license (`license:`) and, if present, the Cfx.re identifier (`fivem:`) of whoever connects, plus the list of linked players currently in (their player number and Huddle identifier). With chat notices on, it also sends txAdmin notices as txAdmin gives them (who issued them, the reason and the in-game name of the person affected) and who joins and leaves (only their Huddle identifier, if they have one). Nothing else: no IPs and no in-game chat. Huddle only uses that player list and those joins and leaves for people with a linked account in your community who have already joined that server; for anyone else it returns no name and no roles. To remove groups after a restart, the resource stores on your server (in its `KVP` store) the player number, license, Huddle identifier and groups of whoever is in, and deletes it when nobody is left. The list saved in `cache-lista.json` only holds SHA-256 hashes of licenses, signed by Huddle with a key derived from yours: if anyone edits it, the resource discards it. With the staff desk on, it also sends, for each player who joins, their in-game name and **fingerprints** of their identifiers (license, license 2, Discord, Cfx.re and Steam) and of up to 6 device tokens: the resource computes on your server a SHA-256 of each one mixed with a salt specific to your server that Huddle gives it, and only sends 16 bytes; never the IP or identifiers in clear. With that Huddle keeps a minimum record that's deleted one year after the last visit. While a staff member is looking, it sends the player list (number, name, ping, seconds on this session, the first 8 characters of the license fingerprint and whether they've linked their account), which Huddle doesn't store. With the map on it also sends, while a staff member is looking at it, each player's position, heading, speed, vehicle type and instance, which Huddle doesn't store either, and once an hour the 25-metre cells that 3 or more different people went through, without saying who. More in the Huddle Gamers privacy policy, sections 2.18 and 2.19.

## Troubleshooting

- **“The key isn't valid”**: the key was changed or the resource was disconnected on Huddle. Create a new one and update `server.cfg`.
- **“This server isn't verified yet”**: `sets huddle_verificacion "hgv-…"` is missing from `server.cfg`, or you haven't pressed **Check** on Huddle. Use `sets` (not `set`) and restart.
- **“This server is no longer in any Huddle community”**: it was removed from the community, for example when ownership checks arrived. The owner has to add it again and verify it; the old key no longer works.
- **“The resource can't change ACE groups”**: the two `add_ace resource.huddle command.…` lines from the installation are missing.
- **Nobody can join when Huddle isn't responding**: it's the first start and there's no saved list yet. Wait for it to connect once, or set `huddle_si_cae abrir` in the meantime, and switch back to `cerrar` once it works: with `abrir`, while there's no saved list, anyone gets in.
- **Someone with the role can't join when Huddle isn't responding**: they had never joined this server with a linked account, so they aren't on the saved list. They'll get in once Huddle is back.
- **Huddle goes down while someone is looking at the link code**: after two attempts with no answer, the resource decides with the saved list instead of waiting out the code's 10 minutes.
- **The map says a line is missing in `server.cfg`**: add `set huddle_mapa 1` before `ensure huddle` and restart the resource.
- **The map says it needs OneSync**: turn it on with `set onesync on` and restart the server. Without OneSync, the server doesn't know where each player is.

## Tests

`pruebas/pruebas.lua` runs the whole resource with a harness that imitates FXServer functions (no game or server needed). It needs Lua 5.4 or newer:

```sh
lua pruebas/pruebas.lua
```

The tests for `enlace.js` (reconnection, `ping` and falling back to HTTPS) live in the Huddle repository and run on Node.

## License

MIT, © Huddle Gamers. You can use, read, change and adapt it for your server; the full text is in [LICENSE](LICENSE). `vendor/ws` belongs to its authors, also under the MIT licence ([vendor/ws/LICENSE](huddle/vendor/ws/LICENSE)).
