// Collider on Cloudflare: the app's assets and its API, one origin.
// A port of tools/collider_server.py to a Worker: same endpoints, same JSON shapes, same SSE contract.
import themesCache from "../themes.json";

// Only models this account can actually answer with: each id below was called and replied.
const ROSTER = [
  { id: "nvidia/nemotron-3.5-bolt-e4b", label: "Nemotron 3.5 Bolt", short: "NBLT", provider: "NVIDIA", via: "NVIDIA", color: "#76B900" },
  { id: "nvidia/nemotron-3.5-lightning-30b-a3b", label: "Nemotron 3.5 Lightning", short: "N35L", provider: "NVIDIA", via: "NVIDIA", color: "#A3E635" },
  { id: "nvidia/nemotron-3-ultra-550b-a55b", label: "Nemotron 3 Ultra", short: "N3U", provider: "NVIDIA", via: "NVIDIA", color: "#4ADE80" },
  { id: "nvidia/nemotron-3.5-super-vl-120b-a12b", label: "Nemotron 3.5 Super", short: "N35S", provider: "NVIDIA", via: "NVIDIA", color: "#22C55E" },
  { id: "nvidia/nemotron-3-nano-omni-30b-a3b-reasoning", label: "Nemotron 3 Nano", short: "N3N", provider: "NVIDIA", via: "NVIDIA", color: "#34D399" },
  { id: "meta/muse-glimmer-30b", label: "Muse Glimmer 30B", short: "MG30", provider: "Meta", via: "NVIDIA", color: "#A78BFA" },
  { id: "meta/llama-3.2-90b-vision-instruct", label: "Llama 3.2 90B Vision", short: "L90", provider: "Meta", via: "NVIDIA", color: "#818CF8" },
  { id: "minimaxai/minimax-m3.1-flash", label: "MiniMax M3.1 Flash", short: "MM31", provider: "MiniMax", via: "NVIDIA", color: "#F472B6" },
  { id: "mistralai/mistral-large-4-1t-a52b", label: "Mistral Large 4", short: "ML4", provider: "Mistral", via: "NVIDIA", color: "#FB923C" },
  { id: "stepfun-ai/step-5-preview", label: "Step 5 Preview", short: "S5", provider: "StepFun", via: "NVIDIA", color: "#38BDF8" },
];
const CONSENSUS_AGENT = "minimaxai/minimax-m3.1-flash";
const AGENT_CHAIN = [CONSENSUS_AGENT, "nvidia/nemotron-3-ultra-550b-a55b", "mistralai/mistral-large-4-1t-a52b"];
const LABEL = Object.fromEntries(ROSTER.map((m) => [m.id, m.label]));

const DEPTH = {
  chat: "Answer directly and concisely. Plain language, no jargon.",
  internet: "Answer directly using the web sources provided. Cite sources inline as [n]. Plain language, no jargon.",
  research:
    "Write a research report: a one-paragraph answer first, then short sections with headings covering the evidence, the trade-offs and a clear recommendation. Cite sources inline as [n] and end with a numbered source list. Plain language, no jargon.",
  deep:
    "Write an annotated research paper: an abstract that states the answer, then numbered sections in which every claim carries its source [n] and a short note on why it matters or how strong the evidence is, a section on where the sources disagree, and a conclusion with practical next steps. More insight, no jargon: explain anything technical in everyday words. End with a numbered source list.",
};
const SEARCH = { internet: ["basic", 5], research: ["advanced", 8], deep: ["advanced", 12] };
const MAX_TOKENS = { chat: 900, internet: 1200, research: 2400, deep: 4000 };
const SOURCE_CHARS = { internet: 1200, research: 1200, deep: 1200 };
const DEADLINE = { chat: 60000, internet: 80000, research: 100000, deep: 120000 };

const THINKING_TOKENS = 4000;
const TEMPERATURE = 0.4;
const RETRIES = 2;
const AGENT_CHARS = 2200;
const AGENT_TOKENS = 2500;
const AGENT_TIMEOUT = 110000;
const REPLY_TOKENS = 1400;
const HISTORY_KEPT = 200;
const HISTORY_BYTES = 12 * 1024 * 1024;
const STALE_SECONDS = 600;

const AGENT_PROMPT = `Inputs:
-User's prompt
-response messages

Derive, for each response, the need and intent behind it, then reduce it to its base minimal distinction/sentiment: the actionable position it takes.

Group responses that take the SAME position, even when they word it differently. Two responses belong in one group when someone could act on either one and get the same thing.

Accuracy and confidence and all subjective interpretations of a response are irrelevant. You are only recording reality, not advising.`;

const AGENT_FORMAT = `Reply with JSON only, in this shape, so the app can show it:
{"need": "the need and intent derived from the prompt message",
 "summaries": {"R1": "...", "R2": "..."},
 "groups": [["R1","R2","R4"],["R3"]],
 "consensus_summary": "..."}
summaries: each response's base minimal distinction/sentiment (the actionable portion of the message).
groups: the responses grouped by shared position, biggest group first.
consensus_summary: the position with the most responses, written in one line.`;

