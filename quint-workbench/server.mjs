#!/usr/bin/env node
// Orbit Quint + TLC Workbench server (zero npm dependencies).
// Runs inside native Node or edit.dev's WASI Node alongside `devenv/java`
// (`wa-staging.dev/macovedj/java@21.0.11-devenv.2`) and `tla/tla2tools.jar`.
import http from "node:http";
import {
  copyFileSync,
  existsSync,
  mkdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from "node:fs";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";
import path from "node:path";

const PORT = Number(process.env.PORT ?? 4040);
const HOST = process.env.HOST ?? "127.0.0.1";
const WORKBENCH_DIR = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(WORKBENCH_DIR, "..");
const TLA_DIR = path.join(ROOT, "tla");
const SPEC_PATH = path.join(ROOT, "specs", "orbit.qnt");
const HTML_PATH = path.join(WORKBENCH_DIR, "index.html");

const ALLOWED_MODULES = new Set(["orbitAsBuilt", "orbitRepaired"]);
const INVARIANTS = [
  {
    name: "noDoubleDesktopNotification",
    group: "alerts",
    summary: "Backgrounded subscribed tab never gets 2 distinct-tag desktop alerts for one event (Bug #4)",
  },
  {
    name: "noSpuriousReconnectPush",
    group: "alerts",
    summary: "Duplicate-session reconnect takeover never fires a spurious 'entered room' push alert (Bug #3)",
  },
  {
    name: "noNearbyChatAcousticLeak",
    group: "privacy",
    summary: "Nearby chat never crosses acoustic zone walls during 65ms avatar throttle (Bug #1)",
  },
  {
    name: "noCrossZoneWebRtcSignal",
    group: "privacy",
    summary: "OfficeRoom.handleSignal never relays WebRTC offers across acoustic zones (Bug #2)",
  },
  {
    name: "noStaleOfferReplay",
    group: "webrtc",
    summary: "Stale queued offer from a prior session epoch is never applied after reconnect (Bug #5)",
  },
  {
    name: "noPermanentMediaWedge",
    group: "webrtc",
    summary: "Polite peer reconnect or applySignal error never leaves media permanently wedged (Bug #6)",
  },
  {
    name: "roomSessionBijection",
    group: "session",
    summary: "Cross-checks Lean's BijectionInv across all async interleavings & hibernation",
  },
  {
    name: "allSafety",
    group: "all",
    summary: "Conjunction of all 7 safety invariants",
  },
];
const ALLOWED_INVARIANTS = new Set(INVARIANTS.map((i) => i.name));

function findJdkHome() {
  const candidates = [
    process.env.ORBIT_JDK_HOME,
    path.join(ROOT, "jdk"),
    "/code/spring-edit-demo/jdk",
    "/jdk",
  ].filter(Boolean);
  for (const dir of candidates) {
    if (existsSync(path.join(dir, "lib", "modules"))) {
      return dir;
    }
  }
  return process.env.ORBIT_JDK_HOME || null;
}

function parseQuintOutline(text) {
  const modules = [];
  const symbols = [];
  const lines = text.split("\n");
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    const mod = /^\s*module\s+([A-Za-z_]\w*)/.exec(line);
    if (mod) modules.push({ name: mod[1], line: i + 1 });
    const sym = /^\s*(var|val|const|action|def|pure\s+def)\s+([A-Za-z_]\w*)/.exec(line);
    if (sym) {
      symbols.push({
        kind: sym[1].replace(/\s+/g, " "),
        name: sym[2],
        line: i + 1,
      });
    }
  }
  return { modules, symbols };
}

function parsePushEvents(rawStr) {
  if (!rawStr || rawStr.trim() === "{}") return [];
  const events = [];
  const recRe = /\[([^\]]+)\]/g;
  let m;
  while ((m = recRe.exec(rawStr)) !== null) {
    const body = m[1];
    const getField = (k) => {
      const fm = new RegExp(`${k}\\s*\\|->\\s*("[^"]*"|\\w+)`).exec(body);
      if (!fm) return null;
      return fm[1].startsWith('"') ? fm[1].slice(1, -1) : fm[1];
    };
    const kind = getField("kind");
    const target = getField("target");
    const source = getField("source");
    const tag = getField("tag");
    const eventId = getField("eventId");
    const wasReconnect = getField("wasReconnect");
    if (kind || source || tag) {
      events.push({
        eventId: eventId !== null ? Number(eventId) : null,
        target,
        kind,
        source,
        tag,
        wasReconnect: wasReconnect === "TRUE",
      });
    }
  }
  return events;
}

