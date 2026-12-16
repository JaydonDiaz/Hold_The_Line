# itch.io page: draft and upload checklist

Draft text and settings for the itch.io page. Edit freely before posting.

## Page settings

- **Kind of project:** HTML (playable in the browser), plus downloadable builds.
- **Uploads:**
  - `build/HoldTheLine-web.zip` → tick *This file will be played in the browser*.
  - `build/windows/HoldTheLine-windows.zip` → Windows.
  - `build/macos/HoldTheLine.zip` → macOS.
  - Rebuild them after any change: export the Web, Windows and macOS presets, then zip as above.
  - Or with butler: `tools/publish_itch.sh --export` exports all three and pushes them to the
    channels web, windows and mac (`tools/itch_target.txt` holds the page's `user/game`;
    `butler login` once first). The first time, tick *played in the browser* on the web
    upload and delete the old hand-made uploads; after that each push replaces its own.
- **Embed options:**
  - Viewport: **480 × 780** (the game is portrait, 640 × 1040 at full size).
  - Tick **Mobile friendly**, orientation **Portrait**.
  - Tick **Fullscreen button**.
  - Tick **SharedArrayBuffer support**. This one is required: the web build composes its
    music on a second thread, and the browser allows that only with this option. Without
    it the game starts but has no music.
- **Genre:** Strategy. **Tags:** tower-defense, pixel-art, medieval, fantasy, singleplayer,
  real-time-strategy.
- **Pricing:** your choice. Free or pay-what-you-want needs no payout setup.
- **Visibility:** start as *Restricted* (only you, or people with a key or link), play the
  browser build once on the itch page, then make it *Public*.
- **Cover image:** `docs/itch/cover@2x.png` (1260 × 1000, sharp on high-DPI screens) or
  `docs/itch/cover.png` (630 × 500). Drawn by `tools/cover_gen.gd` from the game's sprites:
  `godot --path . -s tools/cover_gen.gd -- <out.png> [2]`.
- **Clips and posts:** `docs/press/` (GIFs for this page, vertical and square videos, and
  `posts.md`: text for posts, the devlog and creators). `tools/make_clips.sh` makes the clips.
- **Screenshots:** `docs/itch/shot_*.png` (0 and 6 are late-game battles, cropped above the
  hire bar).

## Short description (the one-line tagline)

Relight the beacons, unite the peoples, and hold the line against the Ogre King.

## Description

For fifty years the Ogre King has pushed his reach a little further every year, while each
people told itself it was someone else's border. The beacons of the Line, the old
alliance's signal fires, have stood cold for two centuries.

From the frontier fort of Ashwatch, you set out to relight them one region at a time. Win
over the peoples of the continent, hold their ground beside them, and march on Dawnspire.

**No one holds the line alone.**

- **Campaign.** Unite eight peoples, each with its own troops, story and kinds of battle:
  escorts, sieges, rescues, holdouts and more.
- **Classic.** Hold the castle with every unit for as many waves as you can.
- **Expedition.** One army down a long road of battles, merchants, shrines and ruins,
  gathering relics as it goes. Lose your soldiers and they're gone.
- **Battle Modes.** Thirteen kinds of battle to play on their own: sieges, evacuations,
  convoys, last stands, encirclements and more.
- **Challenges.** Ten trials of command with their own rules and medals, plus Boss Rush, a
  Daily Siege that's the same for everyone each day, and Draft (build your army one pick
  at a time).
- **Freeplay.** Unlimited gold: spawn any wave or enemy and try out builds.
- **Tutorial.** Learn the basics step by step.

Hire swordsmen, archers, mages, healers, bards, assassins and more. Build towers, cannons,
walls, mines, beacons and runic gateways. Upgrade each unit along four paths, give orders,
form ranks, and use the castle's own powers when the line starts to bend. Soldiers who
survive earn ranks, names and deeds, and the best become legends. Every people has its own
arrangement of the music, which rises with the battle.

A Codex in the game (Settings → Codex) explains every unit, foe and rule from the game's
own numbers.

## Controls

Mouse or touch: pick a unit from the bar at the bottom, then tap the field to place it.
Tap a unit to upgrade it or give it orders. On a phone, hold it upright. The help text
follows what you're using (taps on a touchscreen, keys with a keyboard).

| Key | Does |
|---|---|
| Space | Start the next wave |
| 1-0 | Pick from the hire bar |
| Tab | Next hire tab (Z troops, X emplacements, V abilities, B repairs) |
| Q W E R | Upgrade the selected unit's paths |
| S | Sell the selection |
| C | Select the castle |
| M / T | Cycle move mode / target priority |
| O | Orders panel |
| I | Army overview |
| F | Game speed |
| P | Pause |
| Esc | Cancel |
| Ctrl + 1-0 | Make a control group (Shift + number selects it) |

## Platforms

Browser (desktop and phone), Windows and macOS.

In the browser your progress is saved in the browser itself: clearing the site's data (or
private browsing) loses it. The downloads keep it on your computer.

This is an early version (0.6): the game is complete to the end of the campaign, and balance
is still being tuned. Comments and bug reports are welcome below.

The downloads aren't code-signed. On Windows, choose *More info → Run anyway* if
SmartScreen warns. On a Mac, right-click the app and choose *Open* the first time.

## Credits

Made with the Godot Engine. Fonts: Jersey 10, Pixelify Sans and Silkscreen (SIL Open
Font License 1.1). Music and sound effects are composed in code by the game. The full
notices are in the game under *Settings → Credits*.
