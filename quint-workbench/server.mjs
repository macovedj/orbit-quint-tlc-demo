#!/usr/bin/env node
// Orbit Quint + TLC Workbench server (zero npm dependencies).
// Runs inside native Node or edit.dev's WASI Node alongside `devenv/java`
// (`wa-test.dev/macovedj/java@21.0.11-devenv.5`) and `tla/tla2tools.jar`.
import http from "node:http";
import {
  copyFileSync,
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from "node:fs";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";
import path from "node:path";

function parseCliArgs(argv) {
  const out = { port: null, host: null, workspace: null, tlaDir: null };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if ((a === "--port" || a === "-p") && argv[i + 1]) {
      out.port = Number(argv[++i]);
    } else if (a === "--host" && argv[i + 1]) {
      out.host = argv[++i];
    } else if ((a === "--workspace" || a === "-w") && argv[i + 1]) {
      out.workspace = argv[++i];
    } else if (a === "--tla-dir" && argv[i + 1]) {
      out.tlaDir = argv[++i];
    } else if (!a.startsWith("-") && !out.workspace) {
      out.workspace = a;
    }
  }
  return out;
}

const CLI = parseCliArgs(process.argv.slice(2));
const PORT = Number(CLI.port ?? process.env.PORT ?? 4040);
const HOST = CLI.host ?? process.env.HOST ?? "127.0.0.1";
const WORKBENCH_DIR = path.dirname(fileURLToPath(import.meta.url));
const REPO_FALLBACK = path.resolve(WORKBENCH_DIR, "..");
const ROOT = (() => {
  if (CLI.workspace) return path.resolve(CLI.workspace);
  if (process.env.QUINT_WORKSPACE) return path.resolve(process.env.QUINT_WORKSPACE);
  const cwd = process.cwd();
  if (existsSync(path.join(cwd, "specs")) || hasQntFiles(cwd)) return cwd;
  return REPO_FALLBACK;
})();
const TLA_DIR = path.join(ROOT, "tla");
const BUNDLED_TLA_DIR = [
  CLI.tlaDir,
  process.env.QUINT_TLA_DIR,
  path.join(WORKBENCH_DIR, "tla"),
  "/opt/quint-workbench/tla",
  TLA_DIR,
].find((d) => d && existsSync(path.join(d, "tla2tools.jar"))) || TLA_DIR;
const HTML_PATH = path.join(WORKBENCH_DIR, "index.html");

function hasQntFiles(dir) {
  try {
    return readdirSync(dir).some((f) => f.endsWith(".qnt"));
  } catch {
    return false;
  }
}

const SPECS = {
  alerts: {
    id: "alerts",
    label: "alerts.qnt (Alerts · 100% BFS)",
    path: "specs/alerts.qnt",
    protocolName: "alertsProtocol",
    defaultModule: "alertsAsBuilt",
    defaultInvariant: "noDuplicateAlert",
    repairedModule: "alertsRepaired",
    repairedAllInvariant: "allAlertSafety",
    allowBfsForRepaired: true,
    modules: [
      { name: "alertsAsBuilt", label: "alertsAsBuilt (a40b114 · buggy)" },
      { name: "alertsRepaired", label: "alertsRepaired (dedupTag + silentTakeover)" },
    ],
    invariants: [
      {
        name: "noDuplicateAlert",
        group: "alerts",
        summary: "OS notification tray never holds two distinct-tag notifications for the same (target, eventId) (Bug #4)",
      },
      {
        name: "noSpuriousReconnectAlert",
        group: "alerts",
        summary: "Duplicate-session reconnect takeover never enqueues a Web Push or shows an OS notification (Bug #3)",
      },
      {
        name: "noSelfAlert",
        group: "alerts",
        summary: "A user never receives a notification for their own join or chat",
      },
      {
        name: "noAlertWhileFocused",
        group: "alerts",
        summary: "Notification is never shown while the target user is actively focused on the same room",
      },
      {
        name: "allAlertSafety",
        group: "all",
        summary: "Conjunction of all 4 alert invariants (100% exhaustive BFS on alertsRepaired)",
      },
    ],
  },
  orbit: {
    id: "orbit",
    label: "orbit.qnt (Full Protocol · DFID)",
    path: "specs/orbit.qnt",
    protocolName: "orbitProtocol",
    defaultModule: "orbitAsBuilt",
    defaultInvariant: "noDoubleDesktopNotification",
    repairedModule: "orbitRepaired",
    repairedAllInvariant: "allSafety",
    allowBfsForRepaired: false,
    modules: [
      { name: "orbitAsBuilt", label: "orbitAsBuilt (a40b114 · buggy)" },
      { name: "orbitRepaired", label: "orbitRepaired (all 6 fixes)" },
    ],
    invariants: [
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
    ],
  },
};