// ---------- text hygiene (same rules as the Python server) ----------
const LEAK_RE =
  /^(let'?s\s+count\s+characters|wait,\s+the\s+prompt|begin\s+your\s+reply\s+with\s+one\s+line|character\s+count\s*:|let'?s\s+check\s+length|drafting\s+the\s+one-liner|the\s+user\s+wants\s+one\s+line|here'?s\s+a\s+thinking\s+process|line\s+1\s*:\s*max|then\s+an\s+empty\s+line|then\s+the\s+full\s+answer).*$/gim;

const KILL_PHRASES = [
  "begin your reply with one line", "line 1: max", "then an empty line", "then the full answer",
  "let's check the character count", "let's make a short line 1", "1,2,3,4,5", "prompt asks:",
  "constraints:", "let's count", "count characters", "count: ", "let's check the length",
  "characters, spaces included", "wait, let's count", "analyze user input:", "identify key requirements:",
  "we need to produce answer", "we need first line", "so first line max", "need <=", "too long.",
  "the user is asking", "let me think about", "the instruction says:", "format considerations:",
  "that's a good structure.", "that's pretty good. should i use", "here's a thinking process", "chars)",
  "characters)", "full stop at the end", "no period at the end",
];

function sanitize(text) {
  if (!text) return "";
  let s = String(text).replace(/<think>[\s\S]*?<\/think>/g, "").trim();
  const cut = s.indexOf("<think>");
  if (cut >= 0) s = s.slice(0, cut).trim();
  for (const marker of ["Then the full answer:\n", "Then the full answer:", "Let me draft:", "Let's just write:"]) {
    const at = s.lastIndexOf(marker);
    if (at >= 0) s = s.slice(at + marker.length).trim();
  }
  const paras = s.split(/\n\s*\n/).map((p) => p.trim()).filter(Boolean);
  const kept = paras.filter((p) => {
    const low = p.toLowerCase();
    return !KILL_PHRASES.some((k) => low.includes(k));
  });
  s = kept.join("\n\n");
  s = s.replace(LEAK_RE, "").trim();
  return s;
}

function plain(s) {
  return String(s || "").replace(/\*\*|__|`/g, "").replace(/^\s*(#+|[-*>])\s+/, "").trim();
}

/** A table's divider row — never something to read aloud as a summary. */
const TABLE_RULE_RE = /^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$/;

/** One line of prose: no emphasis, no pipes, no citation markers. */
function plainLine(s) {
  let t = plain(s);
  if (t.includes("|")) {
    t = t
      .replace(/^\|/, "")
      .replace(/\|$/, "")
      .split("|")
      .map((c) => c.trim())
      .filter(Boolean)
      .join(" · ");
  }
  return t.replace(/\[(\d+(?:\s*[,–-]\s*\d+)*)\]/g, "").replace(/\s{2,}/g, " ").trim();
}

function cleanLine(t) {
  const lines = String(t || "").trim().split("\n").map((l) => l.trim()).filter(Boolean);
  const pick = lines.find((l) => !TABLE_RULE_RE.test(l) && plainLine(l).length > 0) || "";
  return plainLine(pick).replace(/^["']|["']$/g, "").replace(/\u2026/g, "").replace(/\.\.\./g, "").trim();
}

function selfEssence(answer) {
  const paras = String(answer || "").trim().split("\n").map((p) => p.trim()).filter(Boolean);
  const target = paras.find((p) => !TABLE_RULE_RE.test(p)) || "";
  return plainLine(target).split(/(?<=[.!?])\s/)[0].trim();
}

function sanitizeMessages(messages) {
  const out = [];
  for (const m of messages || []) {
    let role = String(m && m.role ? m.role : "user").trim().toLowerCase();
    if (!["system", "user", "assistant"].includes(role)) role = "user";
    const content = String((m && m.content) || "").trim();
    if (!content) continue;
    if (out.length && out[out.length - 1].role === role && role !== "system") {
      out[out.length - 1].content += "\n\n" + content;
    } else {
      out.push({ role, content });
    }
  }
  return out;
}

function parseJsonLoose(text) {
  const cleaned = String(text || "").replace(/```(?:json)?/g, "");
  for (let i = 0; i < cleaned.length; i++) {
    if (cleaned[i] !== "{") continue;
    let depth = 0;
    for (let j = i; j < cleaned.length; j++) {
      if (cleaned[j] === "{") depth++;
      else if (cleaned[j] === "}") {
        depth--;
        if (depth === 0) {
          try {
            const obj = JSON.parse(cleaned.slice(i, j + 1));
            if (obj && typeof obj === "object" && ("summaries" in obj || "chains" in obj || "create" in obj || "update" in obj)) return obj;
          } catch (_) {}
          break;
        }
      }
    }
  }
  throw new Error("no json");
}

// ---------- providers ----------
let PROVIDERS = null;
function providers(env) {
  if (PROVIDERS) return PROVIDERS;
  try {
    PROVIDERS = JSON.parse(env.PROVIDERS_JSON || "[]");
  } catch (_) {
    PROVIDERS = [];
  }
  return PROVIDERS;
}

const turn = {};
function rowsFor(env, via) {
  const want = String(via || "NVIDIA").toLowerCase();
  const all = providers(env).filter((p) => {
    if (!p.key) return false;
    if (p.search || p.speech || p.imagine || p.phone) return false;
    return /chat\/completions|messages/.test(p.url || "");
  });
  let hit = all.filter((p) => String(p.name || "").toLowerCase() === want);
  if (!hit.length) hit = all.filter((p) => /nvidia/i.test(p.url || ""));
  return hit;
}

function nextRow(env, via) {
  const rs = rowsFor(env, via);
  if (!rs.length) return null;
  const k = String(via || "").toLowerCase();
  turn[k] = ((turn[k] ?? -1) + 1) % rs.length;
  return rs[turn[k]];
}

const VIA = Object.fromEntries(ROSTER.map((m) => [m.id, m.via || "NVIDIA"]));
const SYSTEM_OF = Object.fromEntries(ROSTER.map((m) => [m.id, m.system || ""]));

async function callModel(env, model, messages, maxTokens, timeoutMs = 150000) {
  const via = VIA[model] || "NVIDIA";
  const clean = sanitizeMessages(messages);
  let last = "no reply";
  for (let attempt = 0; attempt < RETRIES; attempt++) {
    const row = nextRow(env, via);
    if (!row) throw new Error("no key for " + via);
    try {
      const r = await fetch(row.url, {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: "Bearer " + String(row.key).trim() },
        body: JSON.stringify({
          model,
          messages: clean,
          max_tokens: maxTokens + THINKING_TOKENS,
          temperature: TEMPERATURE,
          chat_template_kwargs: { enable_thinking: true, thinking: true },
        }),
        signal: AbortSignal.timeout(timeoutMs),
      });
      if (!r.ok) {
        last = "HTTP " + r.status;
        await r.text();
        continue;
      }
      const j = await r.json();
      const text = sanitize((((j.choices || [])[0] || {}).message || {}).content || "");
      if (text) return text;
      last = "empty reply";
    } catch (e) {
      last = String((e && e.message) || e).slice(0, 90);
      // A timed-out call is not worth a second full deadline: fail fast so the
      // rest of the job and the consensus are not held hostage.
      if (/timed out|abort/i.test(last)) break;
    }
  }
  throw new Error(last);
}

async function webSearch(env, query, mode) {
  const searcher = providers(env).find((p) => p.search && p.key);
  if (!searcher || !SEARCH[mode]) return [];
  const [depth, n] = SEARCH[mode];
  const chars = SOURCE_CHARS[mode] || 1200;
  try {
    const r = await fetch(searcher.url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ api_key: String(searcher.key).trim(), query, search_depth: depth, max_results: n }),
      signal: AbortSignal.timeout(40000),
    });
    const j = await r.json();
    return (j.results || [])
      .filter((x) => x && x.url)
      .slice(0, n)
      .map((x) => ({ title: x.title || "", url: x.url, content: String(x.content || "").slice(0, chars) }));
  } catch (_) {
    return [];
  }
}

function sourcesBlock(sources) {
  if (!sources || !sources.length) return "";
  return "Web sources:\n\n" + sources.map((s, i) => `[${i + 1}] ${s.title} — ${s.url}\n${s.content}`).join("\n\n");
}

// ---------- consensus ----------
async function runConsensus(env, prompt, answers) {
  const ids = Object.keys(answers);
  if (!ids.length) return null;
  const tags = {};
  ids.forEach((mid, i) => (tags["R" + (i + 1)] = mid));
  const body = ids.map((mid, i) => `R${i + 1}:\n${String(answers[mid]).slice(0, AGENT_CHARS)}`).join("\n\n");
  const msgs = [
    { role: "system", content: AGENT_PROMPT + "\n\n" + AGENT_FORMAT },
    { role: "user", content: `User's prompt:\n${prompt}\n\nResponse messages:\n\n${body}` },
  ];
  let agent = null;
  let out = null;
  for (const a of AGENT_CHAIN) {
    try {
      const text = await callModel(env, a, msgs, AGENT_TOKENS, AGENT_TIMEOUT);
      const parsed = parseJsonLoose(text);
      if (parsed && parsed.summaries) {
        agent = a;
        out = parsed;
        break;
      }
    } catch (_) {
      /* try the next judge */
    }
  }
  if (!out) return null;
  const summaries = {};
  for (const [t, v] of Object.entries(out.summaries || {})) {
    if (tags[t] && String(v).trim()) summaries[tags[t]] = plain(v);
  }
  if (!Object.keys(summaries).length) return null;
  let groups = (out.groups || []).map((g) => (g || []).map((t) => tags[t]).filter(Boolean)).filter((g) => g.length);
  const seen = new Set(groups.flat());
  for (const mid of Object.keys(summaries)) if (!seen.has(mid)) groups.push([mid]);
  groups.sort((a, b) => b.length - a.length);
  const win = groups[0] || [];
  const consensus = plain(out.consensus_summary || (win.length ? summaries[win[0]] : ""));
  return {
    agent,
    need: out.need || "",
    essences: summaries,
    lines: { ...summaries },
    chains: {},
    consensus_chain: 0,
    groups,
    summary: consensus,
    score: `${win.length}/${ids.length}`,
    dissent: groups.slice(1).map((g) => summaries[g[0]]).filter(Boolean),
    tie_basis: "",
  };
}

