# Orbit Quint + TLC Workbench (Java 21 WASI JIT)

Interactive Quint + TLC model-checking workbench for **Orbit / Olympia Academy** (`specs/alerts.qnt` & `specs/orbit.qnt`), running real **TLC (`tla2tools.jar`)** on **`wa-test.dev/macovedj/java@21.0.11-devenv.5`** (Ristretto + Stage 2f Wasm JIT) directly inside `edit-test.dev`.

## Quick Start in `edit-test.dev`

1. Import this repo (`https://github.com/macovedj/orbit-quint-tlc-demo`) in `https://edit-test.dev`.
2. Open the terminal and run:
   ```sh
   sh run.sh
   ```
   *(First run automatically fetches minimal Eclipse Temurin 21 into `/jdk` via `java@21.0.11-devenv.5`, then starts the workbench on port `4040`.)*
3. Open port `4040` in the **App Preview** pane alongside `specs/alerts.qnt` and click **Verify with TLC**.

## Included Specs & Invariants
- **`specs/alerts.qnt`** *(default)* — standalone specification of Orbit's desktop & Web Push alert pipeline (`src/worker.ts`, `public/sw.js`, `src/useRoom.ts`, `src/usePush.ts`) with asynchronous in-flight Web Push, tab focus transitions, and an OS notification tray deduplicating by `(target, tag)`. `alertsAsBuilt` reproduces `noDuplicateAlert` and `noSpuriousReconnectAlert`; `alertsRepaired` passes `allAlertSafety` via **100% exhaustive BFS** (`4,064` distinct states, `0` states left on queue).
- **`specs/orbit.qnt`** — full protocol spec (`OfficeRoom`, WebRTC, acoustic zones, hibernation, alerts) with `orbitAsBuilt` (6 real bugs) and `orbitRepaired` (`allSafety` holds under DFID).
- **`specs/orbit-scenarios.qnt`** & **`specs/replay-worker.mjs`** — deterministic witnesses & real `OfficeRoom` Durable Object replay harness.
- **`tla/`** — standalone `tla2tools.jar` (4.3 MB), `Apalache.tla`, `Variants.tla`, and compiled `alertsAsBuilt.tla`, `alertsRepaired.tla`, `orbitAsBuilt.tla`, `orbitRepaired.tla`.
