# Performance baseline

Frame times from the stress tests (see `.claude/agents/perf.md` for how to run them).
Each row is one run: frame ms avg / p95 / p99 / max, frames over 33 ms, and draw calls and
drawn objects per frame. Lower is better. Runs wobble by about 5-10% between tries, so
compare like with like (same machine, same label, two or more runs).

## Machine and how it was run

- **Machine:** MacBook Pro, Apple M5 Pro (15 cores), 48 GB, macOS 27.2.1, Godot 4.7.2 (stable,
  official), Compatibility renderer (OpenGL), vsync off, fixed 60 fps simulation steps.
- **Date:** 2026-11-25.
- **Commits:** "before" is `f99f248` (phase5). "After" is f99f248 plus the changes listed
  under *Changes measured* (uncommitted when measured).
- **Labels:**
  - `typical`: 16 units, about 50 enemies, normal speed.
  - `heavy`: 40 fully upgraded units, every emplacement, the castle maxed, about 150
    enemies, 3x speed.
  - `*_phone`: the same fight played as on a phone held upright
    (`--resolution 400x866`): the phone layout, the game drawn at 640x1385 and scaled
    up, the ground painted at 1x.
  - **E-cores:** run with `taskpolicy -c background`, which keeps Godot on the Mac's slow
    efficiency cores (see *How close is this to a phone* below).
- Every run keeps the window on top (`--always-on-top`). macOS stops drawing a covered
  window, and the numbers are meaningless then; the summary now warns if it happened.

### Fix to the tools (read before comparing with older numbers)

Until this date, `perf_stress.gd`, `perf_terrain.gd` and `perf_south.gd` measured the
battle with the game's animated **splash screen drawn over it**. A windowed run opens on
the splash (only headless runs skip it), and the tools never closed it. The first rows
below, marked *splash*, are those runs. They are kept for the record but are not
comparable: the splash alone added about 1.5 ms and 2,000 drawn objects a frame.

## Runs

### Before (f99f248)

| Run | avg | p95 | p99 | max | >33 ms | draw calls | objects |
|---|---|---|---|---|---|---|---|
| heavy (*splash*) | 8.23 | 14.11 | 16.31 | 18.93 | 0 | 783 | 5737 |
| heavy (*splash*) | 8.38 | 15.08 | 17.26 | 20.21 | 0 | 782 | 5749 |
| typical (*splash*) | 6.61 | 9.46 | 10.03 | 11.08 | 0 | 702 | 5400 |
| typical (*splash*) | 6.56 | 9.48 | 10.07 | 11.16 | 0 | 689 | 5376 |
| heavy | 6.21 | 11.61 | 13.10 | 16.12 | 0 | 627 | 3862 |
| heavy | 6.49 | 11.97 | 15.22 | 19.66 | 0 | 620 | 3853 |
| typical | 4.83 | 6.91 | 8.34 | 11.02 | 0 | 586 | 3582 |
| typical | 5.18 | 8.27 | 9.04 | 12.86 | 0 | 561 | 3626 |
| heavy_phone | 6.84 | 11.18 | 12.72 | 15.64 | 0 | 619 | 3742 |
| heavy_phone | 6.87 | 12.19 | 13.72 | 16.40 | 0 | 626 | 3770 |
| typical_phone | 5.24 | 7.82 | 8.53 | 10.82 | 0 | 582 | 3434 |
| typical_phone | 4.95 | 6.81 | 8.08 | 9.68 | 0 | 556 | 3413 |
| typical_phone, E-cores | 20.98 | 30.97 | 34.22 | 64.43 | 33 | 561 | 3433 |
| typical_phone, E-cores | 21.39 | 27.85 | 31.68 | 40.67 | 7 | 552 | 3427 |
| heavy_phone, E-cores | 24.95 | 43.53 | 65.38 | 126.25 | 247 | 634 | 3815 |
| heavy_phone, E-cores | 28.73 | 48.07 | 54.75 | 72.65 | 488 | 649 | 3821 |