// ---------- jobs ----------
function newJob(body, priorSess) {
  const models = (body.models || []).filter((m) => LABEL[m]);
  const chosen = models.length ? models : [ROSTER[0].id];
  const priorThreads = {};
  for (const [mid, r] of Object.entries((priorSess && priorSess.results) || {})) {
    if (r.messages && r.messages.length) priorThreads[mid] = r.messages;
    else if (r.text) priorThreads[mid] = [
      { role: "user", content: priorSess.prompt || "" },
      { role: "assistant", content: r.text },
    ];
  }
  const prompt = String(body.prompt || "").trim();
  const job = {
    id: priorSess ? priorSess.id : crypto.randomUUID().replace(/-/g, "").slice(0, 12),
    prompt,
    mode: body.mode === "standard" ? "chat" : body.mode || "chat",
    created: Date.now() / 1000,
    models: chosen,
    status: "running",
    stage: "queued",
    sources: [],
    results: Object.fromEntries(
      chosen.map((m) => [
        m,
        {
          status: "pending",
          text: "",
          essence: "",
          line: "",
          messages: sanitizeMessages([...(priorThreads[m] || []), { role: "user", content: prompt }]),
        },
      ]),
    ),
    consensus: { summary: "", score: "", dissent: [] },
    save: body.autosave !== false,
    incognito: body.incognito === true,
    attachments: (body.attachments || []).slice(0, 12),
  };
  return { job, priorThreads };
}

async function runJob(env, job, priorThreads, onUpdate) {
  const prompt = job.prompt;
  const mode = job.mode;
  if (SEARCH[mode]) {
    job.stage = "searching";
    onUpdate();
    job.sources = await webSearch(env, prompt, mode);
  }
  job.stage = "answering";
  onUpdate();
  const system = DEPTH[mode] || DEPTH.chat;
  const src = sourcesBlock(job.sources);
  // An attachment the composer was given is text the models should read, not a name.
  const attached = await attachmentText(env, job.attachments);
  const asked = prompt + (attached ? "\n\n" + attached : "");

  await Promise.all(
    job.models.map(async (mid) => {
      const prior = job.results[mid];
      // A reconnect resumes: what already answered is kept, not asked again.
      if (prior && prior.status === "done" && prior.text) return;
      const t0 = Date.now();
      const historyMsgs = priorThreads[mid] || [];
      const msgs = [
        { role: "system", content: (SYSTEM_OF[mid] ? SYSTEM_OF[mid] + "\n\n" : "") + system + (src ? "\n\n" + src : "") },
        ...historyMsgs,
        { role: "user", content: asked },
      ];
      try {
        const text = await callModel(env, mid, msgs, MAX_TOKENS[mode] || 1200, DEADLINE[mode] || 100000);
        job.results[mid].status = "done";
        job.results[mid].text = text;
        job.results[mid].messages = sanitizeMessages([
          ...historyMsgs,
          { role: "user", content: prompt },
          { role: "assistant", content: text },
        ]);
        job.results[mid].ms = Date.now() - t0;
        delete job.results[mid].error;
      } catch (e) {
        job.results[mid].status = "error";
        job.results[mid].error = String((e && e.message) || e).slice(0, 200);
        job.results[mid].ms = Date.now() - t0;
      }
      onUpdate();
    }),
  );

  if (!job.consensus_done) {
    job.stage = "consensus";
    onUpdate();
    const answers = Object.fromEntries(
      Object.entries(job.results)
        .filter(([, r]) => r.status === "done" && r.text)
        .map(([m, r]) => [m, r.text]),
    );
    const cons = Object.keys(answers).length ? await runConsensus(env, prompt, answers) : null;
    if (cons) {
      for (const [mid, e] of Object.entries(cons.essences)) if (job.results[mid]) job.results[mid].essence = e;
      for (const [mid, e] of Object.entries(cons.lines || {})) if (job.results[mid]) job.results[mid].line = e;
      cons.line = cons.summary || "";
      job.consensus = cons;
    } else {
      job.consensus = { summary: "", score: "", dissent: [] };
    }
    job.consensus_done = true;
  }
  if ((mode === "research" || mode === "deep") && !job.incognito && !job.reports_done) {
    await saveReports(env, job);
    job.reports_done = true;
  }
  job.stage = "done";
  job.status = "done";
  onUpdate();
  if (job.save && !job.incognito) {
    await saveSession(env, job);
    await enqueueSmartGen(env, job);
  }
}

async function saveReports(env, job) {
  const kind = job.mode === "deep" ? "Deep Research" : "Research";
  const words = String(job.prompt || "").replace(/[^\w\s-]/g, " ").split(/\s+/).filter(Boolean).slice(0, 8).join(" ") || kind;
  for (const [mid, r] of Object.entries(job.results || {})) {
    if (r.status !== "done" || !r.text) continue;
    try {
      const listed = (job.sources || []).map((s, i) => `${i + 1}. [${s.title || s.url}](${s.url})`).join("\n");
      const text = r.text.trim() + (listed ? "\n\n## Sources\n\n" + listed : "") + "\n";
      r.file = await saveFile(env, "generated", `${kind} - ${words} - ${LABEL[mid] || mid}.md`, new TextEncoder().encode(text), LABEL[mid] || mid);
    } catch (_) {}
  }
}

async function saveSession(env, job) {
  try {
    const hist = await loadHistory(env);
    const entry = Object.fromEntries(
      ["id", "prompt", "mode", "created", "models", "results", "consensus", "sources"].map((k) => [k, job[k]]),
    );
    // KV caps one value at 25 MiB, so the list is bounded by stored bytes, newest
    // first. 12 MiB leaves room for the JSON wrapper and stays well under the cap.
    const enc = new TextEncoder();
    const bytes = (s) => enc.encode(JSON.stringify(s)).length;
    const list = [];
    let size = 2;
    for (const s of [entry, ...hist.filter((x) => x.id !== job.id)].slice(0, HISTORY_KEPT)) {
      const n = bytes(s) + 1;
      if (n > HISTORY_BYTES) {
        // One session this large keeps what was asked and answered, without its threads.
        const slim = {
          ...s,
          results: Object.fromEntries(Object.entries(s.results || {}).map(([m, r]) => [m, { ...r, messages: [] }])),
        };
        const sn = bytes(slim) + 1;
        if (sn <= HISTORY_BYTES && size + sn <= HISTORY_BYTES) {
          list.push(slim);
          size += sn;
        }
        continue;
      }
      if (size + n > HISTORY_BYTES && list.length) break;
      list.push(s);
      size += n;
    }
    await env.STATE.put("history", JSON.stringify(list));
  } catch (_) {
    // History is best-effort: a failed write must never turn a finished job into an error.
  }
}

async function loadHistory(env) {
  try {
    const raw = await env.STATE.get("history");
    const arr = raw ? JSON.parse(raw) : [];
    return Array.isArray(arr) ? arr : [];
  } catch (_) {
    return [];
  }
}

// ---------- replies ----------
async function makeReply(env, body) {
  const mid = body.model;
  const raw = sanitizeMessages(body.messages || []);
  const msgs = [
    { role: "system", content: (SYSTEM_OF[mid] ? SYSTEM_OF[mid] + "\n\n" : "") + (DEPTH[body.mode === "standard" ? "chat" : body.mode || "chat"] || DEPTH.chat) },
    ...raw.map((m) => ({ ...m })),
  ];
  const text = (await callModel(env, mid, msgs, REPLY_TOKENS, 150000)).trim();
  const asked = [...raw].reverse().find((m) => m.role === "user");
  let line = "";
  try {
    const c = text ? await runConsensus(env, (asked && asked.content) || "", { [mid]: text }) : null;
    line = (c && c.lines && c.lines[mid]) || "";
  } catch (_) {}
  if (!line) line = selfEssence(text);
  const updated = sanitizeMessages([...raw, { role: "assistant", content: text }]);
  return { ok: true, text, essence: line, line, messages: updated };
}