function discoverSpecs() {
  const catalog = {};
  for (const [id, cfg] of Object.entries(SPECS)) {
    if (existsSync(path.join(ROOT, cfg.path))) {
      catalog[id] = cfg;
    }
  }
  const knownPaths = new Set(Object.values(catalog).map((s) => s.path));
  const scanDirs = [
    { dir: path.join(ROOT, "specs"), relPrefix: "specs/" },
    { dir: ROOT, relPrefix: "" },
  ];
  for (const { dir, relPrefix } of scanDirs) {
    if (!existsSync(dir)) continue;
    let entries = [];
    try {
      entries = readdirSync(dir).filter((f) => f.endsWith(".qnt")).sort();
    } catch {
      continue;
    }
    for (const file of entries) {
      const relPath = `${relPrefix}${file}`;
      if (knownPaths.has(relPath)) continue;
      knownPaths.add(relPath);
      const id = file.replace(/\.qnt$/, "");
      const text = readFileSync(path.join(ROOT, relPath), "utf8");
      const parsed = parseQuintSpec(text);
      const modNames = parsed.modules.map((m) => m.name);
      const invDefs = parsed.definitions.filter((d) => d.category === "invariant");
      const protocolName = modNames[0] || id;
      const runnableMods = modNames.filter((m) => existsSync(path.join(TLA_DIR, `${m}.tla`)));
      catalog[id] = {
        id,
        label: runnableMods.length > 0 ? `${file} (TLC ready)` : `${file} (Spec browser)`,
        path: relPath,
        protocolName,
        defaultModule: runnableMods[0] || modNames[0] || id,
        defaultInvariant: invDefs[0]?.name || "",
        repairedModule: runnableMods[1] || null,
        repairedAllInvariant: invDefs[invDefs.length - 1]?.name || "",
        allowBfsForRepaired: true,
        modules: (runnableMods.length > 0 ? runnableMods : modNames).map((m) => ({
          name: m,
          label: m,
        })),
        invariants: invDefs.map((d) => ({
          name: d.name,
          group: "spec",
          summary: (d.doc || "").split("\n")[0] || d.signature,
        })),
      };
    }
  }
  return catalog;
}

function resolveSpec(specId, moduleName) {
  const catalog = discoverSpecs();
  if (specId && catalog[specId]) return catalog[specId];
  if (moduleName) {
    for (const s of Object.values(catalog)) {
      if (s.modules.some((m) => m.name === moduleName)) return s;
    }
  }
  return catalog.alerts || Object.values(catalog)[0] || SPECS.alerts;
}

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

// ---------------------------------------------------------------------------
// Rich Quint Spec Parser (Modules, Types, Vars, Helpers, Actions, Invariants)
// ---------------------------------------------------------------------------

function stripLineComment(line) {
  let inStr = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === '"' && line[i - 1] !== "\\") inStr = !inStr;
    if (!inStr && ch === "/" && line[i + 1] === "/") {
      return { code: line.slice(0, i), comment: line.slice(i + 2).trim() };
    }
  }
  return { code: line, comment: "" };
}

