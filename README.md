# Orbit Quint + TLC Workbench (Java 21 WASI JIT)

Interactive Quint + TLC model-checking workbench for **Orbit / Olympia Academy** (`specs/alerts.qnt` & `specs/orbit.qnt`), running real **TLC (`tla2tools.jar`)** on **`wa-test.dev/macovedj/java@21.0.11-devenv.5`** (Ristretto + Stage 2f Wasm JIT) directly inside `edit-test.dev`.

## Quick Start in `edit-test.dev`

1. Import this repo (`https://github.com/macovedj/orbit-quint-tlc-demo`) in `https://edit-test.dev`.
2. Open the terminal and run the published `wa-test.dev/macovedj/quint` command directly:
   ```sh
   quint-ui
   ```
   *(First run installs `quint-ui` / `quint-workbench` / `tlc` from `wa-test.dev/macovedj/quint@0.1.0-devenv.2`, auto-fetches Temurin 21 into `/jdk` via `wa-test.dev/macovedj/java@21.0.11-devenv.5`, and serves the Action & Definition Browser + TLC Workbench on port `4040`.)*
3. Open port `4040` in the **App Preview** pane alongside `specs/alerts.qnt` to browse action definitions or click **Verify with TLC**.
4. You can also invoke TLC directly from the terminal via `tlc -nowarning -deadlock ...` without referencing a jar path.

## Included Specs & Invariants
- **`specs/alerts.qnt`** *(default)* — standalone specification of Orbit's desktop & Web Push alert pipeline (`src/worker.ts`, `public/sw.js`, `src/useRoom.ts`, `src/usePush.ts`) with asynchronous in-flight Web Push, tab focus transitions, and an OS notification tray deduplicating by `(target, tag)`. `alertsAsBuilt` reproduces `noDuplicateAlert` and `noSpuriousReconnectAlert`; `alertsRepaired` passes `allAlertSafety` via **100% exhaustive BFS** (`4,064` distinct states, `0` states left on queue).
- **`specs/orbit.qnt`** — full protocol spec (`OfficeRoom`, WebRTC, acoustic zones, hibernation, alerts) with `orbitAsBuilt` (6 real bugs) and `orbitRepaired` (`allSafety` holds under DFID).
- **`specs/orbit-scenarios.qnt`** & **`specs/replay-worker.mjs`** — deterministic witnesses & real `OfficeRoom` Durable Object replay harness.
- **`tla/`** — standalone `tla2tools.jar` (4.3 MB), `Apalache.tla`, `Variants.tla`, and compiled `alertsAsBuilt.tla`, `alertsRepaired.tla`, `orbitAsBuilt.tla`, `orbitRepaired.tla`.