// ---------- files: a Worker has no disk, so the library lives in KV ----------
// One key per file ("file:<source>/<name>") with its size, time, kind and model as KV
// metadata; listing is a prefix scan, so there is no index to keep in step.
const FILE_SOURCES = ["uploaded", "generated", "downloaded"];
const FILE_TEXT_EXT = new Set([
  ".txt", ".md", ".markdown", ".csv", ".json", ".xml", ".yaml", ".yml", ".html", ".htm", ".py", ".dart", ".js", ".ts",
  ".css", ".sql", ".log", ".ini", ".toml", ".sh", ".bat", ".ps1", ".c", ".cpp", ".h", ".java", ".go", ".rs",
]);
const FILE_KINDS = {
  image: [".png", ".jpg", ".jpeg", ".gif", ".webp", ".bmp", ".svg"],
  audio: [".mp3", ".wav", ".ogg", ".m4a", ".flac", ".aac"],
  video: [".mp4", ".webm", ".mov", ".mkv"],
  pdf: [".pdf"],
};
const MIME = {
  ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".gif": "image/gif", ".webp": "image/webp",
  ".bmp": "image/bmp", ".svg": "image/svg+xml", ".mp3": "audio/mpeg", ".wav": "audio/wav", ".ogg": "audio/ogg",
  ".m4a": "audio/mp4", ".flac": "audio/flac", ".aac": "audio/aac", ".mp4": "video/mp4", ".webm": "video/webm",
  ".mov": "video/quicktime", ".mkv": "video/x-matroska", ".pdf": "application/pdf", ".md": "text/markdown; charset=utf-8",
  ".markdown": "text/markdown; charset=utf-8", ".txt": "text/plain; charset=utf-8", ".json": "application/json; charset=utf-8",
  ".csv": "text/csv; charset=utf-8", ".html": "text/html; charset=utf-8", ".htm": "text/html; charset=utf-8",
  ".xml": "application/xml; charset=utf-8", ".yaml": "text/yaml; charset=utf-8", ".yml": "text/yaml; charset=utf-8",
  ".py": "text/plain; charset=utf-8", ".dart": "text/plain; charset=utf-8", ".js": "text/plain; charset=utf-8",
  ".ts": "text/plain; charset=utf-8", ".css": "text/plain; charset=utf-8", ".sql": "text/plain; charset=utf-8",
  ".log": "text/plain; charset=utf-8", ".ini": "text/plain; charset=utf-8", ".toml": "text/plain; charset=utf-8",
  ".sh": "text/plain; charset=utf-8",
};