function countDelimiters(code) {
  let brace = 0;
  let paren = 0;
  let bracket = 0;
  let inStr = false;
  for (let i = 0; i < code.length; i++) {
    const ch = code[i];
    if (ch === '"' && code[i - 1] !== "\\") {
      inStr = !inStr;
      continue;
    }
    if (inStr) continue;
    if (ch === "{") brace++;
    else if (ch === "}") brace--;
    else if (ch === "(") paren++;
    else if (ch === ")") paren--;
    else if (ch === "[") bracket++;
    else if (ch === "]") bracket--;
  }
  return { brace, paren, bracket };
}

function extractBalancedBlock(text, openIdx) {
  let depth = 0;
  let inStr = false;
  let inLineComment = false;
  for (let i = openIdx; i < text.length; i++) {
    const ch = text[i];
    if (inLineComment) {
      if (ch === "\n") inLineComment = false;
      continue;
    }
    if (inStr) {
      if (ch === '"' && text[i - 1] !== "\\") inStr = false;
      continue;
    }
    if (ch === "/" && text[i + 1] === "/") {
      inLineComment = true;
      i++;
      continue;
    }
    if (ch === '"') {
      inStr = true;
      continue;
    }
    if (ch === "{") depth++;
    else if (ch === "}") {
      depth--;
      if (depth === 0) return { content: text.slice(openIdx + 1, i), endIdx: i };
    }
  }
  return null;
}

function splitTopLevelCommas(text) {
  const items = [];
  let start = 0;
  let brace = 0;
  let paren = 0;
  let bracket = 0;
  let inStr = false;
  let inLineComment = false;
  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    if (inLineComment) {
      if (ch === "\n") inLineComment = false;
      continue;
    }
    if (inStr) {
      if (ch === '"' && text[i - 1] !== "\\") inStr = false;
      continue;
    }
    if (ch === "/" && text[i + 1] === "/") {
      inLineComment = true;
      i++;
      continue;
    }
    if (ch === '"') {
      inStr = true;
      continue;
    }
    if (ch === "{") brace++;
    else if (ch === "}") brace--;
    else if (ch === "(") paren++;
    else if (ch === ")") paren--;
    else if (ch === "[") bracket++;
    else if (ch === "]") bracket--;
    else if (ch === "," && brace === 0 && paren === 0 && bracket === 0) {
      const part = text.slice(start, i).trim();
      if (part) items.push(part);
      start = i + 1;
    }
  }
  const tail = text.slice(start).trim();
  if (tail) items.push(tail);
  return items;
}

function stripLeadingComments(expr) {
  return expr
    .split("\n")
    .filter((l) => !/^\s*\/\//.test(l))
    .join("\n")
    .trim();
}

function parseParams(sigLine) {
  const m = /\(([^)]*)\)/.exec(sigLine);
  if (!m || !m[1].trim()) return [];
  return splitTopLevelCommas(m[1]).map((p) => {
    const idx = p.indexOf(":");
    if (idx === -1) return { name: p.trim(), type: "" };
    return { name: p.slice(0, idx).trim(), type: p.slice(idx + 1).trim() };
  });
}

function parseRecordFields(source) {
  const open = source.indexOf("{");
  if (open === -1) return [];
  const blk = extractBalancedBlock(source, open);
  if (!blk) return [];
  const fields = [];
  for (const rawLine of blk.content.split("\n")) {
    const { code, comment } = stripLineComment(rawLine);
    const trimmed = code.trim().replace(/,$/, "").trim();
    if (!trimmed) continue;
    const fm = /^([A-Za-z_]\w*)\s*:\s*(.+)$/.exec(trimmed);
    if (fm) {
      fields.push({ name: fm[1], type: fm[2].trim(), doc: comment });
    }
  }
  return fields;
}

