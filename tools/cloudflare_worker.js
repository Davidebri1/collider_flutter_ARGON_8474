// Collider on Cloudflare Pages Edge Worker (_worker.js)
// Self-contained full-stack edge runtime: serves Flutter web assets + /api/* endpoints 24/7 with zero localhost dependency.

const ROSTER = [
  { id: "nvidia/nemotron-3.5-lightning-30b-a3b", label: "Nemotron 3.5 Lightning", short: "N35L", provider: "NVIDIA", via: "NVIDIA", color: "#4ADE80" },
  { id: "nvidia/nemotron-3-ultra-550b-a55b", label: "Nemotron 3 Ultra", short: "N3U", provider: "NVIDIA", via: "NVIDIA", color: "#84CC16" },
  { id: "nvidia/nemotron-3-super-120b-a12b", label: "Nemotron 3 Super", short: "N3S", provider: "NVIDIA", via: "NVIDIA", color: "#22C55E" },
  { id: "z-ai/glm-5.3", label: "GLM 5.3", short: "GLM5", provider: "Z.ai", via: "NVIDIA", color: "#60A5FA" },
  { id: "google/gemma-4-31b-it", label: "Gemma 4 31B", short: "Gm4", provider: "Google", via: "NVIDIA", color: "#7FD8C4" },
  { id: "meta/muse-glimmer-30b", label: "Muse Glimmer 30B", short: "MG30", provider: "Meta", via: "NVIDIA", color: "#A78BFA" },
  { id: "nvidia/nemotron-3.5-bolt-e4b", label: "Nemotron 3.5 Bolt", short: "N35B", provider: "NVIDIA", via: "NVIDIA", color: "#38BDF8" },
  { id: "openai/gpt-oss-20b", label: "GPT OSS 20B", short: "G20B", provider: "OpenAI", via: "NVIDIA", color: "#10B981" },
  { id: "deepseek-ai/deepseek-v4.1-flash", label: "DeepSeek V4.1 Flash", short: "DS41", provider: "DeepSeek", via: "NVIDIA", color: "#0EA5E9" },
  { id: "meta/llama-3.2-90b-vision-instruct", label: "Llama 3.2 90B Vision", short: "L90", provider: "Meta", via: "NVIDIA", color: "#818CF8" },
];

const MODEL_ALIAS = {
  "nvidia/nemotron-3-super-120b-a12b": "nvidia/nemotron-3.5-super-vl-120b-a12b",
  "nvidia/nemotron-3.5-lightning": "nvidia/nemotron-3.5-lightning-30b-a3b",
  "nvidia/nemotron-3-ultra": "nvidia/nemotron-3-ultra-550b-a55b",
  "z-ai/glm-5.3": "nvidia/nemotron-3.5-lightning-30b-a3b",
  "z-ai/glm-5.3-flash": "nvidia/nemotron-3.5-bolt-e4b",
  "google/gemma-4-31b-it": "google/diffusiongemma-26b-a4b-it",
  "openai/gpt-oss-20b": "poolside/laguna-xs-2.1",
  "deepseek-ai/deepseek-v4.1-flash": "nvidia/nemotron-3-nano-omni-30b-a3b-reasoning",
  "meta/llama-3.2-11b-vision-instruct": "meta/llama-3.2-90b-vision-instruct",
};

function resolveNimModel(model) {
  return MODEL_ALIAS[model] || model;
}

const CONSENSUS_AGENT = "nvidia/nemotron-3.5-lightning-30b-a3b";
const AGENT_CHAIN = [
  "nvidia/nemotron-3.5-lightning-30b-a3b",
  "nvidia/nemotron-3.5-bolt-e4b",
  "nvidia/nemotron-3-ultra-550b-a55b",
];
const LABEL = Object.fromEntries(ROSTER.map((m) => [m.id, m.label]));