perf_terrain (`--resolution 640x1040`, 30 s, splash fixed):

| Run | avg | p95 | p99 | max |
|---|---|---|---|---|
| stonehollow_quarry | 8.59 | 10.47 | 11.97 | 14.22 |
| open | 7.64 | 9.84 | 10.45 | 12.85 |
| stonehollow_quarry (A/B run) | 7.74 | 8.98 | 10.11 | 10.86 |
| open (A/B run) | 7.42 | 9.13 | 10.29 | 18.37 |

### After

| Run | avg | p95 | p99 | max | >33 ms | draw calls | objects |
|---|---|---|---|---|---|---|---|
| heavy | 5.57 | 10.29 | 11.59 | 14.98 | 0 | 466 | 2147 |
| heavy | 5.66 | 10.63 | 12.33 | 21.79 | 0 | 475 | 2184 |
| typical | 4.10 | 5.54 | 6.82 | 8.99 | 0 | 431 | 1937 |
| typical | 4.02 | 6.54 | 8.29 | 10.40 | 0 | 374 | 1759 |
| heavy_phone | 6.33 | 11.63 | 13.02 | 15.63 | 0 | 472 | 2040 |
| heavy_phone | 6.06 | 10.68 | 12.83 | 17.41 | 0 | 473 | 2101 |
| typical_phone | 4.05 | 5.18 | 6.40 | 9.89 | 0 | 406 | 1713 |
| typical_phone | 4.24 | 5.70 | 6.79 | 14.45 | 0 | 401 | 1745 |
| typical_phone, E-cores | 17.65 | 23.93 | 30.52 | 93.99 | 8 | 394 | 1736 |
| typical_phone, E-cores | 17.16 | 22.15 | 27.11 | 48.04 | 4 | 384 | 1709 |
| heavy_phone, E-cores | 25.33 | 42.10 | 51.08 | 315.17 | 254 | 470 | 2057 |
| heavy_phone, E-cores | 26.19 | 46.88 | 52.39 | 56.86 | 236 | 477 | 2068 |

perf_terrain (`--resolution 640x1040`, 30 s):

| Run | avg | p95 | p99 | max |
|---|---|---|---|---|
| stonehollow_quarry | 7.49 | 9.13 | 10.10 | 11.81 |
| open | 7.15 | 8.53 | 9.14 | 11.57 |

(Terrain changes little: the castle is drawn the same way there, and these maps have few walls.)

### Where a frame goes (typical_phone)

The stress test now splits each frame into the scripts' `_process`, the `_draw` callbacks,
and rendering (with the renderer's own CPU time). Averages in ms:

| | scripts | `_draw` | rendering and the rest | renderer CPU |
|---|---|---|---|---|
| P-cores, before | 1.41-1.46 | 1.17-1.23 | 2.36-2.54 | 1.51-1.57 |
| P-cores, after | 1.29-1.36 | 0.89-0.91 | 1.87-1.96 | 1.05-1.06 |
| E-cores, before | 6.3-7.0 | 5.9 | 8.6-8.8 | 6.8-7.2 |
| E-cores, after | 6.1-6.6 | 4.5-4.6 | 6.1-6.9 | 4.9 |
| heavy_phone E-cores, before | 11.4-13.6 | 5.1-6.2 | 8.4-9.0 | 6.4-7.7 |
| heavy_phone E-cores, after | 12.0-13.3 | 5.7 | 7.1-7.6 | 5.6-5.9 |

In the heavy fight on phone-speed cores the scripts are half the frame: that's where
the next gains are (see the report).

## Changes measured

1. **The castle's stonework is painted once into a picture** (`scripts/castle/castle.gd`),
   like the ground: about 1,700 little blocks, lines and polygons become one textured
   rectangle. Painted again only when cracks show, the style changes or the field
   widens. Draw calls about -150 a frame, drawn objects about -1,700.
2. **Walls are drawn again only when their look changes** (`scripts/troops/barricade.gd`):
   a brick or stone wall was rebuilt from dozens of polygons every frame (about 0.2 ms
   each on the Mac). Hit, mended, upgraded, resized, felled or rebuilt, or the crew's
   hammers swinging, still redraw it; the energy wall and arcane seam animate every
   frame as before.
3. **The HUD sets font sizes and colours only when they change** (`scripts/ui/hud.gd`,
   `_font_size` / `_font_color`). Setting one, even to the same value, made the label lay
   its text out again, every frame. The castle cards' tooltips are written out again
   only when a price changes. HUD refresh: 124 to 86 us a frame (P-core).

Covered by `tests/redraw_test.gd`.

## How close is this to a phone

- **What the phone runs get right:** the phone's own code paths (layout, the game drawn
  at 640x1385 and scaled up, the ground at 1x), the same game logic and drawing, and on
  the E-cores a CPU roughly 3-4x slower than a P-core (about 21 ms a typical frame
  against 5). That's in the range of a mid-range phone's fast core running the web build,
  where WebAssembly and the GDScript interpreter in it are slower than native.
