# rsg-kortzheist documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
The server runs everything: plans, photos, preparations, who is inside, the three puzzles, what is left to take, what everybody carries and the pay. The client shows it and asks. Several crews can prepare, but only one is in the museum. It plays in routing bucket 7600, so nobody else sees it.

## Requirements
rsg-core 2.19.7 or newer (Discord channel `kortzheist`), rsg-ipl with `the_kortz_center_heist`. Optional: rsg-target (without it prompts and the E key are used), rsg-economy, rsg-reputation, rsg-police, rsg-cctv, rsg-anticheat.

## Where it comes from
The rooms, props, animations, ways in and points of interest are in the game's scripts `fm_content_kortz_*`, `kortz_planning` and `fm_mission_controller_v3`. The positions of guards, lasers and panels in the finale are not: they are in mission data that Rockstar's servers send. The code here is new.

## Stages
| Stage | What happens |
|---|---|
| `plan` | Photos, preparations, choosing the way in. Dropped after `PlanMinutes`, or when the leader leaves the crew |
| `code` | The access code at the security computer |
| `lasers` | The laser panel: 16 switches where each also flips its neighbours, or a circuit board |
| `door` | The vault door: a fingerprint or a password |
| `vault` | The painting, four more paintings, and the pieces upstairs |

After the way out a member has `EscapeMinutes` to reach the buyer. The heist ends when nobody is inside or on the way. A crew that comes out with empty hands is done at once.

Disconnecting during `plan` keeps the member's place until the plan runs out. Somebody else leads until the one who started it is back. Plans are lost when the resource restarts.

## Places
`/kortzheist spot <name>` moves a place to where you stand, facing the way you face, for everybody and at once. It is saved in `positions.json` in this resource, which wins over `shared/locations.lua`, and printed in the server console. Keep that file when you update the resource. `/kortzheist spot` without a name prints all names in the F8 console.

Estimates, check these first:
| Name | What it is |
|---|---|
| `computer` | The computer in the surveillance room of the basement |
| `laser_panel` | The panel for the lasers |
| `laser_from`, `laser_to` | Both ends of the corridor with the lasers. Seven beams are spread between them, 3.6 m wide |
| `vault_pad`, `vault_in` | Next to the vault door, and behind it |
| `in_sewer`, `sewer_high`, `bay_low`, `bay_high`, `stairs_up` | Doors between the rooms |
| `guard_1` to `guard_9` | Guards. A name with `b` (`guard_1b`, `guard_7b`) is the other end of a round |
| `out_staff`, `out_bay` | The heading outside |

Between the rooms there is a "Go through" at both ends (`stairs`, `sewer`, `bay`, and `vault` once it is open). They work even if a real door or stair is closed, so a crew cannot get stuck.

## Guards
Nine guards. Quiet: they stand or walk a round, and see `sight` metres ahead, `angle` degrees to each side. The panel shows how much they noticed; at 100% the alarm goes off. Sneaking slows it down. A shot without a suppressor is heard within `hearing` metres. Smashing a display case without the glass cutter also sets off the alarm. When the alarm has been on for `delay` seconds, `reinforcements` more come in the basement, and the same number upstairs after twice that time.

If the game does not have `Config.Guards.model`, `spare` is used. The gang at the crate only attacks the crew, and only people within 22 metres.