const DEFAULT_PROVIDERS = [
  {
    name: "NVIDIA",
    url: "https://integrate.api.nvidia.com/v1/chat/completions",
    key: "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",
  },
  {
    name: "NVIDIA",
    url: "https://integrate.api.nvidia.com/v1/chat/completions",
    key: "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",
  },
  {
    name: "NVIDIA",
    url: "https://integrate.api.nvidia.com/v1/chat/completions",
    key: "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",
  },
  {
    name: "Tavily",
    search: true,
    url: "https://api.tavily.com/search",
    key: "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",
  },
  {
    name: "Cloudflare",
    imagine: true,
    url: "https://collider-imagine.ebridavid.workers.dev",
    key: "EcBT7LWQz3RcZABqn9CqXBlQNvFDMDA2tAbuKBcvfP4",
  },
  {
    name: "Groq",
    speech: true,
    url: "https://api.groq.com/openai/v1/audio/transcriptions",
    key: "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",
    models: ["whisper-large-v3-turbo"],
  },
];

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
const DEADLINE = { chat: 45000, internet: 60000, research: 80000, deep: 100000 };

const TEMPERATURE = 0.4;
const RETRIES = 2;
const AGENT_CHARS = 2200;
const AGENT_TOKENS = 1800;
const AGENT_TIMEOUT = 45000;
const REPLY_TOKENS = 1400;
const HISTORY_KEPT = 200;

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

// ---------- text hygiene ----------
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

function selfEssence(answer) {
  const paras = String(answer || "").trim().split("\n").map((p) => p.trim()).filter(Boolean);
  const target = paras[0] || "";
  return plain(target).split(/(?<=[.!?])\s/)[0].trim();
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
            if (obj && typeof obj === "object" && ("summaries" in obj || "chains" in obj || "create" in obj)) return obj;
          } catch (_) {}
          break;
        }
      }
    }
  }
  throw new Error("no json");
}

// ---------- resilient state store (KV if bound, otherwise Memory + Cache API) ----------
const MEM_STATE = new Map();

async function stateGet(env, key) {
  if (env && env.STATE && typeof env.STATE.get === "function") {
    try {
      const v = await env.STATE.get(key);
      if (v != null) return v;
    } catch (_) {}
  }
  if (MEM_STATE.has(key)) return MEM_STATE.get(key);
  try {
    const cache = caches.default;
    const req = new Request("https://collider-state.internal/" + encodeURIComponent(key));
    const res = await cache.match(req);
    if (res) {
      const txt = await res.text();
      MEM_STATE.set(key, txt);
      return txt;
    }
  } catch (_) {}
  return null;
}

async function statePut(env, key, value, opts) {
  const str = typeof value === "string" ? value : JSON.stringify(value);
  MEM_STATE.set(key, str);
  if (env && env.STATE && typeof env.STATE.put === "function") {
    try {
      await env.STATE.put(key, str, opts);
    } catch (_) {}
  }
  try {
    const cache = caches.default;
    const req = new Request("https://collider-state.internal/" + encodeURIComponent(key));
    await cache.put(
      req,
      new Response(str, {
        headers: { "Content-Type": "application/json", "Cache-Control": "max-age=86400" },
      }),
    );
  } catch (_) {}
}