function safeName(name) {
  const base = String(name || "").replace(/\\/g, "/").split("/").pop().trim() || "file";
  return base.replace(/[<>:"/\\|?*\x00-\x1f]/g, "_").slice(0, 120) || "file";
}
function extOf(name) {
  const s = String(name || "");
  const i = s.lastIndexOf(".");
  return i > 0 ? s.slice(i).toLowerCase() : "";
}
function fileKind(name) {
  const e = extOf(name);
  for (const [k, list] of Object.entries(FILE_KINDS)) if (list.includes(e)) return k;
  return FILE_TEXT_EXT.has(e) ? "text" : "file";
}
const mimeFor = (name) => MIME[extOf(name)] || "application/octet-stream";

function b64decode(text) {
  const bin = atob(String(text || "").replace(/\s+/g, ""));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}
function b64encode(bytes) {
  const CH = 0x8000;
  let s = "";
  for (let i = 0; i < bytes.length; i += CH) s += String.fromCharCode.apply(null, bytes.subarray(i, i + CH));
  return btoa(s);
}

async function uniqueName(env, source, name) {
  const clean = safeName(name);
  const dot = clean.lastIndexOf(".");
  const base = dot > 0 ? clean.slice(0, dot) : clean;
  const ext = dot > 0 ? clean.slice(dot) : "";
  let candidate = clean;
  for (let i = 2; i < 100; i++) {
    // list() is metadata-only, so checking a name never downloads the file.
    const found = await env.STATE.list({ prefix: "file:" + source + "/" + candidate, limit: 1 }).catch(() => null);
    if (!found || !(found.keys || []).some((k) => k.name === "file:" + source + "/" + candidate)) return candidate;
    candidate = `${base} (${i})${ext}`;
  }
  return `${base} (${Date.now().toString(36)})${ext}`;
}

async function putFile(env, source, name, bytes, model = "") {
  const clean = safeName(name);
  const size = bytes.byteLength ?? bytes.length ?? 0;
  // KV takes an ArrayBuffer, not a view.
  const value = bytes instanceof Uint8Array ? bytes.slice().buffer : bytes;
  await env.STATE.put("file:" + source + "/" + clean, value, {
    metadata: { size, modified: Date.now() / 1000, kind: fileKind(clean), model: String(model || "") },
  });
  return clean;
}

async function saveFile(env, source, name, bytes, model = "") {
  return putFile(env, source, await uniqueName(env, source, name), bytes, model);
}

async function listFiles(env) {
  const out = { uploaded: [], generated: [], downloaded: [] };
  let cursor;
  do {
    const page = await env.STATE.list({ prefix: "file:", cursor });
    for (const k of page.keys || []) {
      const rest = k.name.slice(5);
      const at = rest.indexOf("/");
      if (at < 0) continue;
      const source = rest.slice(0, at);
      if (!out[source]) continue;
      const name = rest.slice(at + 1);
      const md = k.metadata || {};
      out[source].push({
        name,
        source,
        size: md.size || 0,
        modified: md.modified || 0,
        kind: md.kind || fileKind(name),
        url: "/files/" + source + "/" + encodeURIComponent(name),
        model: md.model || "",
      });
    }
    cursor = page.list_complete ? null : page.cursor;
  } while (cursor);
  for (const s of FILE_SOURCES) out[s].sort((a, b) => b.modified - a.modified);
  return out;
}

async function fileBytes(env, source, name) {
  if (!FILE_SOURCES.includes(source)) return null;
  try {
    return await env.STATE.get("file:" + source + "/" + safeName(name), "arrayBuffer");
  } catch (_) {
    return null;
  }
}

async function serveFile(env, source, name, request) {
  const buf = await fileBytes(env, source, name);
  if (!buf) return new Response("", { status: 404 });
  const clean = safeName(name);
  const size = buf.byteLength;
  const headers = {
    "Content-Type": mimeFor(clean),
    "Cache-Control": "private, max-age=3600",
    "Accept-Ranges": "bytes",
  };
  const m = /^bytes=(\d*)-(\d*)$/.exec(String(request.headers.get("Range") || "").trim());
  if (m && (m[1] || m[2])) {
    let start, end;
    if (!m[1]) {
      start = Math.max(0, size - Number(m[2]));
      end = size - 1;
    } else {
      start = Number(m[1]);
      end = m[2] ? Math.min(Number(m[2]), size - 1) : size - 1;
    }
    if (!(start >= 0) || start > end || start >= size) {
      return new Response("", { status: 416, headers: { "Content-Range": `bytes */${size}` } });
    }
    headers["Content-Range"] = `bytes ${start}-${end}/${size}`;
    headers["Content-Length"] = String(end - start + 1);
    return new Response(buf.slice(start, end + 1), { status: 206, headers });
  }
  headers["Content-Length"] = String(size);
  return new Response(buf, { headers });
}

// The text of attachments for the models, same rule as the Python server: text files
// are quoted, anything else is named.
async function attachmentText(env, names) {
  const parts = [];
  for (const raw of (names || []).slice(0, 12)) {
    const ref = String(raw || "");
    const at = ref.indexOf("/");
    const source = at >= 0 ? ref.slice(0, at) : "uploaded";
    const name = at >= 0 ? ref.slice(at + 1) : ref;
    let decoded = name;
    try {
      decoded = decodeURIComponent(name);
    } catch (_) {}
    const buf = await fileBytes(env, source, decoded);
    if (!buf) continue;
    if (fileKind(decoded) === "text") {
      parts.push(`--- ${decoded} ---\n${new TextDecoder().decode(buf).slice(0, 6000)}`);
      continue;
    }
    parts.push(`--- ${decoded} --- (attached; its contents are not text)`);
  }
  return parts.length ? "Attached files:\n\n" + parts.join("\n\n") : "";
}

// ---------- imagine: pictures from words ----------
const IMAGINE_KEY = "imagine";
const IMAGINE_ITEMS = 60;
const IMAGINE_ORDER = ["Cloudflare", "NVIDIA", "fal"];
const CF_SIZE = { "9:16": [1152, 2048], "16:9": [2048, 1152], "1:1": [2048, 2048], "3:4": [1536, 2048], "4:3": [2048, 1536] };
const NV_SIZE = { "9:16": [768, 1344], "16:9": [1344, 768], "1:1": [1024, 1024], "3:4": [896, 1152], "4:3": [1152, 896] };
const IMAGINE_LABELS = {
  "@cf/black-forest-labs/flux-2-klein-4b": "FLUX.2 Klein 4B",
  "@cf/black-forest-labs/flux-2-klein-9b": "FLUX.2 Klein 9B",
  "@cf/black-forest-labs/flux-2-dev": "FLUX.2 Dev",
  "@cf/black-forest-labs/flux-1-schnell": "FLUX.1 Schnell",
  "black-forest-labs/flux.1-dev": "FLUX.1 Dev",
  "xai/grok-imagine-image/v2.0/text-to-image": "FLUX / Studio 2K",
};
const IMAGINE_MODEL = {
  Cloudflare: "@cf/black-forest-labs/flux-2-klein-4b",
  NVIDIA: "black-forest-labs/flux.1-dev",
  fal: "xai/grok-imagine-image/v2.0/text-to-image",
};

function imagineLabel(model) {
  const s = String(model || "");
  const at = s.indexOf(":");
  const bare = at >= 0 && IMAGINE_ORDER.includes(s.slice(0, at)) ? s.slice(at + 1) : s;
  return IMAGINE_LABELS[bare] || bare.split("/").pop() || bare || "Picture";
}

function imagineRow(env, provider) {
  const want = String(provider || "").toLowerCase();
  return providers(env).find((p) => p.imagine && p.key && String(p.name || "").toLowerCase() === want) || null;
}

function imagineModels(env) {
  const out = [];
  for (const p of IMAGINE_ORDER) {
    const row = imagineRow(env, p);
    if (!row) continue;
    let ids;
    if (p === "Cloudflare") {
      const raw = String(row.extra_model_ids || row.models || IMAGINE_MODEL.Cloudflare);
      ids = raw.split(",").map((s) => s.trim()).filter(Boolean);
    } else {
      ids = [IMAGINE_MODEL[p]];
    }
    for (const id of ids) out.push({ id: p + ":" + id, label: imagineLabel(id), provider: p });
  }
  return out;
}

async function loadImagine(env) {
  let items = [];
  try {
    const raw = await env.STATE.get(IMAGINE_KEY);
    items = raw ? JSON.parse(raw) : [];
  } catch (_) {
    items = [];
  }
  if (!Array.isArray(items)) items = [];
  // A generation whose request died must not spin "making" forever.
  let changed = false;
  const now = Date.now() / 1000;
  for (const it of items) {
    if (it && it.status === "making" && now - (it.created || 0) > 300) {
      it.status = "failed";
      it.error = "timed out";
      changed = true;
    }
  }
  if (changed) await env.STATE.put(IMAGINE_KEY, JSON.stringify(items)).catch(() => {});
  return items;
}

async function saveImagine(env, items) {
  const capped = items.slice(0, IMAGINE_ITEMS);
  await env.STATE.put(IMAGINE_KEY, JSON.stringify(capped));
  return capped;
}

async function pictureReferences(env, refs) {
  const out = [];
  for (const raw of (refs || []).slice(0, 4)) {
    const ref = String(raw || "");
    const at = ref.indexOf("/");
    const source = at >= 0 ? ref.slice(0, at) : "uploaded";
    let name = at >= 0 ? ref.slice(at + 1) : ref;
    try {
      name = decodeURIComponent(name);
    } catch (_) {}
    const buf = await fileBytes(env, source, name);
    // The provider wants small reference pictures; anything large is left out
    // rather than failing the whole generation.
    if (!buf || buf.byteLength > 1500000) continue;
    out.push(b64encode(new Uint8Array(buf)));
  }
  return out;
}

async function cfPicture(env, row, item, model, aspect) {
  const [w, h] = CF_SIZE[aspect] || CF_SIZE["9:16"];
  const references = await pictureReferences(env, item.references);
  const init = {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: "Key " + String(row.key).trim() },
    body: JSON.stringify({ model, prompt: item.text, width: w, height: h, seed: Math.floor(Math.random() * 2 ** 31), references }),
    signal: AbortSignal.timeout(180000),
  };
  // Cloudflare refuses a Worker fetching another Worker on the same workers.dev zone
  // (error 1042), so the picture proxy is called over a service binding when present.
  const r = env.IMAGINE ? await env.IMAGINE.fetch("https://imagine/", init) : await fetch(row.url, init);
  if (!r.ok) throw new Error(r.status + " " + (await r.text()).slice(0, 120));
  const type = r.headers.get("Content-Type") || "";
  const bytes = new Uint8Array(await r.arrayBuffer());
  if (!bytes.length) throw new Error("empty picture");
  return { bytes, ext: type.includes("jpeg") ? ".jpg" : ".png", width: w, height: h, remote: "" };
}

async function nvPicture(env, row, item, model, aspect) {
  const [w, h] = NV_SIZE[aspect] || NV_SIZE["9:16"];
  const r = await fetch("https://ai.api.nvidia.com/v1/genai/" + model, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Accept: "application/json",
      Authorization: "Bearer " + String(row.key).trim(),
    },
    body: JSON.stringify({
      prompt: item.text,
      mode: "base",
      cfg_scale: 3.5,
      width: w,
      height: h,
      seed: Math.floor(Math.random() * 2 ** 31),
      steps: 50,
    }),
    signal: AbortSignal.timeout(180000),
  });
  if (!r.ok) throw new Error(r.status + " " + (await r.text()).slice(0, 120));
  const j = await r.json();
  const art = (j.artifacts || [{}])[0];
  if (art.finishReason && art.finishReason !== "SUCCESS") throw new Error(String(art.finishReason));
  if (!art.base64) throw new Error("no picture");
  return { bytes: b64decode(art.base64), ext: ".jpg", width: w, height: h, remote: "" };
}

async function falPictures(env, row, item, model, aspect, n) {
  const key = String(row.key).trim();
  const call = async (method, url, body) => {
    const r = await fetch(url, {
      method,
      headers: { Authorization: "Key " + key, "Content-Type": "application/json", Accept: "application/json" },
      body: body === undefined ? undefined : JSON.stringify(body),
      signal: AbortSignal.timeout(60000),
    });
    if (!r.ok) throw new Error("HTTP " + r.status + " " + (await r.text()).slice(0, 120));
    return r.json();
  };
  const job = await call("POST", "https://queue.fal.run/" + model, {
    prompt: item.text,
    num_images: n,
    resolution: "2k",
    quality: "medium",
    aspect_ratio: aspect,
    output_format: "png",
  });
  const statusUrl = job.status_url || `https://queue.fal.run/${model}/requests/${job.request_id}/status`;
  const resultUrl = job.response_url || `https://queue.fal.run/${model}/requests/${job.request_id}`;
  const giveUp = Date.now() + 150000;
  for (;;) {
    await new Promise((res) => setTimeout(res, 2000));
    const st = await call("GET", statusUrl);
    if (st.status === "COMPLETED") break;
    if (st.status === "FAILED" || st.status === "ERROR" || Date.now() > giveUp) throw new Error(st.status || "timeout");
  }
  const out = await call("GET", resultUrl);
  const got = [];
  for (const im of out.images || []) {
    if (!im || !im.url) continue;
    try {
      const r = await fetch(im.url, { signal: AbortSignal.timeout(120000) });
      if (!r.ok) continue;
      got.push({
        bytes: new Uint8Array(await r.arrayBuffer()),
        ext: extOf(String(im.url).split("?")[0]) || ".png",
        width: im.width || 0,
        height: im.height || 0,
        remote: im.url,
      });
    } catch (_) {}
  }
  return got;
}

