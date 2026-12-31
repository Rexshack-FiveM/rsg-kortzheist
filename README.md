# rsg-kortzheist

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

A heist on the Kortz Center for one to four players, with the rooms, art and animations of GTA Online's Kortz Center Heist (mp2026_01).

1. **Start a plan** with the planner on the Kortz Center car park (marked on the map). Others join there too. Up to 4 crews can prepare at the same time.
2. **Scout.** Go to the marked places, take out the camera and photograph them. A way in can only be chosen after somebody photographed it. Three more photos help inside: the power box (guards see less far), the guard booth (guards on your map) and the exhibition catalogue (extra pieces on your map).
3. **Prepare.** Everybody of the crew can do any of these:
   - **Access code** (needed): in the parked car of a manager. The search area is on the map, the plate on the screen.
   - **Hacking device** (needed): in a crate guarded by a gang.
   - **Glass cutter** (optional): in one of four toolboxes at a workshop. It opens display cases without noise.
4. **Choose the way in** at the planner:
   - **Staff door** ($800, quiet) into the exhibition.
   - **Sewers** ($800, quiet) close to the vault.
   - **Loading bay** ($1,200, loud): the alarm goes off at once.
5. **Go in.** The leader opens the marked door, and everybody of the crew within 15 metres goes along. The leader pays now, from cash or bank.
6. **In the basement:** enter the access code, turn off the lasers, hack the vault door. Touching a laser hurts and sets off the alarm.
7. **Take the painting.** Quiet: swap it for the fake (32 s). With the alarm on: cut it out (22 s). Four more paintings hang in the vault, and six pieces upstairs are worth taking. Everybody can carry four of those. `X` stops.
8. **Get out** through any way in and bring the art to the buyer within 15 minutes. Everything that was delivered is shared equally by those who reached the buyer.

Quiet crews have 7 minutes (sewers: 8) after opening the vault until a guard on his round finds it.

The painting is worth $3,000 to $4,200, the others in the vault $450 each, the pieces upstairs $200 to $350 each. The leader needs Street level 1 (rsg-reputation). A character can take part every 2 hours, and the museum is on alert for 45 minutes after a heist. Whoever is knocked out inside loses their bag, but the others can pick it up. Outside it is gone. Somebody who disconnects during the preparation is in the crew again when they come back.

## Install
1. Requires rsg-core 2.19.7 or newer (Discord channel) and rsg-ipl with `the_kortz_center_heist` on (it is by default). The game needs the mp2026_01 content, which FiveM for GTA V Enhanced loads by itself. rsg-target, rsg-economy, rsg-reputation, rsg-police, rsg-cctv and rsg-anticheat are used when they run.
2. Add `ensure rsg-kortzheist` to server.cfg after rsg-core and rsg-ipl.
3. No tables and no new items.
4. **Set the places inside.** The game's scripts do not have the position of every computer and panel, so some are estimates. Start a test (`/kortzheist staff`), stand where the thing really is, and use `/kortzheist spot <name>`. See "Places" in DOCS.md.

Settings: `shared/config.lua`. Places: `shared/locations.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

To try it (permission `rsg.admin`): `/kortzheist staff`, `sewer` or `bay` gives you a finished plan without cost, level, police or waiting time and sets a waypoint. `/kortzheist stop` ends the heist that is going on.

See DOCS.md for details and for what is not in it.

## Police and reputation
- **Police alert:** when the alarm goes off, everybody working as police is told, and the museum is marked on their map for 3 minutes.
- **Security cameras** (rsg-cctv): cameras at the three ways in save who goes in. When they are dark at the time of the alarm, the police only hear which part of the map it is.
- Whoever is working as police or medic cannot take part. At least 1 officer has to be on duty when the crew goes in (`Config.MinPolice`).
- **Reputation:** everybody who is paid gets 15 Street points and loses 15 Citizen points. Change it with `Config.Reputation`, or set it to `false`.

## Discord log
Uses the shared webhook system of rsg-core, channel `kortzheist`. Set `set rsg_webhook_kortzheist "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: heists started (`Config.LogStart`), paid (`Config.LogPaid`), failed (`Config.LogLost`) and the staff command (`Config.LogAdmin`).

## 1.0.1: fixes
A player who is cuffed or in jail (rsg-police) can no longer plan the heist or go in, which took them away from the officers. A bag dropped inside by a knocked-out member can only be picked up once. A changed game client could take the same bag again and again.

## 1.1.0: more puzzles
With rsg-puzzles running, the laser panel asks for the switches or a circuit board, and the vault door for a fingerprint or a password, picked at random in every heist (`Config.Puzzles`, with the level). Without rsg-puzzles nothing changes.

## 1.1.1: clean-up
Unused code is gone. Nothing works differently.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