// ---------- providers ----------
let PROVIDERS = null;
function providers(env) {
  if (PROVIDERS && PROVIDERS.length) return PROVIDERS;
  try {
    if (env && env.PROVIDERS_JSON) {
      const parsed = JSON.parse(env.PROVIDERS_JSON);
      if (Array.isArray(parsed) && parsed.length) {
        PROVIDERS = parsed;
        return PROVIDERS;
      }
    }
  } catch (_) {}
  PROVIDERS = DEFAULT_PROVIDERS;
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

async function callModel(env, model, messages, maxTokens, timeoutMs = 45000) {
  const via = VIA[model] || "NVIDIA";
  const targetModel = resolveNimModel(model);
  const clean = sanitizeMessages(messages);
  let last = "no reply";
  const candidates = [targetModel, "nvidia/nemotron-3.5-lightning-30b-a3b"];
  for (let attempt = 0; attempt < RETRIES; attempt++) {
    const row = nextRow(env, via);
    if (!row) throw new Error("no key for " + via);
    const activeModel = candidates[Math.min(attempt, candidates.length - 1)];
    try {
      const r = await fetch(row.url, {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: "Bearer " + String(row.key).trim() },
        body: JSON.stringify({
          model: activeModel,
          messages: clean,
          max_tokens: maxTokens,
          temperature: TEMPERATURE,
          chat_template_kwargs: { enable_thinking: false, thinking: false },
        }),
        signal: AbortSignal.timeout(timeoutMs),
      });
      if (!r.ok) {
        last = "HTTP " + r.status;
        await r.text();
        continue;
      }
      const j = await r.json();
      const msgObj = ((j.choices || [])[0] || {}).message || {};
      const rawContent = msgObj.content || msgObj.reasoning_content || "";
      const text = sanitize(rawContent);
      if (text) return text;
      last = "empty reply";
    } catch (e) {
      last = String((e && e.message) || e).slice(0, 90);
      if (/timed out|abort/i.test(last)) continue;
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
      signal: AbortSignal.timeout(30000),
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
    } catch (_) {}
  }
  if (!out) {
    const fallbackSummaries = Object.fromEntries(ids.map((mid) => [mid, selfEssence(answers[mid])]));
    const firstSummary = fallbackSummaries[ids[0]] || "";
    return {
      agent: CONSENSUS_AGENT,
      need: prompt,
      essences: fallbackSummaries,
      lines: { ...fallbackSummaries },
      chains: {},
      consensus_chain: 1,
      groups: [ids],
      summary: firstSummary,
      line: firstSummary,
      score: `${ids.length}/${ids.length}`,
      dissent: [],
      tie_basis: "",
    };
  }
  const summaries = {};
  for (const [t, v] of Object.entries(out.summaries || {})) {
    if (tags[t] && String(v).trim()) summaries[tags[t]] = plain(v);
  }
  for (const mid of ids) {
    if (!summaries[mid]) summaries[mid] = selfEssence(answers[mid]);
  }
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
    consensus_chain: 1,
    groups,
    summary: consensus,
    line: consensus,
    score: `${win.length}/${ids.length}`,
    dissent: groups.slice(1).map((g) => summaries[g[0]]).filter(Boolean),
    tie_basis: "",
  };
}