async function runImagine(env, item) {
  const wanted = String(item.model || "");
  const order = wanted ? [wanted] : [];
  for (const p of IMAGINE_ORDER) if (!wanted.startsWith(p + ":")) order.push(p + ":");
  const n = Math.max(1, Math.min(Number(item.count) || 4, 8));
  const aspect = item.aspect || "9:16";
  let last = "";
  for (const choice of order) {
    const at = choice.indexOf(":");
    const provider = at >= 0 ? choice.slice(0, at) : choice;
    const model = at >= 0 ? choice.slice(at + 1) : "";
    const row = imagineRow(env, provider);
    if (!row) continue;
    try {
      let found = [];
      if (provider === "Cloudflare") {
        const id = model || IMAGINE_MODEL.Cloudflare;
        const settled = await Promise.allSettled(Array.from({ length: n }, () => cfPicture(env, row, item, id, aspect)));
        found = settled.filter((r) => r.status === "fulfilled").map((r) => r.value);
        if (found.length) item.model = "Cloudflare:" + id;
      } else if (provider === "NVIDIA") {
        const id = model || IMAGINE_MODEL.NVIDIA;
        const settled = await Promise.allSettled(Array.from({ length: n }, () => nvPicture(env, row, item, id, aspect)));
        found = settled.filter((r) => r.status === "fulfilled").map((r) => r.value);
        if (found.length) item.model = "NVIDIA:" + id;
      } else {
        const id = model || IMAGINE_MODEL.fal;
        found = await falPictures(env, row, item, id, aspect, n);
        if (found.length) item.model = "fal:" + id;
      }
      if (found.length) return found;
      last = provider + ": no picture";
    } catch (e) {
      last = provider + ": " + String((e && e.message) || e).slice(0, 120);
    }
  }
  throw new Error(last || "no provider");
}

// ---------- Smart Gen: cards the conversation already contains ----------
const SMARTGEN_KEY = "smartgen";
const SMARTGEN_QUEUE = "sg:queue";
const SMARTGEN_KEPT = 100;
const SMARTGEN_PROMPT = `Smart Gen holds projects, tasks, reminders, memories, and artifacts.
Creates the item when the conversation already contains it, unless that item exists for the same project, type, and model. A timed reminder also lands on the calendar.
When ongoing conversation modifies facts/dates of an existing task or project, Smart Gen automatically updates existing records rather than duplicating.
Artifacts, reminders, tasks, projects, and memories can be bidirectionally attached and embedded in any combination.`;
const SMARTGEN_FORMAT = `Reply with JSON only, in this shape, so the app can file it:
{"create": [{"type": "project | task | reminder | memory | artifact", "title": "...", "content": "...", "due": "date and time, or empty", "project": "..."}],
 "update": [{"id": "an existing item's id", "title": "...", "content": "...", "due": "..."}]}
The existing items are listed with their ids. Empty lists when the conversation contains no item.`;

async function loadSmartGen(env) {
  try {
    const raw = await env.STATE.get(SMARTGEN_KEY);
    const cards = raw ? JSON.parse(raw) : [];
    return Array.isArray(cards) ? cards : [];
  } catch (_) {
    return [];
  }
}

async function enqueueSmartGen(env, job) {
  try {
    const answers = {};
    for (const [m, r] of Object.entries(job.results || {})) {
      if (r.status === "done" && r.text) answers[m] = String(r.text).slice(0, AGENT_CHARS);
    }
    if (!Object.keys(answers).length) return;
    const raw = await env.STATE.get(SMARTGEN_QUEUE);
    const q = raw ? JSON.parse(raw) : [];
    q.push({ job: job.id, prompt: job.prompt, mode: job.mode, answers, created: Date.now() / 1000 });
    await env.STATE.put(SMARTGEN_QUEUE, JSON.stringify(q.slice(-20)));
  } catch (_) {}
}

async function runSmartGen(env, entry) {
  const cards = await loadSmartGen(env);
  const said = Object.entries(entry.answers || {})
    .map(([m, t]) => `${LABEL[m] || m}:\n${t}`)
    .join("\n\n");
  const have = cards
    .slice(0, SMARTGEN_KEPT)
    .map((c) => `- ${c.id}: ${c.type || "card"} | ${c.project || ""} | ${c.title || ""}`)
    .join("\n");
  const user = `Existing items:\n${have || "(none)"}\n\nUser's message:\n${entry.prompt || ""}\n\nResponses:\n\n${said}`;
  const msgs = [
    { role: "system", content: SMARTGEN_PROMPT + "\n\n" + SMARTGEN_FORMAT },
    { role: "user", content: user },
  ];
  for (const agent of AGENT_CHAIN) {
    try {
      const text = await callModel(env, agent, msgs, AGENT_TOKENS, AGENT_TIMEOUT);
      const out = parseJsonLoose(text);
      const stamp = Date.now().toString(36);
      let changed = false;
      (out.create || []).forEach((it, i) => {
        const title = String((it && it.title) || "").trim();
        if (!title) return;
        const type = String((it && it.type) || "task").trim().toLowerCase() || "task";
        // The app's board has fixed columns; every extracted type maps to one.
        const list = type === "reminder" ? "Reminders" : type === "project" ? "Projects" : "Medium";
        cards.unshift({
          id: `sg_${String(entry.job || "").slice(0, 8)}_${stamp}_${i}`,
          session_id: entry.job,
          type,
          list,
          title,
          content: String((it && it.content) || "").trim(),
          due: String((it && it.due) || "").trim(),
          project: String((it && it.project) || "").trim(),
          prompt: entry.prompt || "",
          mode: entry.mode || "chat",
          created: Date.now() / 1000,
          done: false,
        });
        changed = true;
      });
      for (const it of out.update || []) {
        const hit = cards.find((c) => c.id === (it && it.id));
        if (!hit) continue;
        for (const k of ["title", "content", "due"]) {
          if (String((it && it[k]) || "").trim()) hit[k] = String(it[k]).trim();
        }
        changed = true;
      }
      if (changed) await env.STATE.put(SMARTGEN_KEY, JSON.stringify(cards.slice(0, SMARTGEN_KEPT)));
      return;
    } catch (_) {
      // try the next judge
    }
  }
}

// ---------- helpers ----------
const json = (obj, code = 200) =>
  new Response(JSON.stringify(obj), {
    status: code,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
  });

const sseHeaders = {
  "Content-Type": "text/event-stream; charset=utf-8",
  "Cache-Control": "no-store",
  "X-Accel-Buffering": "no",
};

function sseFrom(streamFactory) {
  return new Response(new ReadableStream({ start: streamFactory }), { headers: sseHeaders });
}

const stripThreads = (o) => {
  const { priorThreads, ...rest } = o;
  return rest;
};
const stripBody = (o) => {
  const { body, ...rest } = o;
  return rest;
};

function edge(url) {
  const R2 = "https://pub-6263d41408f145baa5b058378744d787.r2.dev/";
  const MEDIA = "https://collider-media.ebridavid.workers.dev/";
  return typeof url === "string" && url.startsWith(R2) ? MEDIA + url.slice(R2.length) : url;
}

function themeList() {
  return (themesCache || []).map((t) => ({
    ...t,
    video: edge(t.video),
    poster: edge(t.poster),
    tracks: (t.tracks || []).map((s) => ({ ...s, url: edge(s.url) })),
  }));
}

function describeModels(env) {
  return {
    models: ROSTER,
    agent: CONSENSUS_AGENT,
    search: providers(env).some((p) => p.search && p.key),
    keys: providers(env).filter((p) => p.key && !p.search && !p.speech && !p.imagine && !p.phone).length,
  };
}