function analyzeAction(source) {
  const eqIdx = source.indexOf("=");
  const body = eqIdx >= 0 ? source.slice(eqIdx + 1).trim() : source;
  const guards = [];
  const updates = [];
  const unchanged = [];
  const locals = [];
  const branches = [];

  // Extract top-level `val name = ...` bindings inside action block
  const localRe = /^\s*val\s+([A-Za-z_]\w*)(?:\s*:\s*[^=]+)?\s*=\s*/gm;
  let lm;
  while ((lm = localRe.exec(body)) !== null) {
    const name = lm[1];
    // Grab until next `\n    val ` or `\n    all` or `\n    any` or `\n    nondet`
    const rest = body.slice(lm.index + lm[0].length);
    const stop = rest.search(/\n\s+(?:val\s+|all\s*\{|any\s*\{|nondet\s+)/);
    const expr = (stop >= 0 ? rest.slice(0, stop) : rest.split("\n")[0]).trim();
    locals.push({ name, expr });
  }

  // Find the main `all { ... }` block if present
  const allMatch = /\ball\s*\{/.exec(body);
  const anyMatch = /\bany\s*\{/.exec(body);

  if (anyMatch && (!allMatch || anyMatch.index < allMatch.index)) {
    const open = anyMatch.index + anyMatch[0].length - 1;
    const blk = extractBalancedBlock(body, open);
    if (blk) {
      for (const rawItem of splitTopLevelCommas(blk.content)) {
        const clean = stripLeadingComments(rawItem);
        if (clean) branches.push(clean);
      }
    }
  } else if (allMatch) {
    const open = allMatch.index + allMatch[0].length - 1;
    const blk = extractBalancedBlock(body, open);
    if (blk) {
      for (const rawItem of splitTopLevelCommas(blk.content)) {
        const clean = stripLeadingComments(rawItem);
        if (!clean) continue;
        const upMatch = /^([A-Za-z_]\w*)'\s*=\s*([\s\S]+)$/.exec(clean);
        if (upMatch) {
          const varName = upMatch[1];
          const expr = upMatch[2].trim();
          if (expr === varName) {
            unchanged.push(varName);
          } else {
            updates.push({ variable: varName, expr });
          }
        } else {
          guards.push(clean);
        }
      }
    }
  }

  return { guards, updates, unchanged, locals, branches };
}

function collectDocAbove(lines, startIdx) {
  const docLines = [];
  for (let i = startIdx - 1; i >= 0; i--) {
    const trimmed = lines[i].trim();
    if (!trimmed) break;
    if (/^\/\/\s*[-=]{3,}/.test(trimmed)) break;
    if (trimmed.startsWith("///")) {
      docLines.unshift(trimmed.slice(3).replace(/^ /, ""));
    } else if (trimmed.startsWith("//")) {
      docLines.unshift(trimmed.slice(2).replace(/^ /, ""));
    } else {
      break;
    }
  }
  return docLines.join("\n").trim();
}

const DECL_RE =
  /^\s*(type|const|var|action|pure\s+val|val|pure\s+def|def)\s+([A-Za-z_]\w*)\b/;

function parseQuintSpec(text, invariantNames = null) {
  const lines = text.split("\n");
  const modules = [];
  const definitions = [];
  const invSet = invariantNames ? new Set(invariantNames) : null;

  let currentModule = null;
  let moduleDepth = 0;
  let inBlockComment = false;

  for (let i = 0; i < lines.length; i++) {
    const rawLine = lines[i];
    const trimmed = rawLine.trim();

    if (inBlockComment) {
      if (trimmed.includes("*/")) inBlockComment = false;
      continue;
    }
    if (trimmed.startsWith("/*")) {
      if (!trimmed.includes("*/")) inBlockComment = true;
      continue;
    }
    if (!trimmed || trimmed.startsWith("//")) continue;

    // Track module entry/exit
    const modMatch = /^\s*module\s+([A-Za-z_]\w*)/.exec(rawLine);
    if (modMatch) {
      currentModule = modMatch[1];
      modules.push({ name: currentModule, line: i + 1 });
      const { code } = stripLineComment(rawLine);
      moduleDepth = countDelimiters(code).brace;
      continue;
    }

    // Only parse top-level declarations inside a module (moduleDepth === 1)
    const declMatch = moduleDepth === 1 ? DECL_RE.exec(rawLine) : null;
    if (declMatch) {
      const rawKind = declMatch[1].replace(/\s+/g, " ");
      const name = declMatch[2];
      const startIdx = i;
      let doc = collectDocAbove(lines, startIdx);

      // Scan forward until declaration is complete (balanced braces/parens/brackets
      // AND next non-blank line at moduleDepth 1 starts a new decl / comment / `}`)
      let brace = 0;
      let paren = 0;
      let bracket = 0;
      let endIdx = startIdx;

      for (let j = startIdx; j < lines.length; j++) {
        const { code, comment } = stripLineComment(lines[j]);
        if (j === startIdx && !doc && comment) doc = comment;
        const d = countDelimiters(code);
        brace += d.brace;
        paren += d.paren;
        bracket += d.bracket;
        endIdx = j;

        if (brace <= 0 && paren <= 0 && bracket <= 0) {
          // If this line ends with `=` or `and` or `or` or `if (...)` or `else`, keep reading continuation lines
          const codeTrim = code.trim();
          const continues =
            /[=,(]$/.test(codeTrim) ||
            /\b(and|or|implies|else)$/.test(codeTrim) ||
            /^\s*if\s*\(/.test(codeTrim);
          if (!continues) {
            // Also check if next non-empty line is deeply indented continuation (e.g. `if/else` or `and`)
            const nextLine = lines[j + 1];
            if (nextLine && /^\s{4,}(?!\/\/)(?!type\b|const\b|var\b|action\b|pure\b|val\b|def\b|\})/.test(nextLine)) {
              const nextTrim = nextLine.trim();
              if (
                nextTrim.startsWith(".") ||
                nextTrim.startsWith("else") ||
                nextTrim.startsWith("implies") ||
                nextTrim.startsWith("and ") ||
                nextTrim.startsWith("or ") ||
                rawKind === "val" ||
                rawKind === "pure val" ||
                rawKind === "def" ||
                rawKind === "pure def"
              ) {
                continue;
              }
            }
            break;
          }
        }
      }

      const source = lines.slice(startIdx, endIdx + 1).join("\n");
      const signature = stripLineComment(lines[startIdx]).code.trim().replace(/\s*=\s*\{?$/, "").trim();
      const isInv =
        rawKind === "val" &&
        (invSet ? invSet.has(name) : /:\s*bool\b/.test(signature));
      let category = "helper";
      if (rawKind === "action") category = "action";
      else if (rawKind === "type") category = "type";
      else if (rawKind === "var") category = "var";
      else if (rawKind === "const") category = "const";
      else if (isInv) category = "invariant";

      const defObj = {
        name,
        kind: rawKind,
        category,
        module: currentModule,
        line: startIdx + 1,
        endLine: endIdx + 1,
        signature,
        doc,
        source,
        params: rawKind === "action" || rawKind.includes("def") ? parseParams(signature) : [],
        fields: rawKind === "type" ? parseRecordFields(source) : [],
        analysis: rawKind === "action" ? analyzeAction(source) : null,
        references: [],
        usedBy: [],
      };
      definitions.push(defObj);
      i = endIdx;
      continue;
    }

    const { code } = stripLineComment(rawLine);
    moduleDepth += countDelimiters(code).brace;
    if (moduleDepth <= 0) {
      moduleDepth = 0;
      currentModule = null;
    }
  }

  // Compute cross-references (`references` and `usedBy`) across all declared symbols
  const knownNames = new Set(definitions.map((d) => d.name));
  const byName = new Map(definitions.map((d) => [d.name, d]));
  for (const defObj of definitions) {
    const codeOnly = defObj.source
      .split("\n")
      .map((l) => stripLineComment(l).code)
      .join("\n")
      .replace(/"[^"]*"/g, '""');
    const refs = new Set();
    const identRe = /\b([A-Za-z_]\w*)\b/g;
    let im;
    while ((im = identRe.exec(codeOnly)) !== null) {
      const id = im[1];
      if (id !== defObj.name && knownNames.has(id)) {
        refs.add(id);
      }
    }
    defObj.references = [...refs];
    for (const targetName of refs) {
      const target = byName.get(targetName);
      if (target && !target.usedBy.includes(defObj.name)) {
        target.usedBy.push(defObj.name);
      }
    }
  }

  const symbols = definitions.map((d) => ({
    kind: d.kind,
    category: d.category,
    name: d.name,
    line: d.line,
    endLine: d.endLine,
  }));

  return { modules, symbols, definitions };
}

function parseQuintOutline(text) {
  const parsed = parseQuintSpec(text);
  return { modules: parsed.modules, symbols: parsed.symbols };
}

function parseNotificationRecords(rawStr, defaults = {}) {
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
    const actor = getField("actor");
    const target = getField("target");
    const source = getField("source") ?? defaults.source ?? null;
    const tag = getField("tag");
    const eventId = getField("eventId");
    const wasReconnect = getField("wasReconnect");
    if (kind || source || tag) {
      events.push({
        channel: defaults.channel ?? null,
        eventId: eventId !== null ? Number(eventId) : null,
        actor,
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

function parseTlcOutput(
  stdout,
  stderr,
  exitCode,
  moduleName,
  requestedInvariant,
  protocolName = "orbitProtocol",
) {
  const combined = stdout + (stderr ? `\n${stderr}` : "");
  const prefix = `${moduleName}_${protocolName}_`;

  // Stats
  const stats = {
    generated: null,
    distinct: null,
    leftOnQueue: null,
    depth: null,
    tlcSeconds: null,
    exhaustive: false,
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
  stats.exhaustive =
    /Model checking completed\. No error has been found\./.test(combined) &&
    stats.leftOnQueue === 0;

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

    // When TLC folds a nondet branch inside `step` (e.g. `swReceivePush(pkt)`),
    // promote `vars.lastAction` so the step title and editor jump target stay exact.
    if (actionName === "step" && vars.lastAction) {
      const cleanLast = vars.lastAction.replace(/^"|"$/g, "");
      if (/^[A-Za-z_]\w*$/.test(cleanLast)) {
        actionName = cleanLast;
        actionCall = cleanLast;
      }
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
  let alerts = [];
  if (lastStep) {
    if (protocolName === "alertsProtocol") {
      const trayAlerts = parseNotificationRecords(lastStep.vars.osTray, {
        channel: "OS Notification Tray",
      });
      const pushAlerts = parseNotificationRecords(lastStep.vars.inFlightPush, {
        channel: "In-Flight Web Push",
        source: "webpush (queued)",
      });
      if (violatedInvariant === "noDuplicateAlert" && trayAlerts.length > 0) {
        alerts = trayAlerts;
      } else if (violatedInvariant === "noSpuriousReconnectAlert") {
        alerts = [...trayAlerts, ...pushAlerts].filter((a) => a.wasReconnect);
      } else {
        alerts = [...trayAlerts, ...pushAlerts];
      }
    } else {
      alerts = parseNotificationRecords(lastStep.vars.pushEvents);
    }
  }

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

function runTlc({ specCfg, moduleName, invariant, mode, depth, simRuns, simDepth }) {
  const cfg = specCfg || resolveSpec(null, moduleName);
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
    copyFileSync(path.join(BUNDLED_TLA_DIR, "Apalache.tla"), path.join(runDir, "Apalache.tla"));
    copyFileSync(path.join(BUNDLED_TLA_DIR, "Variants.tla"), path.join(runDir, "Variants.tla"));

    const invSym = `${moduleName}_${cfg.protocolName}_${invariant}`;
    writeFileSync(
      dstCfg,
      `INIT q_init\nNEXT q_step\nINVARIANT ${invSym}\n`,
      "utf8",
    );

    const jarPath = path.join(BUNDLED_TLA_DIR, "tla2tools.jar");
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
      const parsed = parseTlcOutput(
        stdout,
        stderr,
        code ?? -1,
        moduleName,
        invariant,
        cfg.protocolName,
      );
      resolve({
        ...parsed,
        elapsedMs: Date.now() - startMs,
        spec: cfg.id,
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
    const catalog = discoverSpecs();
    const specCfg = resolveSpec(url.searchParams.get("spec"), null);
    const fullSpecPath = path.join(ROOT, specCfg.path);
    const text = existsSync(fullSpecPath) ? readFileSync(fullSpecPath, "utf8") : "";
    const parsed = parseQuintSpec(
      text,
      specCfg.invariants?.length ? specCfg.invariants.map((i) => i.name) : null,
    );
    const tlcAvailable = specCfg.modules.some((m) =>
      existsSync(path.join(TLA_DIR, `${m.name}.tla`)),
    );
    sendJson(res, 200, {
      specId: specCfg.id,
      specs: Object.values(catalog).map((s) => ({ id: s.id, label: s.label, path: s.path })),
      path: specCfg.path,
      text,
      outline: { modules: parsed.modules, symbols: parsed.symbols },
      definitions: parsed.definitions,
      modules: specCfg.modules,
      defaultModule: specCfg.defaultModule,
      defaultInvariant: specCfg.defaultInvariant,
      repairedModule: specCfg.repairedModule,
      repairedAllInvariant: specCfg.repairedAllInvariant,
      allowBfsForRepaired: specCfg.allowBfsForRepaired,
      invariants: specCfg.invariants,
      jdkHome: findJdkHome(),
      tlaReady: existsSync(path.join(BUNDLED_TLA_DIR, "tla2tools.jar")) && tlcAvailable,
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
    const specCfg = resolveSpec(payload.spec, payload.module);
    const allowedModules = new Set(specCfg.modules.map((m) => m.name));
    const allowedInvariants = new Set(specCfg.invariants.map((i) => i.name));
    const moduleName = allowedModules.has(payload.module)
      ? payload.module
      : specCfg.defaultModule;
    const invariant = allowedInvariants.has(payload.invariant)
      ? payload.invariant
      : specCfg.defaultInvariant;
    const mode = ["bfs", "dfid", "simulate"].includes(payload.mode) ? payload.mode : "bfs";
    const depth = Math.max(1, Math.min(8, Number(payload.depth) || 4));
    const simRuns = Math.max(1, Math.min(500, Number(payload.simRuns) || 120));
    const simDepth = Math.max(1, Math.min(50, Number(payload.simDepth) || 20));

    // Only auto-upgrade BFS -> DFID for specs with unbounded counters (orbitRepaired);
    // alertsRepaired is bounded and completes 100% exhaustive BFS in seconds!
    const effectiveMode =
      !specCfg.allowBfsForRepaired && moduleName === specCfg.repairedModule && mode === "bfs"
        ? "dfid"
        : mode;

    runningTlc = true;
    try {
      const result = await runTlc({
        specCfg,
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

export { SPECS, discoverSpecs, parseQuintOutline, parseQuintSpec, parseTlcOutput, runTlc, runReplay, server };

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  server.listen(PORT, HOST, () => {
    console.log(`Orbit Quint + TLC Workbench listening at http://${HOST}:${PORT}/`);
    console.log(`JDK home: ${findJdkHome() || "(not found — will rely on JAVA_HOME/default)"}`);
  });
}