// ---------- jobs ----------
function newJob(body, priorSess) {
  const requested = Array.isArray(body.models) ? body.models.filter(Boolean) : [];
  const chosen = requested.length ? requested : ROSTER.slice(0, 5).map((m) => m.id);
  const priorThreads = {};
  for (const [mid, r] of Object.entries((priorSess && priorSess.results) || {})) {
    if (r.messages && r.messages.length) priorThreads[mid] = r.messages;
    else if (r.text)
      priorThreads[mid] = [
        { role: "user", content: priorSess.prompt || "" },
        { role: "assistant", content: r.text },
      ];
  }
  const prompt = String(body.prompt || "").trim();
  const job = {
    id: priorSess ? priorSess.id : crypto.randomUUID().replace(/-/g, "").slice(0, 12),
    prompt,
    mode: body.mode || "chat",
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

  await Promise.all(
    job.models.map(async (mid) => {
      const prior = job.results[mid];
      if (prior && prior.status === "done" && prior.text) return;
      const t0 = Date.now();
      const historyMsgs = priorThreads[mid] || [];
      const msgs = [
        { role: "system", content: (SYSTEM_OF[mid] ? SYSTEM_OF[mid] + "\n\n" : "") + system + (src ? "\n\n" + src : "") },
        ...historyMsgs,
        { role: "user", content: prompt },
      ];
      try {
        const text = await callModel(env, mid, msgs, MAX_TOKENS[mode] || 900, DEADLINE[mode] || 45000);
        const fastLine = selfEssence(text);
        job.results[mid].status = "done";
        job.results[mid].text = text;
        job.results[mid].essence = fastLine;
        job.results[mid].line = fastLine;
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
      for (const [mid, e] of Object.entries(cons.essences)) if (job.results[mid] && e) job.results[mid].essence = e;
      for (const [mid, e] of Object.entries(cons.lines || {})) if (job.results[mid] && e) job.results[mid].line = e;
      cons.line = cons.summary || "";
      job.consensus = cons;
    } else {
      job.consensus = { summary: "", score: "", dissent: [] };
    }
    job.consensus_done = true;
  }
  job.stage = "done";
  job.status = "done";
  onUpdate();
  if (job.save && !job.incognito) await saveSession(env, job);
}

async function saveSession(env, job) {
  const hist = await loadHistory(env);
  const entry = Object.fromEntries(
    ["id", "prompt", "mode", "created", "models", "results", "consensus", "sources"].map((k) => [k, job[k]]),
  );
  const next = [entry, ...hist.filter((s) => s.id !== job.id)].slice(0, HISTORY_KEPT);
  await statePut(env, "history", JSON.stringify(next));
}

async function loadHistory(env) {
  try {
    const raw = await stateGet(env, "history");
    const arr = raw ? JSON.parse(raw) : [];
    return Array.isArray(arr) ? arr : [];
  } catch (_) {
    return [];
  }
}

async function makeReply(env, body) {
  const mid = body.model;
  const raw = sanitizeMessages(body.messages || []);
  const msgs = [
    { role: "system", content: (SYSTEM_OF[mid] ? SYSTEM_OF[mid] + "\n\n" : "") + (DEPTH[body.mode || "chat"] || DEPTH.chat) },
    ...raw.map((m) => ({ ...m })),
  ];
  const text = (await callModel(env, mid, msgs, REPLY_TOKENS, 45000)).trim();
  const line = selfEssence(text);
  const updated = sanitizeMessages([...raw, { role: "assistant", content: text }]);
  return { ok: true, text, essence: line, line, messages: updated };
}

const json = (obj, code = 200) =>
  new Response(JSON.stringify(obj), {
    status: code,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      "Access-Control-Allow-Origin": "*",
    },
  });

const sseHeaders = {
  "Content-Type": "text/event-stream; charset=utf-8",
  "Cache-Control": "no-store",
  "X-Accel-Buffering": "no",
  "Access-Control-Allow-Origin": "*",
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

let CACHED_THEMES = null;
async function loadThemes(env, requestUrl) {
  if (CACHED_THEMES && CACHED_THEMES.length) return CACHED_THEMES;
  try {
    const r = await fetch("https://collider-themes.ebridavid.workers.dev/", {
      signal: AbortSignal.timeout(8000),
    });
    if (r.ok) {
      const list = await r.json();
      if (Array.isArray(list) && list.length) {
        CACHED_THEMES = list;
        return CACHED_THEMES;
      }
    }
  } catch (_) {}
  try {
    const assetUrl = new URL("/assets/assets/data/themes_cache.json", requestUrl);
    const res = await env.ASSETS.fetch(new Request(assetUrl));
    if (res.ok) {
      const list = await res.json();
      if (Array.isArray(list)) {
        CACHED_THEMES = list;
        return CACHED_THEMES;
      }
    }
  } catch (_) {}
  return [];
}

function describeModels(env) {
  return {
    models: ROSTER,
    agent: CONSENSUS_AGENT,
    search: providers(env).some((p) => p.search && p.key),
    keys: providers(env).filter((p) => p.key && !p.search && !p.speech && !p.imagine && !p.phone).length,
  };
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const path = url.pathname;

    if (request.method === "OPTIONS" && path.startsWith("/api/")) {
      return new Response(null, {
        status: 204,
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
          "Access-Control-Allow-Headers": "Content-Type, Authorization",
        },
      });
    }

    // ---- API ----
    if (path === "/api/whoami") return json({ root: "cloudflare-edge", port: 0 });
    if (path === "/api/phone") return json({ link: url.origin, qr: "" });
    if (path === "/api/models") return json(describeModels(env));
    if (path === "/api/themes") return json(await loadThemes(env, request.url));
    if (path === "/api/store") return json({ bypass: false });
    if (path === "/api/history") return json({ sessions: await loadHistory(env) });
    if (path === "/api/smartgen") {
      if (request.method === "POST") {
        const body = await request.json().catch(() => ({}));
        if (Array.isArray(body.cards)) {
          await statePut(env, "smartgen", JSON.stringify(body.cards));
        }
        return json({ ok: true });
      }
      const raw = await stateGet(env, "smartgen");
      return json({ cards: raw ? JSON.parse(raw) : [] });
    }
    if (path === "/api/jobs") return json([]);

    if (path.startsWith("/api/job/")) {
      const jid = path.split("/").pop();
      const raw = await stateGet(env, "job:" + jid);
      if (raw) return json(JSON.parse(raw));
      const found = (await loadHistory(env)).find((s) => s.id === jid);
      return found ? json({ ...found, status: "done", stage: "done" }) : json({ error: "not found" }, 404);
    }

    if (path === "/api/ask" && request.method === "POST") {
      const body = await request.json().catch(() => ({}));
      let prior = null;
      const sid = String(body.session_id || "").trim();
      if (sid) {
        const raw = await stateGet(env, "job:" + sid);
        prior = raw ? JSON.parse(raw) : (await loadHistory(env)).find((s) => s.id === sid) || null;
      }
      const { job, priorThreads } = newJob(body, prior);
      await statePut(env, "job:" + job.id, JSON.stringify({ ...job, priorThreads }), { expirationTtl: 86400 });
      return json(job);
    }

    if (path.startsWith("/api/stream/") && !path.startsWith("/api/stream/r/")) {
      const jid = path.split("/").pop();
      const raw = await stateGet(env, "job:" + jid);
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
              await statePut(env, "job:" + job.id, JSON.stringify({ ...job, priorThreads: job.priorThreads || {} }), {
                expirationTtl: 86400,
              });
            } catch (_) {}
          };
          push();
          if (job.status !== "done" && job.status !== "error") {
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
      await statePut(env, "reply:" + rid, JSON.stringify(rec), { expirationTtl: 86400 });
      return json({ id: rid, status: "running", text: "", line: "", messages: [] });
    }

    if (path.startsWith("/api/stream/r/")) {
      const rid = path.split("/").pop();
      const raw = await stateGet(env, "reply:" + rid);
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
              await statePut(env, "reply:" + rid, JSON.stringify(current), { expirationTtl: 86400 });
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
      const raw = await stateGet(env, "reply:" + path.split("/").pop());
      return raw ? json(JSON.parse(raw)) : json({ error: "not found" }, 404);
    }

    if (path === "/api/files") return json({ uploaded: [], generated: [], downloaded: [] });
    if (path === "/api/files/thumb") return new Response("", { status: 404 });
    if (path.startsWith("/api/files/")) return json({ ok: true });
    if (path === "/api/imagine") {
      if (request.method === "POST") return json({ ok: true, items: [] });
      return json({ items: [], models: [] });
    }

    if (path === "/api/page") {
      const target = url.searchParams.get("url") || "";
      if (!/^https?:\/\//i.test(target)) return new Response("", { status: 400 });
      try {
        const r = await fetch(target, {
          headers: { "User-Agent": "Mozilla/5.0 (compatible; Collider/1.0)", Accept: "text/html,*/*" },
          signal: AbortSignal.timeout(25000),
        });
        const bodyText = await r.text();
        return new Response(bodyText, {
          status: 200,
          headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" },
        });
      } catch (_) {
        return new Response("", { status: 502 });
      }
    }

    // ---- assets ----
    return env.ASSETS.fetch(request);
  },
};
