# Disco Ball Simulator 2000 – Roblox edition

A Roblox take on [Disco Ball Simulator 2000](https://github.com/TimiOcean/DiscoBallDimulator):
walk around a small nightclub with your avatar, spin the disco ball for Hype, walk up to the
effect machines to fire them, rent upgrades at the bar, and pull **Last Call** whenever *you*
decide to cash out your drops and buy permanent upgrades. There is no night timer.

## Quick start

1. Install [Rojo](https://rojo.space) 7.4 (`aftman install` or `rokit install` in this folder,
   or the Rojo VS Code extension) and the Rojo plugin in Roblox Studio.
2. Either
   - **build a place file:** `rojo build -o DiscoBallSimulator.rbxl`, open it in Studio, press Play, or
   - **live sync:** `rojo serve`, open an empty place in Studio (delete the Baseplate and
     SpawnLocation), connect with the Rojo plugin, press Play.
3. Saving: *Game Settings → Security → Enable Studio Access to API Services* (otherwise the game
   runs, but $ and permanent upgrades are not kept).
4. Music: upload `Assets/Sound/DiscoLoop.mp3` from the Unity project to Roblox (Creator Hub → Audio)
   and paste the id into `Config.Music.soundId`. The dance floor and crowd then sync to the track.
5. Lighting is set to **Future** by the project file. If you sync into an existing place, set
   `Lighting.Technology = Future` yourself; the spotlights from the ball need it.

## How to play

| Where | What |
|-------|------|
| Disco ball (centre) | Click it or press **E** to spin. Hype ∝ spin speed^1.2, ±15 %, crits once unlocked. |
| Disco ball | Hold **F** to scrub off dirt (needs the Cleaning Sponge). Dirt slowly cuts Hype down to 5 %. |
| Bar (right wall) | **E** opens the rental menu. Rentals cost Hype and reset on Last Call. |
| Fog Machine (stage left) | Activate → ×2 Hype while foggy, light beams become visible. Then hold to refill. |
| Laser (stage right) | Activate → flat Hype per beam each second, +10 % crit chance. Then hold to refill. |
| Strobe (left wall) | Activate → ×1.5 Hype while flashing (kept slow: 3 flashes/s). Then hold to refill. |
| Disco Motor (right of floor) | Start → ball keeps spinning by itself and ticks Hype. Hold to charge the battery. |
| Last Call (by the entrance) | Hold **E**: all drops of this night pay out $, the night resets, the upgrade screen opens. |

Drops work like in the Unity build: 1K, 10K, 100K … Hype in one night. Drop *n* pays
`startingPayout × n + Better Drops` dollars, banked on Last Call. Each drop also shifts the club
to the next palette from `DiscoPalette.asset`: the club starts greyscale and gets more colourful
with every drop.

Every player runs their own night in the shared club (own Hype, own rentals, own palette level).

## Project layout

```
default.project.json         Rojo project
src/shared/Config.luau       ALL tunables: ball, dirt, drops, effects, rentals, permanent upgrades
src/shared/Palette.luau      Palettes copied from the Unity DiscoPalette asset + UI colours
src/shared/Rules.luau        Pure formulas (multipliers, crit chance, drop thresholds, payouts)
src/shared/Format.luau       1.2K / 3.4M number formatting
src/server/init.server.luau  Boot: build club, start game
src/server/ClubBuilder.luau  Builds the placeholder club (skipped if Workspace.Club exists)
src/server/GameService.luau  Authoritative economy + interactions + Last Call
src/server/DataService.luau  DataStore save/load of $ and permanent upgrades
src/client/*                 HUD, bar menu, upgrade screen, all club visuals
```

## Making it yours

- **Balancing:** everything is in `src/shared/Config.luau`. Rentals and permanent upgrades are plain
  lists; add a row and it shows up in the menus.
- **Map:** press Play once, switch to the Server view, copy `Workspace.Club`, stop, paste it into Workspace and edit it freely.
  When `Workspace.Club` exists, the builder leaves it alone. The game only needs the names listed at
  the top of `ClubBuilder.luau`.
- **Colours:** give any part a string attribute `PaletteRole` (`void`, `wall`, `coolAccent`, `mid`,
  `shadow`, `warmAccent`, `brightAccent`, `highlight`, `white`) and it follows the drop palette.
- **Props:** a model in `Club.Props` whose name matches a rental's `prop` field is hidden until that
  rental is bought.