function cleanTlaValue(val) {
  return val.replace(/\s+/g, " ").trim();
}

function parseTlcOutput(stdout, stderr, exitCode, moduleName, requestedInvariant) {
  const combined = stdout + (stderr ? `\n${stderr}` : "");
  const prefix = `${moduleName}_orbitProtocol_`;

  // Stats
  const stats = {
    generated: null,
    distinct: null,
    leftOnQueue: null,
    depth: null,
    tlcSeconds: null,
  };
  const genMatches = [...combined.matchAll(/(\d+)\s+states generated,\s+(\d+)\s+distinct states found(?:,\s+(\d+)\s+states left on queue)?/g)];
  if (genMatches.length > 0) {
    const last = genMatches[genMatches.length - 1];
    stats.generated = Number(last[1]);
    stats.distinct = Number(last[2]);
    if (last[3] !== undefined) stats.leftOnQueue = Number(last[3]);
  }
  const depthMatch = /The depth of the complete state graph search is (\d+)/.exec(combined);
  if (depthMatch) stats.depth = Number(depthMatch[1]);
  const finMatch = /Finished in\s+(\d+)s/.exec(combined);
  if (finMatch) stats.tlcSeconds = Number(finMatch[1]);

  // Violated invariant
  const violMatch = /Error:\s+Invariant\s+(\S+)\s+is violated/.exec(combined);
  const rawViolated = violMatch ? violMatch[1] : null;
  const violatedInvariant = rawViolated
    ? rawViolated.replace(prefix, "") === "q_inv"
      ? requestedInvariant
      : rawViolated.replace(prefix, "")
    : null;

  // Parse state trace blocks: `State N: <header>`
  const steps = [];
  const stateRe = /^State (\d+):\s*<([^>]+)>/gm;
  const matches = [...combined.matchAll(stateRe)];
  for (let i = 0; i < matches.length; i++) {
    const cur = matches[i];
    const nextIdx = i + 1 < matches.length ? matches[i + 1].index : combined.length;
    let block = combined.slice(cur.index + cur[0].length, nextIdx);
    // Stop before summary lines after last state
    const endMarker = block.search(/\n\d+\s+states generated|\nFinished in|\nProgress:/);
    if (endMarker >= 0) block = block.slice(0, endMarker);

    const rawHeader = cur[2].trim();
    let actionName = "init";
    let actionCall = "init";
    if (!/Initial predicate/i.test(rawHeader)) {
      const stripped = rawHeader.replace(new RegExp(prefix, "g"), "");
      const callMatch = /^([A-Za-z_]\w*(?:\([^)]*\))?)/.exec(stripped);
      if (callMatch) {
        actionCall = callMatch[1];
        actionName = actionCall.split("(")[0];
      } else {
        actionCall = stripped.split(/\s+line\s+/)[0].trim();
        actionName = actionCall;
      }
    }

    // Parse `/\ varName = value` entries
    const vars = {};
    const varRe = /^\/\\\s+([A-Za-z0-9_]+)\s*=\s*/gm;
    const vMatches = [...block.matchAll(varRe)];
    for (let j = 0; j < vMatches.length; j++) {
      const vm = vMatches[j];
      const vStart = vm.index + vm[0].length;
      const vEnd = j + 1 < vMatches.length ? vMatches[j + 1].index : block.length;
      const shortKey = vm[1].startsWith(prefix) ? vm[1].slice(prefix.length) : vm[1];
      vars[shortKey] = cleanTlaValue(block.slice(vStart, vEnd));
    }

    steps.push({
      index: Number(cur[1]) - 1,
      actionName,
      actionCall,
      rawHeader,
      vars,
      violated: false,
    });
  }

  let verdict = "error";
  if (exitCode === 0 && !violMatch) {
    verdict = "passed";
  } else if (violMatch || (exitCode >= 10 && exitCode <= 14)) {
    verdict = "violated";
    if (steps.length > 0) {
      steps[steps.length - 1].violated = true;
    }
  }

  const lastStep = steps.length > 0 ? steps[steps.length - 1] : null;
  const alerts = lastStep ? parsePushEvents(lastStep.vars.pushEvents) : [];

  return {
    verdict,
    exitCode,
    violatedInvariant,
    stats,
    steps,
    alerts,
    rawOutput: combined.slice(-16000),
  };
}