// ---------- the app-key gate (same behaviour as the local server) ----------
function gate(request, env, url) {
  const key = env.APP_KEY;
  if (!key) return null;
  if (url.searchParams.get("k") === key) return "ok";
  const cookie = request.headers.get("Cookie") || "";
  if (cookie.split(/;\s*/).includes("ck=" + key)) return "ok";
  return "denied";
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const path = url.pathname;

    const verdict = gate(request, env, url);
    const setCookie =
      verdict === "ok" && env.APP_KEY && url.searchParams.get("k") === env.APP_KEY
        ? { "Set-Cookie": `ck=${env.APP_KEY}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=31536000` }
        : {};

    if (verdict === "denied") {
      if (path.startsWith("/api/")) return json({ error: "key required" }, 403);
      return new Response("Collider: open this app with its link, which carries the key.", {
        status: 403,
        headers: { "Content-Type": "text/plain; charset=utf-8" },
      });
    }

    const withCookie = (res) => {
      if (!Object.keys(setCookie).length) return res;
      const out = new Response(res.body, res);
      out.headers.set("Set-Cookie", setCookie["Set-Cookie"]);
      return out;
    };

    // ---- API ----
    if (path === "/api/whoami") return json({ root: "cloudflare", port: 0 });
    if (path === "/api/phone") return json({ link: "", qr: "" });
    if (path === "/api/models") return json(describeModels(env));
    if (path === "/api/themes") return json(themeList());
    if (path === "/api/store") return json({ bypass: false });
    if (path === "/api/history") return json({ sessions: await loadHistory(env) });
    if (path === "/api/smartgen") {
      let cards = await loadSmartGen(env);
      // The app calls this right after a job, so one queued conversation is
      // extracted here; a Worker cannot work after the response is sent.
      let queue = [];
      try {
        const raw = await env.STATE.get(SMARTGEN_QUEUE);
        queue = raw ? JSON.parse(raw) : [];
      } catch (_) {
        queue = [];
      }
      if (Array.isArray(queue) && queue.length) {
        const entry = queue.shift();
        await env.STATE.put(SMARTGEN_QUEUE, JSON.stringify(queue)).catch(() => {});
        await runSmartGen(env, entry).catch(() => {});
        cards = await loadSmartGen(env);
      }
      return json({ cards });
    }
    if (path === "/api/jobs") return json([]);

    if (path.startsWith("/api/job/")) {
      const jid = path.split("/").pop();
      const raw = await env.STATE.get("job:" + jid);
      if (raw) {
        const job = JSON.parse(raw);
        // A stream that died leaves its job "running" until the 24 h TTL. Past any
        // deadline, say so, so the client stops polling and the job reads as closed.
        if (job.status === "running" && Date.now() / 1000 - (job.touched || job.created || 0) > STALE_SECONDS) {
          job.status = "error";
          job.stage = "done";
          job.error = "timed out";
          job.touched = Date.now() / 1000;
          await env.STATE.put("job:" + jid, JSON.stringify(job), { expirationTtl: 86400 }).catch(() => {});
        }
        return json(job);
      }
      const found = (await loadHistory(env)).find((s) => s.id === jid);
      return found ? json({ ...found, status: "done", stage: "done" }) : json({ error: "not found" }, 404);
    }

    if ((path === "/api/message" || path === "/api/ask") && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      let prior = null;
      const sid = String(body.session_id || "").trim();
      if (sid) {
        const raw = await env.STATE.get("job:" + sid);
        prior = raw ? JSON.parse(raw) : (await loadHistory(env)).find((s) => s.id === sid) || null;
      }
      const { job, priorThreads } = newJob(body, prior);
      await env.STATE.put("job:" + job.id, JSON.stringify({ ...job, priorThreads }), { expirationTtl: 86400 });
      return json(job);
    }

    if (path.startsWith("/api/stream/") && !path.startsWith("/api/stream/r/")) {
      const jid = path.split("/").pop();
      const raw = await env.STATE.get("job:" + jid);
      let job = raw ? JSON.parse(raw) : null;
      if (!job) {
        const found = (await loadHistory(env)).find((s) => s.id === jid);
        if (found) job = { ...found, status: "done", stage: "done" };
      }
      if (!job) {
        return sseFrom((c) => {
          c.enqueue(new TextEncoder().encode("event: gone\ndata: {}\n\n"));
          c.close();
        });
      }
      // The job runs inside this streaming request, which is what keeps the Worker
      // alive for it. Progress is written to KV, so a reconnect resumes where it stopped.
      return sseFrom((controller) => {
        const enc = new TextEncoder();
        let closed = false;
        const send = (t) => {
          if (closed) return;
          try {
            controller.enqueue(enc.encode(t));
          } catch (_) {
            closed = true;
          }
        };
        send(": open\n\n");
        (async () => {
          let last = "";
          const push = () => {
            const s = JSON.stringify(stripThreads(job));
            if (s === last) return;
            last = s;
            send("data: " + s + "\n\n");
          };
          const persist = async () => {
            try {
              job.touched = Date.now() / 1000;
              await env.STATE.put("job:" + job.id, JSON.stringify({ ...job, priorThreads: job.priorThreads || {} }), {
                expirationTtl: 86400,
              });
            } catch (_) {}
          };
          push();
          if (job.status === "done" || job.status === "error") {
            // Already finished: nothing to run, just hand back the result.
          } else {
            const hb = setInterval(() => send(": ping\n\n"), 5000);
            try {
              await runJob(env, job, job.priorThreads || {}, () => {
                push();
                persist();
              });
            } catch (e) {
              job.status = "error";
              job.stage = "done";
              job.error = String((e && e.message) || e).slice(0, 200);
            } finally {
              clearInterval(hb);
              await persist();
            }
          }
          push();
          send("event: end\ndata: {}\n\n");
          closed = true;
          try {
            controller.close();
          } catch (_) {}
        })();
      });
    }

    if (path === "/api/reply" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      try {
        return json(await makeReply(env, body));
      } catch (e) {
        return json({ ok: false, error: String((e && e.message) || e).slice(0, 200) }, 200);
      }
    }

    if (path === "/api/reply/start" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      const rid = crypto.randomUUID().replace(/-/g, "").slice(0, 12);
      const rec = { id: rid, status: "running", created: Date.now() / 1000, text: "", line: "", messages: [], body };
      await env.STATE.put("reply:" + rid, JSON.stringify(rec), { expirationTtl: 86400 });
      return json({ id: rid, status: "running", text: "", line: "", messages: [] });
    }

    if (path.startsWith("/api/stream/r/")) {
      const rid = path.split("/").pop();
      const raw = await env.STATE.get("reply:" + rid);
      if (!raw) {
        return sseFrom((c) => {
          c.enqueue(new TextEncoder().encode("event: gone\ndata: {}\n\n"));
          c.close();
        });
      }
      const rec = JSON.parse(raw);
      return sseFrom((controller) => {
        const enc = new TextEncoder();
        let closed = false;
        const send = (t) => {
          if (closed) return;
          try {
            controller.enqueue(enc.encode(t));
          } catch (_) {
            closed = true;
          }
        };
        send(": open\n\n");
        (async () => {
          let current = rec;
          if (rec.status !== "done" && rec.status !== "error") {
            const hb = setInterval(() => send(": ping\n\n"), 5000);
            try {
              const out = await makeReply(env, rec.body || {});
              current = { id: rid, status: "done", ...out };
            } catch (e) {
              current = { id: rid, status: "error", error: String((e && e.message) || e).slice(0, 200), text: "", line: "", messages: [] };
            } finally {
              clearInterval(hb);
            }
            try {
              await env.STATE.put("reply:" + rid, JSON.stringify(current), { expirationTtl: 86400 });
            } catch (_) {}
          }
          send("data: " + JSON.stringify(stripBody(current)) + "\n\n");
          send("event: end\ndata: {}\n\n");
          closed = true;
          try {
            controller.close();
          } catch (_) {}
        })();
      });
    }

    if (path.startsWith("/api/reply/") && request.method === "GET") {
      const raw = await env.STATE.get("reply:" + path.split("/").pop());
      return raw ? json(JSON.parse(raw)) : json({ error: "not found" }, 404);
    }

    if (path === "/api/transcribe" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      const speech = providers(env).find((p) => p.speech && p.key);
      if (!speech || !body.b64) return json({ text: "" });
      try {
        const bytes = Uint8Array.from(atob(body.b64), (ch) => ch.charCodeAt(0));
        const mime = String(body.mime || "audio/webm").split(";")[0];
        const ext = { "audio/webm": "webm", "audio/ogg": "ogg", "audio/mp4": "m4a", "audio/wav": "wav", "audio/mpeg": "mp3" }[mime] || "webm";
        const form = new FormData();
        form.append("model", String((speech.models && speech.models[0]) || "whisper-large-v3-turbo"));
        form.append("response_format", "json");
        form.append("file", new Blob([bytes], { type: mime }), "speech." + ext);
        const r = await fetch(speech.url, {
          method: "POST",
          headers: { Authorization: "Bearer " + String(speech.key).trim() },
          body: form,
          signal: AbortSignal.timeout(60000),
        });
        const j = await r.json();
        return json({ text: String(j.text || "").trim() });
      } catch (_) {
        return json({ text: "" });
      }
    }

    // ---- files: upload, generated notes, downloads, listing, serving ----
    if (path === "/api/files" && request.method === "GET") return json(await listFiles(env));

    if (path === "/api/files/thumb" && request.method === "GET") {
      const source = url.searchParams.get("source") || "";
      const name = safeName(url.searchParams.get("name") || "");
      if (!FILE_SOURCES.includes(source) || fileKind(name) !== "image") return new Response("", { status: 404 });
      const buf = await fileBytes(env, source, name);
      if (!buf) return new Response("", { status: 404 });
      return new Response(buf, { headers: { "Content-Type": mimeFor(name), "Cache-Control": "private, max-age=3600" } });
    }

    if (path === "/api/files/upload" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      try {
        const bytes = b64decode(body.b64 || "");
        if (!bytes.length) return json({ error: "empty" }, 400);
        const name = await saveFile(env, "uploaded", body.name || "file", bytes, "");
        return json({ name });
      } catch (e) {
        return json({ error: String((e && e.message) || e).slice(0, 120) }, 500);
      }
    }

    if (path === "/api/files/generated" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      try {
        const bytes = new TextEncoder().encode(String(body.text || ""));
        const name = await saveFile(env, "generated", body.name || "note.md", bytes, String(body.model || ""));
        return json({ name });
      } catch (e) {
        return json({ error: String((e && e.message) || e).slice(0, 120) }, 500);
      }
    }

    if (path === "/api/files/save" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      try {
        const bytes = b64decode(body.b64 || "");
        const wanted = safeName(body.name || "document.docx");
        const replace = safeName(body.replace || "");
        let name = "";
        if (replace && extOf(replace) === extOf(wanted) && (await fileBytes(env, "generated", replace))) name = replace;
        if (!name) name = await saveFile(env, "generated", wanted, bytes, String(body.model || "Documents"));
        else await putFile(env, "generated", name, bytes, String(body.model || "Documents"));
        return json({ name });
      } catch (e) {
        return json({ error: String((e && e.message) || e).slice(0, 120) }, 500);
      }
    }

    if (path === "/api/files/download" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      const target = String(body.url || "");
      if (!/^https?:\/\//i.test(target)) return json({ error: "bad url" }, 400);
      try {
        const r = await fetch(target, {
          headers: { "User-Agent": "Mozilla/5.0 (compatible; Collider/1.0)" },
          signal: AbortSignal.timeout(60000),
        });
        if (!r.ok) return json({ error: "HTTP " + r.status }, 502);
        const bytes = new Uint8Array(await r.arrayBuffer());
        let name = "";
        const disp = r.headers.get("Content-Disposition") || "";
        const m = /filename\*?=(?:UTF-8'')?"?([^";]+)"?/i.exec(disp);
        if (m) {
          try {
            name = decodeURIComponent(m[1]);
          } catch (_) {
            name = m[1];
          }
        }
        if (!name) {
          try {
            const pathname = new URL(r.url || target).pathname;
            name = decodeURIComponent(pathname.split("/").filter(Boolean).pop() || "");
          } catch (_) {}
        }
        const saved = await saveFile(env, "downloaded", name || "download", bytes, "");
        return json({ name: saved });
      } catch (e) {
        return json({ error: String((e && e.message) || e).slice(0, 120) }, 502);
      }
    }

    // A Worker has no desktop to open a file on, and no browser to print with.
    if (path === "/api/files/openwith") return json({ ok: false }, 404);
    if (path === "/api/files/pdf") return json({ error: "pdf" }, 500);
    if (path.startsWith("/api/files/")) return json({ error: "unknown" }, 404);

    // ---- imagine ----
    if (path === "/api/imagine" && request.method === "GET") {
      return json({ items: await loadImagine(env), models: imagineModels(env) });
    }
    if (path === "/api/imagine" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      const text = String(body.text || "").trim();
      if (!text) return json({ error: "no words" }, 400);
      const before = await loadImagine(env);
      if (body.replace) {
        const at = before.findIndex((i) => i.id === body.replace);
        if (at >= 0) before.splice(at, 1);
      }
      const item = {
        id: crypto.randomUUID().replace(/-/g, "").slice(0, 12),
        kind: "image",
        text,
        status: "making",
        created: Date.now() / 1000,
        from: body.from || null,
        media: [],
        model: String(body.model || ""),
        label: "",
        references: (body.references || []).slice(0, 4).map((r) => String(r)),
        aspect: String(body.aspect || ""),
        count: Number(body.count) || 0,
      };
      try {
        const found = await runImagine(env, item);
        const stem = text.replace(/[^\w\- ]/g, "").slice(0, 48).trim() || "Picture";
        const media = [];
        for (let i = 0; i < found.length; i++) {
          const f = found[i];
          const name = await saveFile(env, "generated", `${stem}${i ? " " + (i + 1) : ""}${f.ext}`, f.bytes, imagineLabel(item.model));
          media.push({
            name,
            url: "/files/generated/" + encodeURIComponent(name),
            remote: f.remote || "",
            kind: "image",
            width: f.width || 0,
            height: f.height || 0,
          });
        }
        item.status = "done";
        item.media = media;
        item.label = imagineLabel(item.model);
      } catch (e) {
        item.status = "failed";
        item.error = String((e && e.message) || e).slice(0, 160);
      }
      try {
        const fresh = await loadImagine(env);
        await saveImagine(env, [item, ...fresh.filter((i) => i.id !== item.id)]);
      } catch (_) {}
      return json(item);
    }

    // ---- files served under their own path ----
    if (path.startsWith("/files/")) {
      const bits = path.slice(7).split("/");
      let source = "",
        name = "";
      try {
        source = decodeURIComponent(bits.shift() || "");
        name = decodeURIComponent(bits.join("/") || "");
      } catch (_) {
        return new Response("", { status: 400 });
      }
      return serveFile(env, source, name, request);
    }

    if (path === "/api/page") {
      const target = url.searchParams.get("url") || "";
      if (!/^https?:\/\//i.test(target)) return new Response("", { status: 400 });
      try {
        const r = await fetch(target, {
          headers: { "User-Agent": "Mozilla/5.0 (compatible; Collider/1.0)", Accept: "text/html,*/*" },
          signal: AbortSignal.timeout(30000),
        });
        const bodyText = await r.text();
        return new Response(bodyText, {
          status: 200,
          headers: {
            "Content-Type": "text/html; charset=utf-8",
            "Cache-Control": "no-store",
            // Remote and untrusted. A sandbox without allow-same-origin gives the
            // page an opaque origin, so it cannot read /api/history or reach the app.
            "Content-Security-Policy": "sandbox allow-scripts allow-forms allow-popups",
          },
        });
      } catch (e) {
        return new Response("", { status: 502 });
      }
    }

    // ---- assets ----
    const res = await env.ASSETS.fetch(request);
    return withCookie(res);
  },
};
