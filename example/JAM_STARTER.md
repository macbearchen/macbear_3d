# Jam Starter — Macbear 3D + Rapier

A small playable game to start a game jam from: roll the ball, push all six
crates into the green goal zone. Rendering is **Macbear 3D**, every moving
and colliding object is a **Rapier** rigid body.

Prepared for Global Game Jam 2027 (Jan 25–31; theme announced Jan 24).
Target platforms: desktop + web.

## Run

From this `example/` directory:

```sh
# Desktop (macOS / Windows / Linux)
flutter run -t lib/main_jam.dart -d macos

# Web
flutter run -t lib/main_jam.dart -d chrome
```

## Controls

| Input | Action |
|---|---|
| WASD / arrow keys | Roll the ball |
| Space | Jump |
| R (or the Restart button) | Restart — every body back to its start, score and timer reset |

## How it is wired

- `lib/main_jam.dart` — entry point, keyboard input, HUD, restart button.
- `lib/jam/jam_scene.dart` — the game scene.
  - `JamGameState` holds the pure rules (goal test, score, win) with no
    rendering/physics dependency, so it is unit-testable
    (`test/jam_starter_test.dart`).
  - `JamScene` owns a `RapierWorld` directly (no adapter layer): fixed
    60 Hz physics steps with an accumulator, gravity `(0, 0, -9.81)`
    because Macbear is Z-up, and each body's transform is copied to its
    Macbear entity after stepping.
  - Restart teleports every body home with zero velocity instead of
    rebuilding the world, so it is instant and allocation-free.

To grow it during the jam: add bodies in `_buildCrates`-style helpers, keep
rules in `JamGameState`, and read input from `heldKeys` / `jumpQueued`.

## Versions

Written against the published **macbear_3d 0.14.1** and
**rapier_physics 0.8.0** APIs only — no unpublished engine changes are
required, so the two files can be lifted into a standalone project with
those pub.dev versions. (Inside this repo the example resolves macbear_3d
from the local path as usual.)

## Not yet verified on a device

This starter was type-checked (`flutter analyze`, no issues), unit-tested
(2 tests), and built for web release against the published
macbear_3d 0.14.1 + rapier_physics 0.8.0 in a standalone project, but not
played on a real device or in a browser by its author. Please confirm on your machine:

- Visuals: goal pad, rails, shadows and camera framing look right.
- Feel: ball acceleration, jump height and crate friction are fun, not
  just functional (tune the impulse constants in `jam_scene.dart`).
- Web: keyboard focus after clicking the canvas, and Rapier WASM loading.
