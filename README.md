# Bonding Machine

**Bonding Machine** is a native macOS simulator of a fictional benchtop ultrasonic
wedge bonder — the **BM-01** — that walks an operator through the full wire-bonding
workflow: loading a sample, dialing in a recipe, running stitch sequences bond by
bond, inspecting the results, and cooling a superconducting die down in a cryostat.

Everything — the 3D machine model, the microscope view, every knob and gauge — is
simulated live in Objective-C with programmatic AppKit and SceneKit. There are no
storyboards, no XIBs, and no third-party runtime dependencies.

## Screenshots

### Machine — live 3D model of the BM-01

Drag to orbit, scroll to zoom, and click any callout to fly the camera to that
subsystem (bond head, wedge tool, stage, wire spool, transducer, stereo microscope)
and back to your previous view when you close the panel.

![Machine workspace](screenshots/01-machine.png)

### Bonder — live microscope view and run log

Hold the bond lever (or Space) to run a bond cycle: descend, ultrasonic scrub,
rise, and — on the final bond of a net — pull-back with a clamp sever of the wire.
Every bond is graded and logged with strength and resistance.

![Bonder workspace](screenshots/02-bonder.png)

### Focus mode — distraction-free microscope

![Focus mode](screenshots/03-focus.png)

### Inspection — bond quality review

Per-bond strength, resistance, grade, and defect review across the lot.

![Inspection workspace](screenshots/04-inspection.png)

### Cryostat — gated superconducting cool-down

The cryostat only arms once all nets are closed, no faults are latched, yield is
at least 90%, and the die is flagged superconducting. Optical excitation and
temperature sweeps follow once the interlock releases.

![Cryostat workspace](screenshots/05-cryostat.png)

### Recipes — stitch patterns and parameter sets

Pick from 1-2-2, 1-2-1, and 1-1-2 stitch patterns with per-bond power, time, and
force, ramp rates, and assist settings.

![Recipes workspace](screenshots/06-recipes.png)

## Simulated machine

| Subsystem | Behaviour |
| --- | --- |
| Ultrasonic lens stack | 62.5 kHz, PLL lock indication, U/S self-test |
| Bond power | 0–1 W low range · 0–2 W high range |
| Bond time | 10–400 ms per bond |
| Bond force | 15–150 g |
| Stage | Heated chuck, ambient to 250 °C, 4:1 drive ratio |
| Vacuum | Chuck and cryostat, ≥ 20 inHg interlock threshold |
| Wire | Aluminium 12.7–50.8 µm (default 25 µm), spool tracking, feed jog |
| Stitch | 1-2-2 / 1-2-1 / 1-1-2 patterns, ramp lever, assist |
| Vision | Stereo microscope zoom, ring illuminator, live reticle HUD |

## Sample library

| ID | Sample | Notes |
| --- | --- | --- |
| SQ-01 | Superconducting transmon qubit | 12 nets, cryostat eligible |
| MK-02 | MKID array | 16 nets |
| SN-03 | Nanowire SNSPD | 8 nets |
| GA-04 | GaAs MMIC | 10 nets, thermal limit fault path |
| PH-05 | Silicon photonic | 10 nets |
| TC-06 | Calibration coupon | 20 nets |
| FF-01 | Freeform practice | Blank die, draw your own nets |

## Requirements

- macOS 13.0 or later (the app forces a dark appearance)
- Xcode with the macOS SDK to build from source
- XcodeGen (`brew install xcodegen`) to generate the project file

## Build and run

```sh
# 1. Generate the Xcode project from project.yml
xcodegen generate

# 2. Re-apply the shared-scheme tweak (disables Metal API validation for Run,
#    which SceneKit's memoryless render targets would otherwise assert on)
./scripts/patch_scheme.sh

# 3. Build and launch
open BondingMachine.xcodeproj
```

Or build from the command line:

```sh
xcodebuild -project BondingMachine.xcodeproj -scheme BondingMachine \
  -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/BondingMachine.app
```

> Run `xcodegen generate` followed by `scripts/patch_scheme.sh` whenever sources
> are added or removed — regenerating overwrites the shared scheme.

## Tests

The suite covers every control, view, and workspace, plus UI tests that drive the
real built app:

```sh
xcodebuild -project BondingMachine.xcodeproj -scheme BondingMachine \
  -configuration Debug -derivedDataPath build test
```

- **BondingMachineTests** — 151 unit tests (engine, model, physics, views, controls,
  workspaces, app behaviour)
- **BondingMachineUITests** — 42 UI tests across 8 classes, exercising every
  interactive element of the shipped app

## Screenshots from the command line

The app ships a built-in exporter that renders all six workspaces to PNG:

```sh
build/Build/Products/Debug/BondingMachine.app/Contents/MacOS/BondingMachine \
  --reset-store --export-screenshots screenshots/.raw
```

Full-resolution captures land in `screenshots/.raw/`; the README uses 1440 px-wide
copies in `screenshots/`.

## Project layout

```
BondingMachine/
  App/       Application entry, main window, menus
  Engine/    Simulation engine, bond physics, sample library
  Model/     Domain model (samples, nets, bonds, logs)
  UI/        Workspaces, views, controls (all programmatic AppKit)
  Export/    PNG screenshot exporter
  Theme/     Dark theme, fonts, drawing helpers
Tools/       Icon and in-app help image generators
scripts/     Scheme patch helper (run after xcodegen generate)
```