let runningTlc = false;

function runTlc({ moduleName, invariant, mode, depth, simRuns, simDepth }) {
  return new Promise((resolve) => {
    const startMs = Date.now();
    const runDir = path.join(ROOT, ".tmp", "tlc-run");
    const tmpDir = path.join(ROOT, ".tmp", "tlc-tmp");
    const metaDir = path.join(ROOT, ".tmp", "tlc-meta");
    rmSync(runDir, { recursive: true, force: true });
    rmSync(metaDir, { recursive: true, force: true });
    mkdirSync(runDir, { recursive: true });
    mkdirSync(tmpDir, { recursive: true });
    mkdirSync(metaDir, { recursive: true });

    const srcTla = path.join(TLA_DIR, `${moduleName}.tla`);
    const dstTla = path.join(runDir, `${moduleName}.tla`);
    const dstCfg = path.join(runDir, `${moduleName}.cfg`);
    copyFileSync(srcTla, dstTla);
    copyFileSync(path.join(TLA_DIR, "Apalache.tla"), path.join(runDir, "Apalache.tla"));
    copyFileSync(path.join(TLA_DIR, "Variants.tla"), path.join(runDir, "Variants.tla"));

    const invSym = `${moduleName}_orbitProtocol_${invariant}`;
    writeFileSync(
      dstCfg,
      `INIT q_init\nNEXT q_step\nINVARIANT ${invSym}\n`,
      "utf8",
    );

    const jarPath = path.join(TLA_DIR, "tla2tools.jar");
    const jdkHome = findJdkHome();

    const javaArgs = ["-Xverify:none", "-Xmx1024m"];
    if (jdkHome && !process.env.JAVA_BIN_NO_JDK_FLAG) {
      javaArgs.push(`-Djava.home=${jdkHome}`);
    }
    javaArgs.push(
      `-Djava.io.tmpdir=${tmpDir}`,
      "-cp",
      jarPath,
      "tlc2.TLC",
      "-nowarning",
      "-deadlock",
      "-workers",
      "1",
      "-metadir",
      metaDir,
    );

    if (mode === "dfid") {
      javaArgs.push("-dfid", String(depth));
    } else if (mode === "simulate") {
      javaArgs.push("-simulate", `num=${simRuns}`, "-depth", String(simDepth));
    }
    javaArgs.push(dstTla);

    // Support either direct `java` (in edit.dev WASI or native) or a custom wrapper via ORBIT_JAVA_WRAPPER_JSON
    let cmd = process.env.JAVA_BIN || "java";
    let args = javaArgs;
    if (process.env.ORBIT_JAVA_WRAPPER_JSON) {
      const wrapper = JSON.parse(process.env.ORBIT_JAVA_WRAPPER_JSON);
      cmd = wrapper.cmd;
      args = [...wrapper.prefixArgs, "--", ...javaArgs];
    }

    const proc = spawn(cmd, args, {
      cwd: ROOT,
      env: { ...process.env },
      stdio: ["ignore", "pipe", "pipe"],
    });

    let stdout = "";
    let stderr = "";
    const timer = setTimeout(() => {
      try {
        proc.kill("SIGKILL");
      } catch {}
    }, 90_000);

    proc.stdout.on("data", (chunk) => {
      stdout += chunk.toString();
    });
    proc.stderr.on("data", (chunk) => {
      stderr += chunk.toString();
    });
    proc.on("error", (err) => {
      clearTimeout(timer);
      resolve({
        verdict: "error",
        exitCode: -1,
        elapsedMs: Date.now() - startMs,
        error: `Failed to spawn java: ${err.message}`,
        steps: [],
        alerts: [],
        stats: {},
        rawOutput: err.message,
      });
    });
    proc.on("close", (code) => {
      clearTimeout(timer);
      const parsed = parseTlcOutput(stdout, stderr, code ?? -1, moduleName, invariant);
      resolve({
        ...parsed,
        elapsedMs: Date.now() - startMs,
        module: moduleName,
        invariant,
        mode,
        depth,
        runtime: jdkHome ? `java (JDK ${jdkHome})` : cmd,
      });
    });
  });
}

