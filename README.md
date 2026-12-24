# Orbit Quint + TLC Workbench (Java 21 WASI JIT)

Interactive Quint + TLC model-checking workbench for **Orbit / Olympia Academy** (`specs/orbit.qnt`), running real **TLC (`tla2tools.jar`)** on **`wa-staging.dev/macovedj/java@21.0.11-devenv.5`** (Ristretto + Stage 2f Wasm JIT) directly inside `edit-test.dev`.

## Quick Start in `edit-test.dev`

1. Import this repo (`https://github.com/macovedj/orbit-quint-tlc-demo`) in `https://edit-test.dev`.
2. Open the terminal and run:
   ```sh
   sh run.sh
   ```
   *(First run automatically fetches minimal Eclipse Temurin 21 into `/jdk` via `java@21.0.11-devenv.5`, then starts the workbench on port `4040`.)*
3. Open port `4040` in the **App Preview** pane alongside `specs/orbit.qnt` and click **Verify with TLC**.

## Included Specs & Invariants
- **`specs/orbit.qnt`** — models `src/worker.ts` (`OfficeRoom`), `src/useRoom.ts`, `src/useMedia.ts`, and `public/sw.js` with `orbitAsBuilt` (reproducing 6 real bugs, including `noDoubleDesktopNotification` and `noSpuriousReconnectPush`) and `orbitRepaired` (`allSafety` holds).
- **`specs/orbit-scenarios.qnt`** & **`specs/replay-worker.mjs`** — deterministic witnesses & real `OfficeRoom` Durable Object replay harness.
- **`tla/`** — standalone `tla2tools.jar` (4.3 MB), `Apalache.tla`, `Variants.tla`, and compiled `orbitAsBuilt.tla` / `orbitRepaired.tla`.