## Pay
Everything that was delivered is added up, multiplied by rsg-economy's fare multiplier and shared equally by those who reached the buyer and are still online. Ledger reasons: `crime:kortzheist` for the pay, `crime:kortzheist_plan` for the cost. It is in the automatic balance of rsg-economy.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `MinCrew`, `MaxCrew`, `MaxPlans`, `Level`, `MinPolice`, `BlockedJobs` | Who can take part |
| `PlayerCooldown`, `MuseumCooldown`, `PlanMinutes`, `HeistMinutes` | How often and how long |
| `Ways` | Cost, loud or quiet, seconds until the open vault is found |
| `UseTarget`, `Reach`, `CrewDistance` | Using things |
| `PhotoPrompt`, `PhotoRange`, `BoxEffect` | Scouting |
| `Prep`, `PrepCar`, `PrepGuards` | Preparations |
| `Code`, `Grid`, `Hack`, `Puzzles`, `LaserDamage` | Puzzles and lasers |
| `Main`, `Art`, `Hall`, `Case`, `Pieces` | Values and times |
| `EscapeMinutes`, `BuyerDistance`, `PayTo` | The buyer |
| `Guards` | Models, health, aim, weapons, senses, reinforcements |
| `Police` | Job, alert, and the blip (`false` for none) |
| `Reputation` | Points per track, negative to take them, or `false` |
| `PlannerBlip`, `PanelPosition` | The map and the panel (`right`, `left`, `top-left`, `top`) |
| `Ace`, `TestCommand` | Staff command and its permission |
| `LogStart`, `LogPaid`, `LogLost`, `LogAdmin` | Discord log switches |

## Commands
`/kortzheist <staff|sewer|bay|stop|spot <name>>` (`Config.TestCommand`, permission `Config.Ace`). The first three replace your own open plan. A heist that is going on is only ended by `stop`.

## Exports
Server: `IsInside(src)`, `IsInCrew(src)`, `GetHeist()` (`{ stage, way, crew, alarm }` or nil).

## Database
None. Nothing to import. Cooldowns and plans are not kept after a restart.

## Security
- Position, routing bucket, being alive, job, cooldown and level are checked on the server.
- Every search and every piece of art has a minimum time on the server, and only one person at a time.
- The answers to the puzzles are checked on the server. The access code is shown to the crew, and the grid and the pieces of the fingerprint have to be sent to the client, so a cheat could solve them without playing.
- Whether a photo shows the right thing, whether a guard sees a player and whether a laser touches them is decided by that player's game. The server checks the distance of a photo.
- The heist is closed before it is paid. A delivery faster than 70 m/s in a straight line is refused and reported to rsg-anticheat as `kortzheist_delivery`.
- Guards made by a client are only taken when they are the right model, in the right place, and owned by the player who was asked.

## Not in it
Compared with GTA Online: the mansion and the art studio, the skylight, the EMP, the guard shipments, disguises and vans, the crocodile, hired crew, cutscenes and the elite challenges. Police and medics cannot enter during a heist.

## Check in game
- The planner's spot, the three ways in outside, and the six points to photograph (can each be seen and photographed?).
- The parking places of the car, and whether the crate, the toolboxes and the gang stand free at every site.
- All places marked as estimates above, and whether the rooms are connected.
- The lasers: position, width, height and whether they can be seen well.
- The vault door closed and open, and the door in front of the painting.
- The painting: is it there, does it hang the right way, and does the swap animation fit?
- The display cases and paintings upstairs: any doubled, missing or floating?
- The guards: do they stand on the floor, walk their rounds and find their way? Is the difficulty right?
- The klaxon, the animations with their props, and the buyer's places.

## Notes
- Art, lasers and doors are local: other members see what is gone, but may not see somebody else's tool.
- A member who disconnects or respawns inside is out of this heist.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## Discord log
Uses the shared webhook system of rsg-core, channel `kortzheist`. Set `set rsg_webhook_kortzheist "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `start`, `paid`, `lost`, `admin` (`Config.LogStart`, `LogPaid`, `LogLost`, `LogAdmin`). Use `/webhooktest kortzheist` to check it.

## 1.0.1: fixes
A player who is cuffed or in jail (rsg-police) can no longer plan the heist or go in, which took them away from the officers. A bag dropped inside by a knocked-out member can only be picked up once. A changed game client could take the same bag again and again.

## 1.1.0: more puzzles
With rsg-puzzles running, the laser panel asks for the switches or a circuit board, and the vault door for a fingerprint or a password, picked at random in every heist (`Config.Puzzles`, with the level). Without rsg-puzzles nothing changes.

## 1.1.1: clean-up
Unused code is gone. Nothing works differently.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