function runReplay() {
  return new Promise((resolve) => {
    const startMs = Date.now();
    const proc = spawn(
      process.execPath,
      ["--experimental-strip-types", path.join(ROOT, "specs", "replay-worker.mjs")],
      { cwd: ROOT, stdio: ["ignore", "pipe", "pipe"] },
    );
    let stdout = "";
    let stderr = "";
    proc.stdout.on("data", (c) => { stdout += c.toString(); });
    proc.stderr.on("data", (c) => { stderr += c.toString(); });
    proc.on("error", (err) => {
      resolve({ ok: false, exitCode: -1, elapsedMs: Date.now() - startMs, output: err.message });
    });
    proc.on("close", (code) => {
      resolve({
        ok: code === 0,
        exitCode: code ?? -1,
        elapsedMs: Date.now() - startMs,
        output: (stdout + (stderr ? `\n${stderr}` : "")).trim(),
      });
    });
  });
}

function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    let body = "";
    req.on("data", (c) => {
      body += c.toString();
      if (body.length > 2_000_000) reject(new Error("body too large"));
    });
    req.on("end", () => {
      try {
        resolve(body ? JSON.parse(body) : {});
      } catch (e) {
        reject(e);
      }
    });
    req.on("error", reject);
  });
}

function sendJson(res, status, data) {
  res.writeHead(status, {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store",
  });
  res.end(JSON.stringify(data));
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || "/", `http://${HOST}:${PORT}`);

  if (req.method === "GET" && (url.pathname === "/" || url.pathname === "/index.html")) {
    const html = readFileSync(HTML_PATH, "utf8");
    res.writeHead(200, {
      "content-type": "text/html; charset=utf-8",
      "cache-control": "no-store",
    });
    res.end(html);
    return;
  }

  if (req.method === "GET" && url.pathname === "/health") {
    sendJson(res, 200, { ok: true, jdkHome: findJdkHome(), runningTlc });
    return;
  }

  if (req.method === "GET" && url.pathname === "/api/spec") {
    const text = existsSync(SPEC_PATH) ? readFileSync(SPEC_PATH, "utf8") : "";
    const outline = parseQuintOutline(text);
    sendJson(res, 200, {
      path: "specs/orbit.qnt",
      text,
      outline,
      modules: [...ALLOWED_MODULES],
      invariants: INVARIANTS,
      jdkHome: findJdkHome(),
      tlaReady: existsSync(path.join(TLA_DIR, "tla2tools.jar")),
    });
    return;
  }

  if (req.method === "POST" && url.pathname === "/api/verify") {
    if (runningTlc) {
      sendJson(res, 409, { error: "A TLC verification run is already in progress" });
      return;
    }
    let payload;
    try {
      payload = await readJsonBody(req);
    } catch {
      sendJson(res, 400, { error: "Invalid JSON body" });
      return;
    }
    const moduleName = ALLOWED_MODULES.has(payload.module) ? payload.module : "orbitAsBuilt";
    const invariant = ALLOWED_INVARIANTS.has(payload.invariant)
      ? payload.invariant
      : "noDoubleDesktopNotification";
    const mode = ["bfs", "dfid", "simulate"].includes(payload.mode) ? payload.mode : "bfs";
    const depth = Math.max(1, Math.min(8, Number(payload.depth) || 4));
    const simRuns = Math.max(1, Math.min(500, Number(payload.simRuns) || 120));
    const simDepth = Math.max(1, Math.min(50, Number(payload.simDepth) || 20));

    // Safety guard: orbitRepaired has unbounded counters, so default BFS -> DFID unless user explicitly picks simulate
    const effectiveMode = moduleName === "orbitRepaired" && mode === "bfs" ? "dfid" : mode;

    runningTlc = true;
    try {
      const result = await runTlc({
        moduleName,
        invariant,
        mode: effectiveMode,
        depth,
        simRuns,
        simDepth,
      });
      sendJson(res, 200, result);
    } finally {
      runningTlc = false;
    }
    return;
  }

  if (req.method === "POST" && url.pathname === "/api/replay") {
    const result = await runReplay();
    sendJson(res, 200, result);
    return;
  }

  res.writeHead(404);
  res.end("Not found");
});

export { parseQuintOutline, parseTlcOutput, runTlc, runReplay, server };

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  server.listen(PORT, HOST, () => {
    console.log(`Orbit Quint + TLC Workbench listening at http://${HOST}:${PORT}/`);
    console.log(`JDK home: ${findJdkHome() || "(not found — will rely on JAVA_HOME/default)"}`);
  });
}
