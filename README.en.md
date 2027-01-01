# “huddle” resource for FiveM servers

[Español](README.md)

**Full guide, from start to finish:** https://huddlegamers.com/en/help/fivem/step-by-step

- [Sample server.cfg for ESX, QBCore, Qbox and no framework](https://huddlegamers.com/en/help/fivem/server-cfg)
- [Every setting (convars)](https://huddlegamers.com/en/help/fivem/convars)
- [Final check and console messages](https://huddlegamers.com/en/help/fivem/check-and-console)
- [Server resources: turning them on, protected ones and results](https://huddlegamers.com/en/help/fivem/server-resources)
- [Server performance: whether it's doing well, and what to do](https://huddlegamers.com/en/help/fivem/server-performance)
- [Reports from the game](https://huddlegamers.com/en/help/fivem/reports)
- [Appeals](https://huddlegamers.com/en/help/fivem/appeals)
- [Announcements](https://huddlegamers.com/en/help/fivem/announcements)
- [Automatic updates](https://huddlegamers.com/en/help/fivem/automatic-updates)

Open-source Lua server resource that connects your FiveM server to your Huddle Gamers community. With it:

- **Link game accounts.** People who connect without a linked account see a code on the connection screen and paste it into Huddle Gamers. If they already linked their Cfx.re account on Huddle, are members of your community and have turned on “Let my communities' FiveM servers recognize me” (it starts off; showing the account on their profile isn't enough), they join without a code. If they turn it off, unlink Cfx.re or leave your community, Huddle deletes those links right away and asks them for the code again. The link works on your community's servers, not other communities', so no server can impersonate someone in another community.
- **Allowlist by role.** Only people with the role you choose in the community can join. Everyone else gets a message telling them what's missing.
- **If Huddle isn't responding**, the resource uses the last good saved list (signed by Huddle). That list only includes people who have already joined **that** server with a linked account: a member with the role who has never joined can't get in until Huddle is back. Staff on the list always get in, even if the list has expired.
- **Roles to ACE groups.** Each Huddle role can grant an in-game group (`group.hg_police`, `group.hg_ems`…). If you change someone's role on Huddle, the group changes within about 10 seconds (about 2 minutes with the live link), without reconnecting.
- **Priority queue by role**, with reserved slots for staff and a few minutes of priority for people who drop.
- **txAdmin restart countdown** in the community sidebar on Huddle.
- **Staff desk (from 1.4.0).** If the community owner turns it on in Huddle, staff see live who's playing (name, number, ping, time on this session and whether they've linked their account), open each player's record and can message, warn, remove, revive or freeze them from Huddle.
- **Sanctions (from 1.5.0).** Staff suspend from Huddle, with a reason, a duration and evidence. The resource stores the signed list and applies it on connect, even if Huddle doesn't respond.
- **Reports from the game (from 1.14.0).** Players type `/report` and what happened, and it reaches staff in Huddle, with where they were and who was nearby. The staff reply shows in the game.
- **Appeals (from 1.14.0).** Someone who's suspended sees a one-time code on the connection screen to appeal at huddlegamers.com/en/appeal. Another staff member resolves it and the result reaches the game right away.
- **Live map (from 1.6.0).** If you turn it on, staff with permission see in Huddle where each player is while they're looking. Off by default. No position is stored. From 1.7.0, roads are drawn from the game's own traffic. From 1.10.0, the server can let you know what happens in the zones you choose.
- **Server resources (from 1.11.0).** The community owner sees the server's resources in Huddle and can start, stop and restart them. Off by default.
- **Announcements (from 1.16.0).** Staff write an announcement in Huddle and everyone playing sees it, in a banner at the top and in the chat. With `/announce`, they post in a community channel from the game.
- **Server performance (from 1.15.0).** In Huddle you see whether your server is doing well, so-so or badly, and what to do. From 1.17.0, also hitches, errors, which resource uses the most and a year of history. Off by default.
- **Automatic updates (from 1.9.0).** New versions of the resource install themselves, with two signatures your server checks. It's on by default and you can turn it off.
- **Chat notices with Huddle RP.** txAdmin notices (scheduled or cancelled restart, shutdown, bans, kicks, warnings and announcements) and server joins and leaves, grouped every 2 minutes, show up in the channels you pick in your community.

Huddle Gamers is a tool for your community: the resource doesn't sell advantages, doesn't show in-game ads and doesn't charge for the allowlist or queue priority, which only depend on the roles you give. Huddle+ gives nothing inside FiveM. If you charge for anything on your server, follow the Cfx.re creator rules: no selling advantages and no ads or sponsorships inside the game.

## How it works

The resource connects **to** Huddle Gamers over HTTPS (`PerformHttpRequest`) with a key from your community. Huddle never connects to your server, so no ports need opening and it doesn't run into FXServer's limits. Requests are batched: at most one per second, carrying every new connection from that second, plus a heartbeat every 10 seconds with linked players and a signed list every 10 minutes.

**Live link (from 1.3.0).** If the server is verified, the resource also opens an outgoing WebSocket to Huddle (`enlace.js`). To open it, it asks over HTTPS, with the key, for a single-use ticket that lasts 30 seconds and sends it in the WebSocket `Authorization` header: neither the key nor the ticket goes in the address. It runs on Node 22 (`node_version "22"` in `fxmanifest.lua`). If Huddle asks it to wait (`espera`), it holds back what it sends; if Huddle closes with 4008 (too many messages in a row) it tries again after at least a minute, and with 4029 (daily cap) after at least an hour. Against a Huddle without the link, it tries again after 5, 10, 20 and 40 minutes and then every hour. New connections go over the link straight away, and the heartbeat every 60 seconds, only if something changed (with a refresh every 2 minutes). From 1.8.1 it also sends how many people are in and how many fit, just the two numbers: when they change, at most every 5 seconds, with a refresh every minute. The keep-alive is the protocol's own `ping` every 30 seconds. If the link drops, the resource goes back to the usual HTTPS on its own within 15 seconds and tries again with growing waits. With `set huddle_enlace http` it never opens. Huddle's orders also come over the link, signed, valid for 30 seconds and checked in the resource. From 1.4.0 they're signed with an order key that Huddle gives the resource when the link opens (derived from a Huddle secret and your key's fingerprint): neither the key nor what Huddle stores about it is enough to forge an order. The WebSocket client is an unmodified copy of [`ws`](https://github.com/websockets/ws) 8.22.0 (MIT) in `vendor/ws`.

## Installation

1. On Huddle Gamers, open your community and, if it isn't there yet, add your server with **Add a FiveM server**, at the top of the sidebar (only the community owner, with two-step verification turned on). In the server window, go to **Resource and keys**. Press **Create resource key** and copy the line it shows. It's only shown once.
2. Download the zip of the latest release from https://github.com/huddlegamers/huddle-fivem/releases/latest, unzip it and copy the `[huddle]` folder, brackets included, into your server's `resources`. It holds two resources: `huddle` and `huddle_actualizador`. Always use that zip and not **Code > Download ZIP**: the bare code doesn't include the file list needed to update itself.
   If you had a version older than 1.9.0, first delete the old `huddle` folder and remove `ensure huddle` and the two `add_ace resource.huddle …` lines from `server.cfg`. The key stays the same. It's the last time you swap the folder by hand.
3. Add to `server.cfg`:

```cfg
set huddle_clave "hgfx.…"
sets huddle_verificacion "hgv-…"
exec @huddle_actualizador/huddle.cfg
```

If your server already works, remove your framework's queue: on QBCore, move the `resources/[standalone]/connectqueue` folder out of `resources` and put `#` in front of `ensure hardcap`, and on Qbox, find `set qbx:enableQueue "true"` and change `true` to `false` right there. Otherwise they clash with the Huddle queue: from 1.12.0, the resource says so in the console. The block for each framework and its whole `server.cfg` are in the [guide](https://huddlegamers.com/en/help/fivem/server-cfg).

The `exec` line starts both resources and gives them only the permissions they need: `huddle` can add and remove ACE groups; `huddle_actualizador` can refresh the resource list and write to the `huddle` folder, and nowhere else. It goes after your framework (ESX, QBCore or Qbox) and after every `set huddle_…` setting. Don't add `ensure huddle` or `ensure [huddle]` as well: `huddle` would start before it has its permissions.

Use `set`, never `setr` or `sets`, for the key, so it isn't sent to players or shown in the server list. The verification line, on the other hand, goes with `sets`, because it has to show in the server's public data; it isn't secret and can stay visible.

4. Restart the whole server. On Huddle, “Status and first-time setup” switches to “Connected” within a few seconds. Press **Check** in “Ownership and verification”: the console will say “Server verified and link with Huddle Gamers open”.

## Automatic updates (from 1.9.0)

The `huddle_actualizador` resource installs new versions of `huddle` by itself. It's on from the start and you don't have to do anything.

- **When:** it asks Huddle on start, every hour and when Huddle tells it to. It waits until nobody is joining or in the queue, 10 minutes at most, and restarts only the `huddle` resource. People who are playing stay connected. People who were joining get their place in the queue back.
- **What it checks before writing:** two signatures, one from whoever builds the version and one from whoever approves it with a fingerprint on their phone. Your server checks them with the keys in `llaves.json`; Huddle doesn't do it for you. Without both, nothing is installed, even if someone broke into Huddle. It also checks that the version is newer, that it hasn't expired and that every file is the signed one.
- **If it goes wrong:** it saves a copy first. If the new version doesn't start or can't reach Huddle, it goes back to the previous one by itself. The only exception: if the new version works but can't reach Huddle, and the previous one is no longer allowed for security reasons, the new one stays and the next one is installed when it comes out. We let you know on Huddle.
- **If you changed files in `huddle`:** it doesn't overwrite them. On Huddle you choose **Update and save a copy of my changes**, and the copy stays in `huddle_actualizador/cambiados`.
- **How many per day:** it stops if 3 versions fail or are undone in 24 hours, or if 10 that work are installed, and carries on by itself once that time has passed. That's from version 1.1.0 of `huddle_actualizador`; earlier ones stopped at 3, whether they worked or not. The helper doesn't update itself: to get the new one, copy `[huddle]` from the zip once.
- **If Huddle isn't responding:** nothing happens, your server keeps the version it has. If it had just installed a new one, it waits for Huddle to come back before confirming it.

To turn it off, use **Resource and keys > Automatic updates** on Huddle, or on the server itself: leave a single `set huddle_actualizar 0` line in `server.cfg`, before the `exec` line. The server setting overrides the one on Huddle.

**If you stop `huddle` with `stop huddle`** while a version is being tried, the helper doesn't start it: it puts the previous files back and tries again once `huddle` is running. **If you copy another version** of `[huddle]` over yourself, it respects it and carries on from there.

**Going back by hand:** stop the server, add `set huddle_actualizar 0`, replace the `[huddle]` folder with the one from the zip of the version you want and start the server. When you want new versions again, remove that line.

The helper never updates itself and never touches `huddle.cfg`, `server.cfg` or other resources. If it ever has to change, the release notes will say so.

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

**To update from 1.4.0**, follow the installation steps and restart the server. With 1.4.0, Huddle doesn't let you sanction; everything else stays the same.

## Appeals (from 1.14.0)

They come with sanctions: there's nothing to turn on and no new lines in `server.cfg`.

- **The code.** When it turns away someone who's suspended, the resource asks Huddle for an 8-character code and shows it on a card. It works for 30 minutes and only once, and the card warns not to show it. It only gives access to that sanction. A new code cancels the previous one; when it's used from a different Huddle account, the one that got in earlier with a code stops seeing the sanction and can't appeal. Only fingerprints travel to Huddle, and Huddle stores the code as a fingerprint.
- **Who gets one.** Anyone who matches by an identifier or by their Huddle account. If they only match by device, they don't: the sanction may be someone else's.
- **If there's already an appeal.** If it was sent from a Huddle account that isn't linked to the game, the card keeps giving a code until it's reviewed: whoever sent it uses the code from the same account and loses nothing; anyone else replaces it with their own, once. If it's already been replaced, the card says so and asks them to give the staff the reference. Once it's reviewed, unused codes stop working. If the linked account sent it, the card says it's pending.
- **Limits.** 6 codes per sanction and 120 per server every hour. Reconnecting shows the same one while it has more than 5 minutes left.
- **Without the live link** (with `huddle_enlace http`, or if Huddle doesn't answer within 4 seconds), the reason shows without a code and they're told to reconnect later. With a linked account they can appeal from Huddle.
- **The result.** If it's lifted, they can join when they reconnect; if it's shortened, they see the new date; if it stays, the card says so, even with Huddle down.

**To update from 1.12.0** you don't need to change anything. Earlier versions keep applying sanctions, but don't show the code.

## Reports from the game (from 1.14.0)

They come with the staff desk: they turn on with it and you turn them off in **Allowlist and roles**, under **/report from the game**.

- **Sending one.** `/report` or `/reporte` and what happened. If it's about someone, their number with `#`: `/report #12 is ramming cars`. One every 2 minutes, 3 open per person and 200 per server.
- **What it carries.** Who sends it, the text, the time, where they were and who was within 30 meters in the same instance. The position needs OneSync. No screenshot.
- **If it doesn't arrive,** the player knows: with no connection to Huddle, the game says it wasn't sent and doesn't use up their turn.
- **Anyone who has just left** is remembered for 24 hours (1,000 people at most) by their number, also after a `restart` of the resource. When the server restarts, numbers start over: as soon as someone gets a number, whoever had it before is forgotten. To tell them apart, the resource sets the `huddle_arranque` convar when it starts; don't write it yourself.
- **The staff reply** shows on screen and in the chat. If they've left, when they come back within the next 24 hours.
- **Another resource with the same command.** Huddle doesn't take it over: it uses whichever is free and says so in the console. To choose another name:

```cfg
set huddle_reporte "helpme"
```

- **Movement snapshot.** Off by default. Each report keeps 2 minutes of movement of whoever reports and of anyone who came within 100 meters. It needs the map, the owner turning it on in **Reports** and this line:

```cfg
set huddle_mapa_instantanea 1
```

While it's on, the server keeps the positions of the last 2 minutes in its memory. They don't leave it if nobody reports. The notice on joining tells players about it.

- **If someone on your staff appears in a report,** Huddle hides who sent it from them, under [the conditions in the guide](https://huddlegamers.com/en/help/fivem/reports#quien).

## Announcements (from 1.16.0)

- **From Huddle to the game.** The **Announce** button in the server window, for those with the **Announce in the server** permission. Up to 180 characters. **Notice**: 8 seconds. **Urgent**: 12 seconds, in red and with a sound. One per minute and 20 per hour on each server.
- **Who sees it.** Everyone playing, in a banner at the top and in the chat. Anyone loading sees it once they finish, if 2 minutes haven't passed. With the game menu open, the banner waits up to 5 minutes.
- **With txAdmin.** txAdmin still shows its own announcements; Huddle doesn't repeat them on screen. If txAdmin has just announced something, the Huddle one waits 10 seconds.
- **The text** shows as written in the chat. The banner drops emoji, which the game's font doesn't have, and swaps `~` and `<`, which the game uses for formatting.
- **From the game to Huddle.** `/announce` or `/anuncio` and the text: Huddle RP posts it in the channel the owner chooses in **Notices and channels**, always signed with the in-game name. 10 per hour. It works for anyone with the ACE group chosen there or the `huddle.anuncio` permission:

```cfg
add_ace group.admin huddle.anuncio allow
```

- **Another resource with the same command.** Huddle doesn't take it over: it uses whichever is free and says so in the console. To choose another name:

```cfg
set huddle_anuncio "board"
```

## Live map (from 1.6.0)

It's off by default and needs both things: the community owner, with two-step verification on, turning on **Live map** in Huddle, under **Allowlist and roles**, and this line in `server.cfg` before the `exec` line:

```cfg
set huddle_mapa 1
```

It needs the staff desk on and OneSync. In Huddle, people with the **View the staff desk** and **View the server map** permissions can see it, 5 at a time at most. Opening it, closing it, following someone and checking an area go into the **Log**.

- **What it reads.** Each player's position, heading, speed, vehicle type (car, motorbike, aircraft or boat) and instance (`routing bucket`), always from the server. `cliente.lua` isn't involved in reading it.
- **When.** Only while someone on staff is looking: every 2 seconds up to 500 players, every 3 up to 1,000 and every 5 above that. Someone being followed, every second. With nobody looking, no position leaves the server, not even with zone alerts on.
- **What it costs.** Reading is spread across ticks, 250 players at most in each. If the server is struggling (3 ticks over 100 ms within 10 seconds, or one over 250), the map rests for 30 seconds and says so in Huddle.
- **Notice on join.** With `huddle_mapa 1`, the text also says that staff see your position on the map, so it's shown once more to people who had already seen it. Anyone already inside when the map is turned on sees it once on screen and in the chat.

### Map tools

They work in Huddle with any version that has the map, with no new server settings:

- **Heat now**: where 3 or more people are together at this moment.
- **See who's in an area**: counts and shows who is inside the rectangle you draw right now. The Log keeps the zone and how many people, with no names.
- **Measure**: the metres in a straight line and the heading between two points.
- **Height**: underground, street level, up high or in the air. It's worked out from the roads on the traced plan (1.7.0); where there are no roads yet, it isn't known.
- **Rewind**: what happened since you opened the map, 10 minutes at most. It's only in your browser's memory and it's cleared when you close the map.

### Zone alerts (from 1.10.0)

The server lets you know when something happens in a zone, even if nobody is looking at the map. They're off by default and need both things: the owner turning on **Watch these zones even when nobody is looking** in Huddle, under **Alert rules**, below the map, and this line in `server.cfg` next to the map one, before the `exec` line:

```cfg
set huddle_mapa 1
set huddle_mapa_alertas 1
```

- **What it watches for.** More than N people in the zone, someone entering (with set hours, if you like), a vehicle going over X km/h or someone in a moving aircraft. Up to 4 rules per zone and 16 for the whole server.
- **Where it's checked.** On your server, every 2 seconds (every 3 or 5 with a lot of people), and it stays in its memory. It counts the players shown on the plan, staff included.
- **What it sends.** Only if a rule goes off, and once per zone and minute at most: which rule it is, how many people meet it and the in-game name and number of up to 10. No coordinates.
- **What Huddle keeps.** That alert, visible for 7 days and kept for 8 at most. It shows in **Zone alerts**, next to the map. It doesn't send chat or phone messages, and it doesn't sanction anyone.
- **Notice on join.** With `huddle_mapa_alertas 1`, the text also says that the server may watch zones and how long that's kept. Anyone already inside sees it once.

### Traced plan (from 1.7.0)

With the map on, the resource draws your server's roads from the **game's traffic**, not from players or images of the game.

- **What it reads.** Every 5 seconds it looks at the cars, motorbikes and pedestrians the game creates that are moving. It skips players, vehicles with someone in them (that's why it checks which vehicle each player is in, without storing or sending it), parked ones, anything created by scripts and other instances. For each one it only notes the 10-metre cell, the height and whether it's a car or a pedestrian.
- **What it sends.** Once an hour (every 6 in saving mode), a batch with those cells and their counts, 160 KB at most, and then it forgets it. It has no names, identifiers or anything that says who was playing.
- **What it costs.** It's spread across ticks: 500 entities at most in each and 4,000 per sample; with more, they take turns. If the server is struggling, it rests too.
- **When it shows.** A cell appears on the plan once traffic has been seen there in **3 different hours**, and the plan changes **once a day**: what reaches 3 today is shown tomorrow. A one-off trip is never shown. Anything that doesn't reach 3 isn't shown in any way, and Huddle deletes it after 30 days at most.
- **What can be guessed.** The game only creates traffic around players. On a server with one or two people, the plan lets staff guess the areas they always go to; never who, at what time or in what order.
- **What to expect.** It takes time. For the first few days you only see the grid, and saving mode takes longer because each 6-hour batch counts as one. If your server removes the game's cars and pedestrians, there are no roads to draw.
- **Starting again.** The owner can press **Delete the plan** in Huddle, in **Server zones**, below the map. That also deletes what isn't shown yet and what the resource had noted in that hour. If you remove the server from Huddle or transfer it to another community, it's deleted too.

**To update from 1.5.0 or 1.6.0**, follow the installation steps and restart the server; there are no new settings. With 1.6.0 the map keeps working with the grid; the footfall layer that version sent is no longer used and Huddle discards it. With an earlier version, Huddle says the map needs 1.6.0 and everything else stays the same.

### Your own map (from 1.8.0)

In Huddle you can use an image or tiles **you already have on your website** as the map base. Huddle doesn't download or store them: your staff's browser asks your website for them. Only the community owner can set it up, with two-step verification.

- **Calibrating from the game.** With the calibration window open in Huddle, go to a spot that's easy to recognise and type `/huddle_punto 1` in the chat (then `2` and, if you like, `3`). Your X, Y position goes into the table in Huddle; then mark that same spot on your image.
- **Who can use it.** Only the owner, with their game account linked and while calibrating. For anyone else, the command answers that it isn't for them and nothing leaves the server.
- **What it sends.** The point number, X, Y, your number on the server and a fingerprint of your license to check it's you. Nothing else, and only when you type it.

**To update from 1.6.0 or 1.7.0**, follow the installation steps and restart the server; there are no new settings. Your map works with those versions too: you just have to type the coordinates by hand.

## Server resources (from 1.11.0)

It's off by default and only **the community owner** can use it. All three are needed: two-step verification on their account, ticking **Server resources** in Huddle, under **Allowlist and roles**, and adding these lines to `server.cfg`:

```cfg
set huddle_consola 1
set huddle_consola_protegidos "oxmysql,es_extended"
add_ace resource.huddle command.ensure allow
add_ace resource.huddle command.stop allow
add_ace resource.huddle command.restart allow
add_ace resource.huddle command.refresh allow
```

If any of them is missing, Huddle says which one and sends no action. That way, someone who got into your Huddle account couldn't touch a server that doesn't have them.

- **What you see.** Under **Server**, each resource with its status, version, author and description, taken from its `fxmanifest.lua`.
- **What you can do.** Start, stop, restart and look for new resources. There's no console: the resource only accepts those actions, signed, and a name it has just listed itself. Stopping asks you to type the name and a two-step verification code; restarting does too if someone is playing.
- **What can't be touched.** `huddle`, `huddle_actualizador`, `monitor` (txAdmin), the ones FXServer doesn't let a script stop (`chat`, `spawnmanager`, `mapmanager`, `baseevents` and `sessionmanager`), the ones you put in `huddle_consola_protegidos` (by their name or by one they offer with `provide`, such as `mysql-async`), and any that a running protected resource depends on. Replace the example names with your database and your framework.
- **Resources that depend on another.** When a resource stops, FXServer also stops the ones that list it as a `dependency` in their manifest and doesn't start them again. Huddle shows them before you confirm and, on a restart, the resource starts them again.
- **What really happened.** The resource checks the status after each action and says whether it started, didn't start or stopped right away. When you stop one, it names only the ones that went down with it, and separately any we hadn't warned you about. If the server goes down halfway through an action, the Log says "no answer from the server" within a minute at most. A resource with a script error can still show as "Running": the error is in the server console.
- **Limits.** 30 actions per hour on each server. The ones your server turns down without doing anything (it was already running, it's protected, a permission is missing…) don't count; the ones left without an answer do. None while a new version of `huddle` is being installed.
- **What's recorded.** Who, which resource, when and how it ended, in the **Log**, plus a line with `[huddle]` in the server console.
- **What it costs.** Nothing if nobody has the tab open. While it's open, the resource checks the statuses every 5 seconds and only sends what changes.

**To update from 1.10.0**, there's nothing to change if you don't want to use it.

## Server performance (from 1.15.0)

Under **Server > Health** you see whether your server is doing well, so-so or badly. To turn it on:

1. Turn on two-step verification on your Huddle account.
2. Under **Allowlist and roles**, tick **Server performance (probe)**. Only the community owner can.
3. Add this line to `server.cfg`, above the Huddle lines you already have, and restart the server:

```cfg
set huddle_sonda 1
```

- **What it measures.** FXServer's three threads (reading `/perf/` on `127.0.0.1`), the time between ticks, the process memory and what the machine has left, how many vehicles, pedestrians and objects there are, ping with no names, how many resources are running and seven `server.cfg` settings: `sv_maxclients`, `sv_enforceGameBuild`, `onesync`, `sv_pureLevel`, `sv_endpointPrivacy`, `sv_scriptHookAllowed` and `sv_filterRequestControl`. To know where `/perf/` is, it also reads `netPort`.
- **If `/perf/` has a password**, set `set huddle_sonda_perf "user:password"` with the same details. It's only used on the machine itself and isn't sent to Huddle. At the start and every 5 minutes it tries without the password: if `/perf/` answers, Huddle warns you that it's open. It doesn't follow redirects.
- **Health is only measured while someone is looking.** It stops when the tab is closed or hidden and after 10 minutes without touching anything. It runs in bits of 1 ms at most, measures what it uses and slows down if it goes over 0.5 ms per tick on average. If a tick takes more than 100 ms, it stops for 30 seconds, even if someone closes the tab and opens it again. FXServer doesn't let some things be split: counting each kind of entity and listing the resources. If one takes over 1 ms, it waits 5 minutes; if it takes over 5 ms, it isn't repeated until the tab is opened again.
- **Moderation always goes first.** The probe sends nothing while there are batches, bans or player records waiting, and it has its own allowance in Huddle. Each person looking has their own too.
- **If it fails, only the probe turns off.** After 3 errors it turns off, says so in the console and in Huddle, and comes back when `huddle` restarts. Everything else carries on.
- **It runs nothing in the console and opens no server files**, unless you turn on "Measure" or the txAdmin log, both below. The readings carry no names, licences or IP addresses. From errors, it removes the ones it recognises. Huddle doesn't store the "Health" readings.

### Hitches, errors, history and measuring (from 1.17.0)

- **Hitches.** When the server freezes for more than 150 ms, it notes the time, how long it lasted and what happened in the 30 seconds before: resources that started or stopped, how many people joined or left, and errors. It sends them grouped: every minute if someone is looking and, if not, every 15 minutes. Huddle keeps them for 7 days.
- **Errors.** Database errors are reported by oxmysql through its `oxmysql:error` event. Script errors are in the txAdmin log. To read it, add `set huddle_sonda_registro "auto"`, or the full path of your `fxserver.log`. **FXServer versions from 2026 don't let a resource read files outside its folder.** If yours is one of them, Huddle says so and doesn't try again. Before they leave your server, the IP addresses, identifiers, emails, links, passwords and user paths the resource recognises are removed. One may slip through, and so may a person's name written inside an error. Huddle keeps them for 7 days, and the owner can delete them sooner.
- **History.** The owner turns it on in **Server > History**. Every 15 minutes it sums up threads, memory, players and entities, and sends one message an hour. If Huddle doesn't answer, it keeps up to a day and sends it later. It also notes restarts and which resources change version. Huddle keeps 90 days by hour and 1 year by day. It carries no names.
- **Measure.** It tells you which resource uses the most time, with FXServer's profiler. The owner asks for it, with two-step verification, once every 10 minutes at most. It needs these two lines:

```cfg
set huddle_sonda_medir 1
add_ace resource.huddle command.profiler allow
```

  With them, `huddle` runs `profiler record`, `profiler resource`, `profiler record stop` and `profiler save`, and nothing else. The result is written to its own folder, summed up right there and deleted. Only the summary goes to Huddle, which keeps it for 30 days. On FiveM Enhanced the result may land in another folder; if it can't be read, Huddle says so.

- **Measure a resource's functions.** With the same two lines, the owner can ask for 10 seconds with the functions of a Lua resource: `profiler resource <resource>`. The name has to be that of a running resource; any other text is rejected.
- **Daily measurement.** The owner picks a window and 10 or 25 seconds. It measures once a day at most, and skips it if more than half the slots are taken or the server is hitching.
- **Alerts.** The owner turns them on, one by one, in **Server > Alerts**. The resource checks them with what it already measures, with no new connections. It alerts once when it starts and once when it's over, with 15 minutes of calm in between. Huddle posts 20 a day at most. They carry no names.
- **Prometheus output.** With `set huddle_sonda_metricas 1` and a token created in Huddle, the server shows its readings at `/huddle/metricas`, on the game port. The token goes in the `Authorization: Bearer` header, never in the address. The resource only knows its fingerprint. Without the line, or if no token was created, it answers 404; with a wrong one, 401. It allows 5 reads a second, and whoever tries wrong tokens doesn't use up the right one's. When you cancel it in Huddle, the server stops accepting it as soon as it connects to Huddle. If the community changes owner, it's cancelled automatically. It isn't encrypted: read it from the same machine or over your own network. None of this reaches Huddle.

The owner sees it, and anyone with the "View server performance" permission, both with two-step verification. [What each reading means](https://huddlegamers.com/en/help/fivem/server-performance).

## Settings in `server.cfg`

| Convar | What it's for | Values | Default | Restart the server? |
|---|---|---|---|---|
| `huddle_clave` | The key that ties your server to your community. Required. Goes with `set`. | The one Huddle gives you: it starts with `hgfx.` | (empty) | Yes |
| `huddle_verificacion` | The proof that the server is yours. Required. Goes with `sets`, because it has to be visible from outside. | The one Huddle gives you: it starts with `hgv-` | (empty) | No, if you also type it in the console |
| `huddle_idioma` | Language of what players read and of the console messages. It's Spanish unless you change it. | `es` (Spanish) or `en` (English), in lowercase | `es` | Yes |
| `huddle_marco` | The roleplay framework your server uses. | `auto` (finds it by itself), `ninguno` (none), `esx`, `qbcore` or `qbox` | `auto` | No, if you also type it in the console |
| `huddle_esx_grupos` | ESX only: the ESX groups Huddle manages. | Names separated by commas, highest first: `superadmin,admin` | `admin` | No, if you also type it in the console |
| `huddle_si_cae` | What to do if Huddle doesn't respond and there's no saved list yet. Once there is one, the list decides. | `cerrar` (close: nobody gets in, not even staff, until Huddle responds for the first time) or `abrir` (open: anyone gets in) | `cerrar` | Yes |
| `huddle_zona` | Time zone used to show when a suspension ends in the game. | The name of yours: `America/New_York` is just an example. If it doesn't exist, the default is used | `Europe/Madrid` | Yes |
| `huddle_mapa` | Allows the live map. You also have to turn it on in Huddle. | `1` allows it; `0` doesn't | `0` | No, if you also type it in the console |
| `huddle_mapa_alertas` | Allows zone alerts. Needs `huddle_mapa` set to `1` and turning them on in Huddle. | `1` allows them; `0` doesn't | `0` | No, if you also type it in the console |
| `huddle_mapa_instantanea` | Allows keeping 2 minutes of movement of whoever was nearby in each report. Needs `huddle_mapa` set to `1` and turning it on in Huddle. | `1` allows it; `0` doesn't | `0` | No, if you also type it in the console |
| `huddle_reporte` | The command for reporting, if you don't want `/report` and `/reporte` or another resource uses them. | Up to 3 names separated by commas, without the slash: `helpme,support` | (empty) | Yes |
| `huddle_anuncio` | The command to announce in Huddle from the game, if you don't want `/announce` and `/anuncio` or another resource uses them. | Up to 3 names separated by commas, without the slash: `board,crier` | (empty) | Yes |
| `huddle_consola` | Allows managing the server's resources from Huddle. You also have to turn it on in Huddle and give the permissions. | `1` allows it; `0` doesn't | `0` | No, if you also type it in the console |
| `huddle_consola_protegidos` | The resources that can't be started, stopped or restarted from Huddle. | Names separated by commas: `oxmysql,es_extended` | (empty) | No, if you also type it in the console |
| `huddle_sonda` | Allows seeing in Huddle how the server is doing. You also have to turn it on in Huddle. | `1` allows it; `0` doesn't | `0` | No, if you also type it in the console |
| `huddle_sonda_perf` | The user and password of `/perf/`, if you set them. It never leaves your server. | `user:password`, the same as `sv_prometheusBasicAuthUser` and `sv_prometheusBasicAuthPassword` | (empty) | No, if you also type it in the console |
| `huddle_sonda_medir` | Lets the owner measure from Huddle which resource uses the most time. | `1` allows it; `0` doesn't. It also needs `add_ace resource.huddle command.profiler allow` | `0` | No, if you also type it in the console |
| `huddle_sonda_registro` | Where the txAdmin log is, to see script errors in Huddle. | `auto` looks for it; or the full path of `fxserver.log` | (empty) | No, if you also type it in the console |
| `huddle_sonda_metricas` | Shows the server's readings to your own Prometheus or Grafana. You also have to create a token in Huddle. | `1` allows it; `0` doesn't | `0` | No, if you also type it in the console |
| `huddle_actualizar` | The resource's automatic updates. This line wins over what Huddle says. | `1` (leave it like this) or `0`, which turns it off | `1` | No, if you also type it in the console |
| `huddle_enlace` | The live link to Huddle. The staff desk and the map need it. | `auto` (leave it like this) or `http`, which turns it off | `auto` | Yes |
| `huddle_url` | The Huddle Gamers address. Don't add it unless we ask you to. | Only addresses starting with `https://` | `https://huddlegamers.com` | Yes |
| `sv_maxclients` | The server's slots. It belongs to FXServer; the Huddle queue works with this number. | A number, from 1 to 2048. Written without `set`. txAdmin puts `48` when it creates the server | `30` | Yes |
| `onesync` | OneSync, from FXServer. Needed to freeze someone, for the map and for `/huddle_punto`. | `on` (leave it like this) or `off`, which turns it off. With txAdmin you change it in its settings, not in `server.cfg` | `on` | Yes |

Values are written in lowercase. After changing `server.cfg`, restart the whole server: `restart huddle` doesn't read it again.

Everything else is set on Huddle, in the server window (“Allowlist and roles” and “Queue”): what the key can do, the allowlist role, staff roles, ACE groups, priority, reserved slots and priority minutes after a drop.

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

1. In Huddle Gamers, open your server window, go to **Notices and channels** and press **Install Huddle RP**. You'll see its permissions (see channels and write in them) before you accept. You need the manage helpers permission.
2. Tick **Chat notices with Huddle RP**, choose the channel for txAdmin notices, the channel for joins and leaves and which notices you want, then save.
3. Nothing changes in `server.cfg`: the resource sends the notices with its usual requests. If Huddle RP isn't installed, the console says so once.

A server's notices only go to its own community. If you remove Huddle RP in Settings > Helpers, it stops posting right away. Huddle caps it at 60 messages per hour per server.

## Data

The resource sends Huddle the Rockstar license (`license:`) and, if present, the Cfx.re identifier (`fivem:`) of whoever connects, plus the list of linked players currently in (their player number and Huddle identifier). With chat notices on, it also sends txAdmin notices as txAdmin gives them (who issued them, the reason and the in-game name of the person affected) and who joins and leaves (only their Huddle identifier, if they have one). Nothing else: no IPs and no in-game chat. Huddle only uses that player list and those joins and leaves for people with a linked account in your community who have already joined that server; for anyone else it returns no name and no roles. To remove groups after a restart, the resource stores on your server (in its `KVP` store) the player number, license, Huddle identifier and groups of whoever is in, and deletes it when nobody is left. The list saved in `cache-lista.json` only holds SHA-256 hashes of licenses, signed by Huddle with a key derived from yours: if anyone edits it, the resource discards it. With the staff desk on, it also sends, for each player who joins, their in-game name and **fingerprints** of their identifiers (license, license 2, Discord, Cfx.re and Steam) and of up to 6 device tokens: the resource computes on your server a SHA-256 of each one mixed with a salt specific to your server that Huddle gives it, and only sends 16 bytes; never the IP or identifiers in clear. With that Huddle keeps a minimum record that's deleted one year after the last visit. While a staff member is looking, it sends the player list (number, name, ping, seconds on this session, the first 8 characters of the license fingerprint and whether they've linked their account), which Huddle doesn't store. With the map on it also sends, while a staff member is looking at it, each player's position, heading, speed, vehicle type and instance, which Huddle doesn't store either, and once an hour the 10-metre cells the game's own traffic went through, which isn't people (see “Traced plan”). With zone alerts on it also sends, only when one goes off, the rule, how many people meet it and the in-game name and number of up to 10, which Huddle keeps for 7 days (8 at most). With each report it sends the text, where its sender was and the name and number of anyone within 30 metres and, with the snapshot on, 2 minutes of movement of anyone who came within 100; Huddle keeps it for 90 days from when it's closed. More in the Huddle Gamers privacy policy, sections 2.18 and 2.19.

With announcements from the game on, each `/announce` sends the text and the number and in-game name of whoever types it, never their Huddle account. The text is posted in the chosen channel with that name and stays in the log. What staff send from Huddle brings nothing back about the players, only how many were shown it.

With server resources on, and only while the owner is looking, it sends the list of resources (name, status, version, author and description). It has nothing about players and Huddle doesn't store it; the Log only keeps each action.

With performance on, and while someone with permission is looking, it sends the server's readings (thread times, memory, how many entities, resources and players there are, and ping as a whole) and seven `server.cfg` settings. It carries no names, licences or IP addresses, and Huddle doesn't store them. Even when nobody is looking, it sends hitches and errors, without the data it recognises, and Huddle keeps them for 7 days. If you turn on history, it also sends an hourly summary with no names.

From 1.9.0, `huddle` tells Huddle whether `huddle_actualizador` is running, and `huddle_actualizador` sends Huddle the installed version and when it was installed, the version of the saved copy, whether updates are on, how the last one went and why it failed, and the names (up to 20) of the `huddle` files you changed, never their contents. It sends nothing about players. It's deleted when you disconnect the resource on Huddle.

## Troubleshooting

- **“The key isn't valid”**: the key was changed or the resource was disconnected on Huddle. Create a new one and update `server.cfg`.
- **“The server can't reach Huddle Gamers”**: no answer in three attempts in a row. Check your firewall lets it reach `huddlegamers.com`. It shows once and it keeps trying by itself.
- **“Huddle Gamers is answering, but with an error of its own”**: the fault is on Huddle's side, not your server's or your firewall's. It shows once and retries by itself.
- **“Something answered with code 403”** (or 404, 407…): `huddle_url` may be wrong, or there may be a firewall or a proxy in between. Remove `huddle_url` from `server.cfg` if you've set it; if not, ask your host what filters traffic to `huddlegamers.com` on port 443. It shows once and it keeps trying by itself.
- **“cache-lista.json can't be written”**: give write permission on the `huddle` folder.
- **“This server isn't verified yet”**: `sets huddle_verificacion "hgv-…"` is missing from `server.cfg`, or you haven't pressed **Check** on Huddle. Use `sets` (not `set`) and restart.
- **“This server is no longer in any Huddle community”**: it was removed from the community, for example when ownership checks arrived. The owner has to add it again and verify it; the old key no longer works.
- **“The resource can't change ACE groups”**: the `exec @huddle_actualizador/huddle.cfg` line from the installation is missing. Put it at the end of `server.cfg` and restart the server.
- **The resource isn't updating**: look at **Resource and keys > Automatic updates** on Huddle; it tells you why. Usually `huddle_actualizador` isn't running (the folder or the `exec` line is missing), some files were changed or the server can't write to `huddle`.
- **“The huddle resource isn't working” after an update**: restart the server. If nothing changes, copy `[huddle]` from the zip over yours and restart it again. Don't delete anything: `huddle_actualizador` recognizes the copy and updates carry on by themselves.
- **“Can't read estado.json”**: delete that file from `huddle_actualizador` and restart the server. You keep the installed version and your settings. It forgets which versions failed or were withdrawn, so it may try one of them again, always with its two signatures.
- **“The version is installed, but it can't reach Huddle”**: the resource carries on with the last saved data (the allowlist, for 7 days), but it doesn't get what you change on Huddle. Restart the server, look in the console for the lines that start with `[huddle]` and check that the firewall lets it connect to `huddlegamers.com`.
- **`instalada.json` or `llaves.json` is missing or damaged**: copy `[huddle]` from the zip over yours and restart the server.
- **Nobody can join when Huddle isn't responding**: it's the first start and there's no saved list yet. Wait for it to connect once, or set `huddle_si_cae abrir` in the meantime, and switch back to `cerrar` once it works: with `abrir`, while there's no saved list, anyone gets in.
- **Someone with the role can't join when Huddle isn't responding**: they had never joined this server with a linked account, so they aren't on the saved list. They'll get in once Huddle is back.
- **Huddle goes down while someone is looking at the link code**: after two attempts with no answer, the resource decides with the saved list instead of waiting out the code's 10 minutes.
- **The map says a line is missing in `server.cfg`**: add `set huddle_mapa 1` before the `exec` line and restart the whole server.
- **Zone alerts say a line is missing in `server.cfg`**: add `set huddle_mapa_alertas 1` next to `set huddle_mapa 1` and restart the whole server.
- **The map says it needs OneSync**: OneSync is on by default, so someone turned it off. With txAdmin, turn it on in Settings > FXServer, in the advanced settings (if you put it in `server.cfg`, txAdmin switches that line off). Without txAdmin, put `set onesync on` in `server.cfg`. Then restart the server. Without OneSync, the server doesn't know where each player is.

## Tests

`pruebas/pruebas.lua` runs the whole resource with a harness that imitates FXServer functions (no game or server needed). It needs Lua 5.4 or newer:

```sh
lua pruebas/pruebas.lua
lua pruebas/sonda.lua
```

The tests for `enlace.js` (reconnection, `ping` and falling back to HTTPS) live in the Huddle repository and run on Node.

## License

MIT, © Huddle Gamers. You can use, read, change and adapt it for your server; the full text is in [LICENSE](LICENSE). `vendor/ws` belongs to its authors, also under the MIT licence ([vendor/ws/LICENSE](huddle/vendor/ws/LICENSE)).