- **What they miss:**
  - WebGL. Each draw call in a browser passes the browser's checks and a translation
    layer (ANGLE), which costs several times a native OpenGL call. So draw calls matter
    more on a phone than these numbers show.
  - The phone's GPU. It's slower at filling pixels and blending, especially large
    see-through layers (night, weather, glows). The Compatibility renderer doesn't report
    GPU time, so these runs can't see it.
  - Heat. Phones slow down after a few minutes of load; a 30-second run doesn't show it.
  - The browser's own work: garbage collection, compositing, audio worklets.
- **Read it as:** the CPU side within about a factor of 2; the draw-call side likely
  better on the Mac than a real phone. The real check is a phone (see the report's
  next steps).

## Expansion phase 1 (2026-11-26)

Same machine and settings as above. "Before" is `6e860db` (phase5 HEAD, in a separate
worktree), "after" is 6e860db plus the uncommitted phase 1 work (veterancy and service
records, formations' bonuses, notices, battle stats, intel, the army panel, overlays),
measured side by side, alternating, 30 s each.

New labels in `perf_stress.gd` (words anywhere in the label, combinable):
`formed` makes each row of troops a formation (Skirmish Line / Crescent, held),
`overlays` switches every battlefield overlay on, `veterans` ranks every soldier
(Seasoned to Legendary, in turn). They only work on code that has these features.

| Run | before avg / p95 / p99 / max | after avg / p95 / p99 / max | >33 ms | draw calls before → after |
|---|---|---|---|---|
| heavy | 5.70 / 10.82 / 12.38 / 14.41 | 5.75 / 10.72 / 12.25 / 13.73 | 0 / 0 | 485 → 485 |
| heavy | 5.65 / 10.99 / 12.16 / 15.12 | 5.96 / 10.96 / 12.53 / 16.43 | 0 / 0 | 485 → 486 |
| typical | 4.21 / 5.60 / 6.66 / 9.09 | 4.13 / 5.77 / 6.78 / 8.25 | 0 / 0 | 453 → 417 |
| typical | 3.99 / 5.21 / 6.36 / 9.18 | 4.04 / 5.14 / 6.51 / 8.56 | 0 / 0 | 425 → 414 |
| heavy_phone | 5.77 / 9.94 / 10.87 / 14.19 | 5.98 / 10.57 / 11.88 / 14.60 | 0 / 0 | 465 → 479 |
| heavy_phone | 5.82 / 9.71 / 11.62 / 14.42 | 5.95 / 10.57 / 11.62 / 14.36 | 0 / 0 | 464 → 487 |
| heavy_phone, E-cores | 29.04 / 53.04 / 59.01 / 185.87 | 29.31 / 52.90 / 60.50 / 69.83 | 340 / 385 | 471 → 478 |
| heavy_phone, E-cores | 29.11 / 53.18 / 59.96 / 67.78 | 30.04 / 54.14 / 62.19 / 76.73 | 389 / 440 | 481 → 503 |

After only (the features are new):

| Run | avg | p95 | p99 | max | >33 ms | draw calls | objects |
|---|---|---|---|---|---|---|---|
| heavy_formed | 5.90 | 11.23 | 12.35 | 15.18 | 0 | 484 | 2273 |
| heavy_formed | 5.86 | 11.37 | 12.64 | 15.15 | 0 | 483 | 2283 |
| heavy_formed_overlays | 6.41 | 12.81 | 14.87 | 18.19 | 0 | 562 | 2805 |
| heavy_formed_overlays | 6.25 | 12.54 | 13.75 | 17.80 | 0 | 551 | 2710 |
| heavy_veterans | 6.11 | 11.98 | 13.58 | 15.96 | 0 | 485 | 2311 |
| heavy_veterans | 5.90 | 11.04 | 13.30 | 17.94 | 0 | 494 | 2287 |
| typical_formed | 4.09 | 5.41 | 6.54 | 8.54 | 0 | 418 | 1947 |
| typical_formed | 4.00 | 5.52 | 6.66 | 8.42 | 0 | 415 | 1900 |
| typical_formed_overlays | 4.55 | 6.05 | 6.77 | 8.28 | 0 | 523 | 2356 |
| typical_formed_overlays | 4.46 | 5.94 | 7.01 | 10.02 | 0 | 500 | 2371 |
| heavy_phone_formed, E-cores | 29.64 | 53.65 | 58.49 | 69.62 | 428 | 488 | 2167 |
| heavy_phone_formed_overlays, E-cores | 30.67 | 52.65 | 64.07 | 77.73 | 501 | 535 | 2603 |

perf_terrain (`--resolution 640x1040`, 30 s), before → after:

| Run | before avg / p95 / p99 / max | after avg / p95 / p99 / max |
|---|---|---|
| stonehollow_quarry | 8.09 / 9.31 / 10.33 / 12.34 | 8.37 / 11.07 / 14.12 / 18.07 (one-off; the next two weren't) |
| stonehollow_quarry | 7.67 / 9.06 / 10.14 / 12.43 | 7.76 / 8.85 / 9.85 / 11.84 |
| stonehollow_quarry | 7.63 / 9.16 / 10.03 / 10.93 | 7.25 / 8.66 / 9.76 / 11.05 |
| open | 7.04 / 8.74 / 9.42 / 11.46 | 7.60 / 9.07 / 10.06 / 12.81 |
| open | 7.36 / 8.59 / 9.45 / 10.51 | 7.11 / 8.50 / 9.11 / 10.64 |

perf_south `dd_orerun` (an escort formation): 4.81 / 6.14 / 6.60 and 4.79 / 6.08 / 6.53 before,
4.81 / 6.10 / 6.56 and 4.89 / 6.16 / 6.68 after. perf_modes (Village Road): unchanged
(6.1-6.2 ms avg with villagers, 5.5-5.6 without, both).

Where the scripts' time went (heavy, `profile`, two runs each, ms a frame): enemies
1.94-1.96 → 1.98-2.02, warriors 0.25 → 0.26-0.28, main+hud 0.18 → 0.20; with formations
held and every soldier ranked, warriors 0.30 and main+hud 0.21.

**Reading:** phase 1 costs about 0.1 ms a heavy frame on a P-core (2-3%), 0.3-0.5 ms on the
E-cores (scripts 14.5 → 14.9 ms); p95 and p99 are within the runs' wobble everywhere, and
no new frames over 33 ms on the P-cores. Nothing was changed for it. The overlays, when the
player turns them all on, cost about 70-100 draw calls and 450-500 drawn objects more
(each anti-aliased ring and line is a draw call of its own): about +0.5 ms a typical frame,
+1.3 ms at p95 in the heavy fight.
