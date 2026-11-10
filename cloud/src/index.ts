// Collider's server on Cloudflare: the same API the app speaks to (tools/collider_server.py), hosted.
// Each account (a signed-in account, or a guest's device) has its own Durable Object holding its sessions,
// replies, history and Smart Gen items, and its own folder of Files in R2 (R03/R04). The Discover feed and
// Enterprise leads live in one shared Durable Object. The configuration (providers, models, agents, modes)
// is the configurator's file, kept in R2 and edited by the Launch Configurator.
import { DurableObject } from "cloudflare:workers";

export interface Env {
  ASSETS: Fetcher;
  FILES: R2Bucket;
  ACCOUNT: DurableObjectNamespace<Account>;
  HUB: DurableObjectNamespace<Hub>;
  OWNER_EMAIL?: string;
}

type Json = any;
type Msg = { role: string; content: string };

const json = (obj: Json, status = 200) =>
  new Response(JSON.stringify(obj), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store", ...CORS },
  });
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "Content-Type, X-Collider-Account, Range",
  "Access-Control-Allow-Methods": "GET, POST, HEAD, OPTIONS",
};
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const hex = (n = 12) => crypto.randomUUID().replace(/-/g, "").slice(0, n);
const now = () => Date.now() / 1000;

// ---------------------------------------------------------------- configuration
const CONFIG_KEY = "config/collider_config.json";
let cfgCache: { at: number; cfg: Json } | null = null;

async function loadConfig(env: Env, fresh = false): Promise<Json> {
  if (!fresh && cfgCache && Date.now() - cfgCache.at < 20000) return cfgCache.cfg;
  const o = await env.FILES.get(CONFIG_KEY);
  const cfg = o ? await o.json() : {};
  cfgCache = { at: Date.now(), cfg };
  return cfg;
}

async function saveConfig(env: Env, cfg: Json) {
  await env.FILES.put(CONFIG_KEY, JSON.stringify(cfg, null, 1), { httpMetadata: { contentType: "application/json" } });
  cfgCache = { at: Date.now(), cfg };
}

// What each model is, in its maker's or the owner's words: the configurator's catalog for the ticker models,
// fal's own published catalog for the models fal runs. Nothing here is invented by the app.
let catalogCache: { at: number; map: Record<string, string> } | null = null;
async function catalogDescs(env: Env): Promise<Record<string, string>> {
  if (catalogCache && Date.now() - catalogCache.at < 300000) return catalogCache.map;
  const map: Record<string, string> = {};
  try {
    const o = await env.FILES.get("config/form_initial.json");
    const f: Json = o ? await o.json() : {};
    for (const m of (f.model_catalog || []) as Json[]) if (m.model_id && m.consequence) map[String(m.model_id)] = String(m.consequence);
  } catch {}
  catalogCache = { at: Date.now(), map };
  return map;
}
type FalMeta = { label: string; desc: string; creator: string; schema?: Json };
const MAKERS: Record<string, string> = { "fal-ai": "fal", kling: "Kling", google: "Google", bytedance: "ByteDance", blackforestlabs: "Black Forest Labs",
  "black-forest-labs": "Black Forest Labs", xai: "xAI", elevenlabs: "ElevenLabs", minimax: "MiniMax", alibaba: "Alibaba", lightricks: "Lightricks",
  luma: "Luma", mureka: "Mureka", wan: "Wan", heygen: "HeyGen", creatify: "Creatify", stable: "Stability AI", kandinsky6: "Kandinsky", ltx: "Lightricks", pixverse: "PixVerse", vidu: "Vidu", lyria2: "Google", lyria3: "Google" };
const makerOf = (endpoint: string) => {
  const parts = endpoint.split("/");
  const head = parts[0] === "fal-ai" && parts[1] ? parts[1].split("-")[0] : parts[0];
  return MAKERS[head] || head.charAt(0).toUpperCase() + head.slice(1);
};
const falMetaCache = new Map<string, { at: number; meta: FalMeta | null }>();
async function falMeta(endpoint: string, withSchema = false): Promise<FalMeta | null> {
  const hit = falMetaCache.get(endpoint);
  if (hit && Date.now() - hit.at < 3600000 && (!withSchema || hit.meta?.schema)) return hit.meta;
  let meta: FalMeta | null = null;
  try {
    const r = await fetch("https://api.fal.ai/v1/models?endpoint_id=" + encodeURIComponent(endpoint) + (withSchema ? "&expand=openapi-3.0" : ""));
    const m: Json = ((await r.json()) as Json).models?.[0];
    if (m) {
      const md = m.metadata || {};
      const label = String(md.display_name || endpoint).replace(/\s*\b(Text[ -]to[ -](Video|Audio|Music))\b\s*/i, " ").replace(/\s+/g, " ").trim();
      meta = { label, desc: String(md.description || ""), creator: makerOf(endpoint), schema: m.openapi };
    }
  } catch {}
  if (withSchema && meta && !meta.schema) {
    try {
      const r = await fetch("https://fal.ai/api/openapi/queue/openapi.json?endpoint_id=" + encodeURIComponent(endpoint));
      if (r.ok) meta.schema = await r.json();
    } catch {}
  }
  falMetaCache.set(endpoint, { at: Date.now(), meta });
  return meta;
}

type Row = { provider_name: string; api_endpoint_url: string; api_key: string; extra_model_ids: string };
const ep = (r: Row) => (r.api_endpoint_url || "").toLowerCase();
const isSearch = (r: Row) => ep(r).includes("tavily") || r.provider_name.toLowerCase() === "tavily";
const isSpeech = (r: Row) => ep(r).includes("audio/transcriptions");
const isFal = (r: Row) => ep(r).includes("fal.run");
const isPictures = (r: Row) => ep(r).includes("collider-imagine");
const isPhone = (r: Row) => ep(r).includes("collider-phone");
const isMail = (r: Row) => ep(r).includes("api.resend.com");
const modelsOf = (r: Row) => (r.extra_model_ids || "").split(",").map((s) => s.trim()).filter(Boolean);

function rowsOf(cfg: Json): Row[] {
  return ((cfg.api_providers_and_keys || cfg.providers || []) as Json[])
    .map((r) => ({
      provider_name: String(r.provider_name ?? r.name ?? "").trim(),
      api_endpoint_url: String(r.api_endpoint_url ?? r.endpoint ?? "").trim(),
      api_key: String(r.api_key ?? r.key ?? "").trim(),
      extra_model_ids: String(r.extra_model_ids ?? r.models ?? "").trim(),
    }))
    .filter((r) => r.api_key);
}

const turn = new Map<string, number>();
function nextRow(cfg: Json, pick: (r: Row) => boolean, key: string): Row | null {
  const rs = rowsOf(cfg).filter(pick);
  if (!rs.length) return null;
  const i = ((turn.get(key) ?? -1) + 1) % rs.length;
  turn.set(key, i);
  return rs[i];
}
const providerRow = (cfg: Json, via: string) =>
  nextRow(cfg, (r) => !isSearch(r) && r.provider_name.toLowerCase() === via.toLowerCase(), "p:" + via.toLowerCase());

type Model = { id: string; label: string; short: string; provider: string; via: string; color: string; temperature: Json; system: string };
const COLORS = ["#F59E0B", "#EC4899", "#14B8A6", "#8B5CF6", "#EF4444", "#22D3EE", "#84CC16", "#F97316"];

function roster(cfg: Json): Model[] {
  const out: Model[] = ((cfg.ticker_response_models || []) as Json[])
    .filter((m) => m.model_id || m.id)
    .map((m) => {
      const id = String(m.model_id ?? m.id).trim();
      const label = String(m.display_name ?? m.label ?? "").trim() || id.split("/").pop()!;
      return {
        id,
        label,
        short: String(m.ticker_badge ?? m.short ?? "").trim() || label.slice(0, 4).toUpperCase(),
        provider: String(m.model_creator ?? m.provider ?? "").trim() || String(m.api_provider_route ?? "NVIDIA"),
        via: String(m.api_provider_route ?? m.via ?? "NVIDIA").trim() || "NVIDIA",
        color: String(m.badge_color_hex ?? m.color ?? "#8B90A0").trim(),
        temperature: m.custom_temperature ?? m.temperature ?? "",
        system: String(m.custom_system_instruction ?? m.system ?? ""),
      };
    });
  const known = new Set(out.map((m) => m.id));
  for (const r of rowsOf(cfg)) {
    if (isSpeech(r) || isFal(r) || isPictures(r) || isPhone(r) || isSearch(r) || isMail(r)) continue;
    for (const id of modelsOf(r)) {
      if (known.has(id)) continue;
      known.add(id);
      const label = id.split("/").pop()!;
      out.push({ id, label, short: label.slice(0, 4).toUpperCase(), provider: r.provider_name, via: r.provider_name,
        color: COLORS[out.length % COLORS.length], temperature: "", system: "" });
    }
  }
  return out;
}

const DEPTH_DEFAULT: Record<string, string> = {
  chat: "Answer directly and concisely. Plain language, no jargon.",
  internet: "Answer directly using the web sources provided. Cite sources inline as [n]. Plain language, no jargon.",
  research: "Write a research report: a one-paragraph answer first, then short sections with headings covering the evidence, the trade-offs and a clear recommendation. Cite sources inline as [n] and end with a numbered source list. Plain language, no jargon.",
  deep: "Write an annotated research paper: an abstract that states the answer, then numbered sections in which every claim carries its source [n] and a short note on why it matters or how strong the evidence is, a section on where the sources disagree, and a conclusion with practical next steps. More insight, no jargon: explain anything technical in everyday words. End with a numbered source list.",
};

function settings(cfg: Json) {
  const modes = cfg.prompt_modes_configuration || {};
  const mel = cfg.model_execution_and_stream_limits || {};
  const csa = cfg.consensus_and_smartgen_agents || {};
  const bsl = cfg.in_app_browser_and_storage_limits || {};
  const mode = (k: string) => modes[k] || {};
  const primary = String(csa.primary_judge_model_id || "google/gemma-4-31b-it").trim();
  return {
    depth: (k: string) => String(mode(k).response_style_instruction || DEPTH_DEFAULT[k] || DEPTH_DEFAULT.chat),
    maxTokens: (k: string) => Number(mode(k).max_response_output_tokens || { chat: 900, internet: 1200, research: 2400, deep: 4000 }[k] || 900),
    deadline: (k: string) => Number(mode(k).max_response_wait_timeout_seconds || { chat: 100, internet: 120, research: 180, deep: 240 }[k] || 120),
    search: (k: string): [string, number] | null =>
      k === "chat" ? null : [String(mode(k).web_search_depth || (k === "internet" ? "basic" : "advanced")),
        Number(mode(k).web_sources_fetched_count || { internet: 5, research: 8, deep: 12 }[k] || 5)],
    sourceChars: (k: string) => Number(mode(k).max_chars_per_web_source_excerpt || 1200),
    temperature: Number(mel.default_model_temperature ?? 0.4),
    thinking: Number(mel.max_internal_thinking_tokens_per_model ?? 4000),
    replyTokens: Number(mel.max_followup_reply_output_tokens ?? 1400),
    silence: Number(mel.max_stream_silence_stall_timeout_seconds ?? 45),
    answerTimeout: Number(mel.non_streaming_fallback_timeout_seconds ?? 150),
    retries: Number(mel.failed_request_max_retry_attempts ?? 2),
    retryWait: Number(mel.retry_wait_delay_seconds ?? 1.5),
    searchTimeout: Number(mel.web_search_request_timeout_seconds ?? 40),
    agentChain: [...new Set([primary, ...((csa.fallback_judge_model_ids || []) as string[]).map((s) => String(s).trim())])].filter(Boolean),
    agentPrompt: String(csa.consensus_summary_and_ratio_instruction || ""),
    chainPrompt: String(csa.logical_chain_length_instruction || ""),
    smartgenPrompt: String(csa.smartgen_task_extraction_instruction || ""),
    agentChars: Number(csa.agent_input_max_chars_per_model_response ?? 2200),
    agentTokens: Number(csa.primary_judge_max_output_tokens ?? 2500),
    agentBackupTokens: Number(csa.fallback_judge_max_output_and_thinking_tokens ?? 9000),
    agentTimeout: Number(csa.judge_model_timeout_seconds ?? 110),
    primary,
    browserDepth: String(bsl.browser_fallback_search_depth || "basic"),
    browserResults: Number(bsl.browser_fallback_search_max_results ?? 10),
    attachmentsMax: Number(bsl.max_attached_files_per_prompt ?? 12),
    historyKept: Number(bsl.max_saved_history_sessions ?? 200),
    smartgenKept: Number(bsl.max_saved_smartgen_items ?? 100),
  };
}

// ---------------------------------------------------------------- model output cleaning
const LEAK_RE = /^(let'?s\s+count\s+characters|wait,\s+the\s+prompt|begin\s+your\s+reply\s+with\s+one\s+line|character\s+count\s*:|let'?s\s+check\s+length|drafting\s+the\s+one-liner|the\s+user\s+wants\s+one\s+line|here'?s\s+a\s+thinking\s+process|line\s+1\s*:\s*max|then\s+an\s+empty\s+line|then\s+the\s+full\s+answer).*$/gim;
const LEAK_PARAS = ["begin your reply with one line", "line 1: max", "then an empty line", "then the full answer",
  "let's check the character count", "let's make a short line 1", "1,2,3,4,5", "prompt asks:", "constraints:", "let's count",
  "count characters", "count: ", "let's check the length", "characters, spaces included", "wait, let's count",
  "analyze user input:", "identify key requirements:", "we need to produce answer", "we need first line", "so first line max",
  "need <=", "too long.", "the user is asking", "let me think about", "the instruction says:", "format considerations:",
  "that's a good structure.", "that's pretty good. should i use", "here's a thinking process", "chars)", "characters)",
  "full stop at the end", "no period at the end"];

function sanitize(text: string): string {
  if (!text) return "";
  let s = String(text).replace(/<think>[\s\S]*?<\/think>/g, "").trim();
  if (s.includes("<think>")) s = s.split("<think>")[0].trim();
  for (const m of ["Then the full answer:\n", "Then the full answer:", "Let me draft:", "Let's just write:"]) {
    if (s.includes(m)) s = s.slice(s.lastIndexOf(m) + m.length).trim();
  }
  const paras = s.split(/\n\s*\n/).map((p) => p.trim()).filter(Boolean)
    .filter((p) => !LEAK_PARAS.some((k) => p.toLowerCase().includes(k)));
  return paras.join("\n\n").replace(LEAK_RE, "").trim();
}
const draftClean = (s: string) => {
  s = (s || "").replace(/<think>[\s\S]*?<\/think>/g, "");
  const i = s.indexOf("<think>");
  return (i >= 0 ? s.slice(0, i) : s).trimStart();
};
const plain = (s: Json) => String(s ?? "").replace(/\*\*|__|`/g, "").replace(/^\s*(#+|[-*>])\s+/, "").trim();
const essenceOf = (a: string) => {
  const first = String(a || "").trim().split("\n").map((p) => p.trim()).filter(Boolean)[0] || "";
  return plain(first).split(/(?<=[.!?])\s/)[0].trim();
};

function sanitizeMessages(messages: Json[]): Msg[] {
  const out: Msg[] = [];
  for (const m of messages || []) {
    let role = String(m?.role || "user").trim().toLowerCase();
    if (!["system", "user", "assistant"].includes(role)) role = "user";
    const content = String(m?.content ?? "").trim();
    if (!content) continue;
    const last = out[out.length - 1];
    if (last && last.role === role && role !== "system") last.content += "\n\n" + content;
    else out.push({ role, content });
  }
  return out;
}

function parseJson(text: string): Json {
  text = text.replace(/```(?:json)?/g, "");
  for (let s = text.indexOf("{"); s >= 0; s = text.indexOf("{", s + 1)) {
    let depth = 0;
    for (let j = s; j < text.length; j++) {
      if (text[j] === "{") depth++;
      else if (text[j] === "}" && --depth === 0) {
        try {
          const o = JSON.parse(text.slice(s, j + 1));
          if (o && typeof o === "object" && ("summaries" in o || "chains" in o || "create" in o)) return o;
        } catch {}
        break;
      }
    }
  }
  throw new Error("no json");
}

// ---------------------------------------------------------------- models
const THINK = { enable_thinking: true, thinking: true };

function temperatureOf(cfg: Json, id: string): number {
  const m = roster(cfg).find((x) => x.id === id);
  const v = m?.temperature;
  const n = v === "" || v == null ? NaN : Number(v);
  return Number.isFinite(n) ? n : settings(cfg).temperature;
}
const viaOf = (cfg: Json, id: string) => roster(cfg).find((m) => m.id === id)?.via || "NVIDIA";
const ownSystem = (cfg: Json, id: string) => {
  const t = (roster(cfg).find((m) => m.id === id)?.system || "").trim();
  return t ? t + "\n\n" : "";
};

async function withTimeout<T>(ms: number, f: (signal: AbortSignal) => Promise<T>): Promise<T> {
  const c = new AbortController();
  const t = setTimeout(() => c.abort(), ms);
  try {
    return await f(c.signal);
  } finally {
    clearTimeout(t);
  }
}

async function callModel(cfg: Json, model: string, messages: Json[], maxTokens: number, timeoutS?: number): Promise<string> {
  const st = settings(cfg);
  const via = viaOf(cfg, model);
  let last = "";
  // Every key a provider has gets its turn: one key may lack access to a model the others serve.
  const keys = rowsOf(cfg).filter((r) => !isSearch(r) && r.provider_name.toLowerCase() === via.toLowerCase()).length;
  for (let i = 0; i < Math.max(1, st.retries, keys); i++) {
    const row = providerRow(cfg, via);
    if (!row) throw new Error(`no key for ${via}`);
    try {
      const r = await withTimeout((timeoutS || st.answerTimeout) * 1000, (signal) =>
        fetch(row.api_endpoint_url, {
          method: "POST",
          signal,
          headers: { "Content-Type": "application/json", Authorization: "Bearer " + row.api_key },
          body: JSON.stringify({ model, messages: sanitizeMessages(messages), max_tokens: maxTokens + st.thinking,
            temperature: temperatureOf(cfg, model), chat_template_kwargs: THINK }),
        }));
      if (!r.ok) {
        last = `HTTP ${r.status}`;
        if ([401, 403, 404].includes(r.status)) continue; // next key at once
      } else {
        const d: Json = await r.json();
        const text = sanitize(d?.choices?.[0]?.message?.content || "");
        if (text) return text;
        last = "empty reply";
      }
    } catch (e: any) {
      last = String(e?.message || e).slice(0, 80);
      if (e?.name === "AbortError") break;
    }
    await sleep(st.retryWait * 1000);
  }
  throw new Error(last || "no reply");
}

async function streamModel(cfg: Json, model: string, messages: Json[], maxTokens: number, onText?: (s: string) => void): Promise<string> {
  const st = settings(cfg);
  const via = viaOf(cfg, model);
  const row = providerRow(cfg, via);
  if (!row) throw new Error(`no key for ${via}`);
  let text = "";
  const c = new AbortController();
  let stall = setTimeout(() => c.abort(), st.silence * 1000);
  try {
    const r = await fetch(row.api_endpoint_url, {
      method: "POST",
      signal: c.signal,
      headers: { "Content-Type": "application/json", Accept: "text/event-stream", Authorization: "Bearer " + row.api_key },
      body: JSON.stringify({ model, messages: sanitizeMessages(messages), max_tokens: maxTokens + st.thinking,
        temperature: temperatureOf(cfg, model), stream: true, chat_template_kwargs: THINK }),
    });
    if (r.status === 410) throw new Error("retired by the provider");
    if (!r.ok || !r.body) throw new Error(`HTTP ${r.status}`);
    const reader = r.body.pipeThrough(new TextDecoderStream()).getReader();
    let buf = "";
    let lastEmit = 0;
    outer: while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      clearTimeout(stall);
      stall = setTimeout(() => c.abort(), st.silence * 1000);
      buf += value;
      let nl;
      while ((nl = buf.indexOf("\n")) >= 0) {
        const line = buf.slice(0, nl).trim();
        buf = buf.slice(nl + 1);
        if (!line.startsWith("data:")) continue;
        const data = line.slice(5).trim();
        if (data === "[DONE]") break outer;
        try {
          const delta = JSON.parse(data)?.choices?.[0]?.delta?.content;
          if (delta) text += delta;
        } catch {}
      }
      if (onText && Date.now() - lastEmit > 120) {
        lastEmit = Date.now();
        onText(text);
      }
    }
    if (onText) onText(text);
  } catch (e: any) {
    if (!text) {
      if (String(e?.message).includes("retired")) throw e;
      return callModel(cfg, model, messages, maxTokens);
    }
  } finally {
    clearTimeout(stall);
  }
  return sanitize(text) || callModel(cfg, model, messages, maxTokens);
}

// ---------------------------------------------------------------- search
type Source = { title: string; url: string; content: string };

async function searchOnce(cfg: Json, query: string, depth: string, n: number, chars: number, timeoutS: number): Promise<Source[]> {
  const row = nextRow(cfg, isSearch, "search");
  if (!row) return [];
  try {
    const r = await withTimeout(timeoutS * 1000, (signal) =>
      fetch(row.api_endpoint_url, { method: "POST", signal, headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ api_key: row.api_key, query, search_depth: depth, max_results: n }) }));
    const d: Json = await r.json();
    return ((d.results || []) as Json[]).filter((x) => x.url)
      .map((x) => ({ title: String(x.title || ""), url: String(x.url), content: String(x.content || "").slice(0, chars) }));
  } catch {
    return [];
  }
}

const sourcesBlock = (s: Source[]) =>
  s.length ? "Web sources:\n\n" + s.map((x, i) => `[${i + 1}] ${x.title} — ${x.url}\n${x.content}`).join("\n\n") : "";

// ---------------------------------------------------------------- consensus
const AGENT_FORMAT = 'Reply with JSON only, in this shape, so the app can show it:\n{"need": "the need and intent derived from the prompt message",\n "summaries": {"R1": "...", "R2": "..."},\n "groups": [["R1", "R3"], ["R2"]],\n "consensus_summary": "..."}\nsummaries: each response\'s base minimal distinction/sentiment (the actionable portion of the message). Responses with the same sentiment have the same words.\ngroups: the responses grouped with each sentiment.\nconsensus_summary: the sentiment with the biggest count, verbatim.';
const CHAIN_FORMAT = 'Reply with JSON only, in this shape, so the app can show it:\n{"chains": {"R1": 0, "R2": 0}}\nchains: each response\'s total logical chains (explicit + implicit). The consensus summary\'s line is filled in where the two consensus agents\' results meet: the max length chain of all its members.';
const SMARTGEN_FORMAT = 'Reply with JSON only, in this shape, so the app can file it:\n{"create": [{"type": "project | task | reminder | memory | artifact", "title": "...", "content": "...", "due": "date and time, or empty", "project": "..."}],\n "update": [{"id": "an existing item\'s id", "title": "...", "content": "...", "due": "..."}]}\nThe existing items are listed with their ids. Empty lists when the conversation contains no item.';

async function agent(cfg: Json, system: string, prompt: string, answers: Record<string, string>, tags: Record<string, string>, needKey: string) {
  const st = settings(cfg);
  const body = Object.entries(tags).map(([t, mid]) => `${t}:\n${(answers[mid] || "").slice(0, st.agentChars)}`).join("\n\n");
  const msgs = [{ role: "system", content: system }, { role: "user", content: `User's prompt:\n${prompt}\n\nResponse messages:\n\n${body}` }];
  for (const a of st.agentChain) {
    try {
      const out = parseJson(await callModel(cfg, a, msgs, a === st.primary ? st.agentTokens : st.agentBackupTokens, st.agentTimeout));
      if (out[needKey]) return { agent: a, out };
    } catch {}
  }
  return { agent: null, out: {} as Json };
}

async function runConsensus(cfg: Json, prompt: string, answers: Record<string, string>) {
  const st = settings(cfg);
  const ids = Object.keys(answers);
  const tags: Record<string, string> = Object.fromEntries(ids.map((m, i) => [`R${i + 1}`, m]));
  const [a1, a2] = await Promise.all([
    agent(cfg, st.agentPrompt + "\n\n" + AGENT_FORMAT, prompt, answers, tags, "summaries"),
    agent(cfg, st.chainPrompt + "\n\n" + CHAIN_FORMAT, prompt, answers, tags, "chains"),
  ]);
  const out = a1.out;
  const summaries: Record<string, string> = {};
  for (const [t, v] of Object.entries(out.summaries || {})) if (tags[t] && String(v).trim()) summaries[tags[t]] = plain(v);
  if (!Object.keys(summaries).length) return null;
  let groups: string[][] = ((out.groups || []) as Json[]).map((g) => (g as string[]).filter((t) => tags[t]).map((t) => tags[t])).filter((g) => g.length);
  const seen = new Set(groups.flat());
  groups.push(...Object.keys(summaries).filter((m) => !seen.has(m)).map((m) => [m]));
  groups.sort((a, b) => b.length - a.length);
  const chains: Record<string, number> = {};
  for (const [t, v] of Object.entries(a2.out.chains || {})) {
    const n = parseInt(String(v), 10);
    if (tags[t] && Number.isFinite(n)) chains[tags[t]] = n;
  }
  const win = groups[0] || [];
  const consensus = plain(out.consensus_summary || (win[0] ? summaries[win[0]] : ""));
  return {
    agent: a1.agent, need: out.need || "", essences: summaries, lines: { ...summaries }, chains,
    consensus_chain: Math.max(0, ...win.map((m) => chains[m] || 0)), groups, summary: consensus,
    score: `${win.length}/${ids.length}`, dissent: groups.slice(1).filter((g) => summaries[g[0]]).map((g) => summaries[g[0]]),
    tie_basis: "",
  };
}

// ---------------------------------------------------------------- files (R2, one folder per account)
const SOURCES = ["uploaded", "generated", "downloaded"];
const KINDS: Record<string, string[]> = {
  image: [".png", ".jpg", ".jpeg", ".gif", ".webp", ".bmp", ".svg"],
  video: [".mp4", ".webm", ".mov", ".m4v", ".mkv"],
  audio: [".mp3", ".wav", ".m4a", ".ogg", ".flac", ".aac"],
  pdf: [".pdf"],
  doc: [".docx", ".doc", ".odt", ".rtf", ".xlsx", ".xls", ".pptx", ".ppt"],
};
const TEXT_EXT = [".txt", ".md", ".csv", ".json", ".xml", ".yaml", ".yml", ".html", ".htm", ".py", ".dart", ".js", ".ts", ".css", ".log", ".ini", ".toml", ".sql", ".sh"];
const extOf = (n: string) => (n.match(/\.[^.\/]+$/)?.[0] || "").toLowerCase();
function kindOf(n: string) {
  const e = extOf(n);
  for (const [k, v] of Object.entries(KINDS)) if (v.includes(e)) return k;
  return TEXT_EXT.includes(e) ? "text" : "file";
}
const MIME: Record<string, string> = {
  ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".gif": "image/gif", ".webp": "image/webp", ".svg": "image/svg+xml",
  ".mp4": "video/mp4", ".webm": "video/webm", ".mov": "video/quicktime", ".mp3": "audio/mpeg", ".wav": "audio/wav", ".m4a": "audio/mp4",
  ".ogg": "audio/ogg", ".pdf": "application/pdf", ".md": "text/markdown; charset=utf-8", ".txt": "text/plain; charset=utf-8",
  ".csv": "text/csv; charset=utf-8", ".json": "application/json", ".html": "text/html; charset=utf-8", ".htm": "text/html; charset=utf-8",
  ".docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
};
const mimeOf = (n: string) => MIME[extOf(n)] || (kindOf(n) === "text" ? "text/plain; charset=utf-8" : "application/octet-stream");
const safeName = (n: string) => (String(n).replace(/\\/g, "/").split("/").pop() || "file").trim().replace(/[<>:"/\\|?*\x00-\x1f]/g, "_").slice(0, 120) || "file";
const fileKey = (acct: string, source: string, name: string) => `f/${acct}/${source}/${name}`;
const fileUrl = (acct: string, source: string, name: string) => `/files/${acct}/${source}/${encodeURIComponent(name)}`;

async function uniqueName(env: Env, acct: string, source: string, name: string) {
  const s = safeName(name);
  const e = extOf(s);
  const base = e ? s.slice(0, -e.length) : s;
  let cand = s;
  for (let i = 2; await env.FILES.head(fileKey(acct, source, cand)); i++) cand = `${base} (${i})${e}`;
  return cand;
}

async function putFile(env: Env, acct: string, source: string, name: string, data: ArrayBuffer | Uint8Array | string, model = "") {
  const n = await uniqueName(env, acct, source, name);
  await env.FILES.put(fileKey(acct, source, n), data, {
    httpMetadata: { contentType: mimeOf(n) },
    customMetadata: model ? { model } : {},
  });
  return n;
}

const b64ToBytes = (b64: string) => Uint8Array.from(atob(b64.replace(/^data:[^,]*,/, "")), (c) => c.charCodeAt(0));

async function attachmentText(env: Env, acct: string, names: string[], limit = 6000) {
  const parts: string[] = [];
  for (const n of names || []) {
    const name = String(n).replace(/^uploaded\//, "");
    const o = await env.FILES.get(fileKey(acct, "uploaded", safeName(name)));
    if (!o) continue;
    if (kindOf(name) === "text") parts.push(`--- ${name} ---\n${(await o.text()).slice(0, limit)}`);
    else parts.push(`--- ${name} --- (attached; its contents are not text)`);
  }
  return parts.length ? "Attached files:\n\n" + parts.join("\n\n") : "";
}

// ---------------------------------------------------------------- account: sessions, replies, history, Smart Gen
type Job = Json;

export class Account extends DurableObject<Env> {
  jobs = new Map<string, Job>();
  replies = new Map<string, Json>();
  acct = "";

  async history(): Promise<Job[]> {
    const ids: string[] = (await this.ctx.storage.get("hist")) || [];
    const got = await this.ctx.storage.get<Job>(ids.map((i) => "s:" + i));
    return ids.map((i) => got.get("s:" + i)).filter(Boolean) as Job[];
  }

  async saveSession(job: Job) {
    const cfg = await loadConfig(this.env);
    const keep = settings(cfg).historyKept;
    const entry: Job = {};
    for (const k of ["id", "prompt", "mode", "created", "models", "results", "consensus", "sources"]) entry[k] = job[k];
    let ids: string[] = (await this.ctx.storage.get("hist")) || [];
    ids = [job.id, ...ids.filter((i) => i !== job.id)];
    const dropped = ids.slice(keep);
    ids = ids.slice(0, keep);
    await this.ctx.storage.put({ ["s:" + job.id]: entry, hist: ids });
    if (dropped.length) await this.ctx.storage.delete(dropped.map((i) => "s:" + i));
  }

  async findJob(id: string): Promise<Job | null> {
    const live = this.jobs.get(id);
    if (live) return live;
    const saved = (await this.ctx.storage.get<Job>("s:" + id)) || (await this.ctx.storage.get<Job>("j:" + id));
    if (saved && saved.status === "running") {
      // its work stopped with a restart: what arrived stays, the rest is marked unanswered
      for (const r of Object.values<Json>(saved.results || {})) if (r.status === "pending") Object.assign(r, { status: "error", error: "interrupted" });
      Object.assign(saved, { status: "done", stage: "done" });
      await this.ctx.storage.put("j:" + id, saved);
    }
    return saved || null;
  }

  async stage(job: Job, stage: string) {
    job.stage = stage;
    await this.ctx.storage.put("j:" + job.id, job).catch(() => {});
  }

  async fetch(req: Request): Promise<Response> {
    const url = new URL(req.url);
    const p = url.pathname;
    this.acct = req.headers.get("X-Collider-Account-Resolved") || "guest";
    const body = async () => (req.method === "POST" ? ((await req.json().catch(() => ({}))) as Json) : {});

    if (p === "/api/ask" && req.method === "POST") return json({ id: (await this.newJob(await body())).id });
    if (p.startsWith("/api/stream/r/")) return this.sse(async () => this.replies.get(p.split("/").pop()!) || null);
    if (p.startsWith("/api/stream/")) {
      const id = p.split("/").pop()!;
      return this.sse(async () => this.findJob(id));
    }
    if (p.startsWith("/api/job/")) {
      const j = await this.findJob(p.split("/").pop()!);
      return j ? json({ ...j, status: j.status || "done", stage: j.stage || "done" }) : json({ error: "not found" }, 404);
    }
    if (p === "/api/jobs") {
      return json([...this.jobs.values()].map((j) => ({ id: j.id, stage: j.stage, status: j.status, save: j.save,
        results: Object.fromEntries(Object.entries(j.results).map(([m, r]: any) => [m, r.status])) })));
    }
    if (p === "/api/reply/start" && req.method === "POST") {
      const b = await body();
      const rid = hex();
      const rec: Json = { id: rid, status: "running", text: "", line: "", messages: [] };
      this.replies.set(rid, rec);
      this.ctx.waitUntil(this.reply(b, (text) => (rec.text = text))
        .then((out) => Object.assign(rec, out, { status: out.text ? "done" : "error" }))
        .catch((e) => Object.assign(rec, { status: "error", error: String(e?.message || e).slice(0, 200) })));
      return json({ id: rid });
    }
    if (p.startsWith("/api/reply/")) {
      const rec = this.replies.get(p.split("/").pop()!);
      return rec ? json(rec) : json({ error: "not found" }, 404);
    }
    if (p === "/api/reply" && req.method === "POST") return json(await this.reply(await body()));
    if (p === "/api/history") return json({ sessions: await this.history() });
    if (p === "/api/smartgen") return json({ cards: (await this.ctx.storage.get("smartgen")) || [] });
    // The account's own stars for each model, kept with the account.
    if (p === "/api/ratings" && req.method === "GET") return json({ ratings: (await this.ctx.storage.get("ratings")) || {} });
    if (p === "/api/ratings" && req.method === "POST") {
      const b: Json = await req.json().catch(() => ({}));
      const ratings: Json = (await this.ctx.storage.get("ratings")) || {};
      const stars = Math.round(Number(b.stars));
      if (!b.model) return json({ error: "no model" }, 400);
      if (stars >= 1 && stars <= 5) ratings[String(b.model)] = stars;
      else delete ratings[String(b.model)];
      await this.ctx.storage.put("ratings", ratings);
      return json({ ratings });
    }
    return json({ error: "unknown" }, 404);
  }

  sse(get: () => Promise<Json | null>): Response {
    const { readable, writable } = new TransformStream();
    const w = writable.getWriter();
    const enc = new TextEncoder();
    (async () => {
      let last = "";
      const until = Date.now() + 900_000;
      try {
        while (Date.now() < until) {
          const o = await get();
          if (!o) {
            await w.write(enc.encode("event: gone\ndata: {}\n\n"));
            break;
          }
          const s = JSON.stringify(o);
          if (s !== last) {
            await w.write(enc.encode("data: " + s + "\n\n"));
            last = s;
          }
          if (["done", "error"].includes(o.status || "done")) {
            await w.write(enc.encode("event: end\ndata: {}\n\n"));
            break;
          }
          await sleep(100);
        }
      } catch {}
      try {
        await w.close();
      } catch {}
    })();
    return new Response(readable, { headers: { "Content-Type": "text/event-stream", "Cache-Control": "no-store", ...CORS } });
  }

  async newJob(b: Json): Promise<Job> {
    const cfg = await loadConfig(this.env);
    const ids = new Set(roster(cfg).map((m) => m.id));
    const st = settings(cfg);
    let models: string[] = ((b.models || []) as string[]).filter((m) => ids.has(m));
    if (!models.length) models = [roster(cfg)[0]?.id].filter(Boolean);
    const sid = String(b.session_id || "").trim();
    const prior = sid ? await this.findJob(sid) : null;
    const priorThreads: Record<string, Msg[]> = {};
    if (prior) {
      for (const [m, r] of Object.entries<Json>(prior.results || {})) {
        if (r.messages?.length) priorThreads[m] = [...r.messages];
        else if (r.text) priorThreads[m] = [{ role: "user", content: prior.prompt || "" }, { role: "assistant", content: r.text }];
      }
    }
    const prompt = String(b.prompt || "").trim();
    const job: Job = {
      id: prior ? prior.id : hex(), prompt, mode: b.mode || "chat", created: now(), models, status: "running", stage: "queued",
      sources: [],
      results: Object.fromEntries(models.map((m) => [m, { status: "pending", text: "", essence: "", line: "",
        messages: sanitizeMessages([...(priorThreads[m] || []), { role: "user", content: prompt }]) }])),
      consensus: { summary: "", score: "", dissent: [] },
      save: b.autosave !== false, incognito: !!b.incognito,
      attachments: ((b.attachments || []) as Json[]).map(String).slice(0, st.attachmentsMax),
    };
    this.jobs.set(job.id, job);
    this.ctx.waitUntil(this.runJob(job, priorThreads).catch((e) => Object.assign(job, { status: "done", stage: "done", error: String(e) })));
    return job;
  }

  async runJob(job: Job, priorThreads: Record<string, Msg[]>) {
    const cfg = await loadConfig(this.env);
    const st = settings(cfg);
    const { prompt, mode } = job;
    const search = st.search(mode);
    await this.stage(job, "queued");
    if (search && rowsOf(cfg).some(isSearch)) {
      await this.stage(job, "searching");
      job.queries = [prompt];
      job.sources = await searchOnce(cfg, prompt, search[0], search[1], st.sourceChars(mode), st.searchTimeout);
    }
    await this.stage(job, "answering");
    const system = st.depth(mode);
    const src = sourcesBlock(job.sources);
    const attached = await attachmentText(this.env, this.acct, job.attachments);
    const asked = prompt + (attached ? "\n\n" + attached : "");

    const one = async (mid: string) => {
      const t0 = Date.now();
      const hist = priorThreads[mid] || [];
      const msgs = [{ role: "system", content: ownSystem(cfg, mid) + system + (src ? "\n\n" + src : "") }, ...hist, { role: "user", content: asked }];
      const r = job.results[mid];
      try {
        const text = (await streamModel(cfg, mid, msgs, st.maxTokens(mode), (s) => {
          if (r.status === "pending") r.text = draftClean(s).trim();
        })).trim();
        Object.assign(r, { status: "done", text, line: "", ms: Date.now() - t0,
          messages: sanitizeMessages([...hist, { role: "user", content: prompt }, { role: "assistant", content: text }]) });
        delete r.error;
      } catch (e: any) {
        Object.assign(r, { status: "error", text: "", error: String(e?.message || e), ms: Date.now() - t0,
          messages: sanitizeMessages([...hist, { role: "user", content: prompt }]) });
      }
    };
    await Promise.race([Promise.all(job.models.map(one)), sleep(st.deadline(mode) * 1000)]);
    for (const r of Object.values<Json>(job.results)) if (r.status === "pending") Object.assign(r, { status: "error", error: "no answer in time" });
    const answers: Record<string, string> = {};
    for (const [m, r] of Object.entries<Json>(job.results)) if (r.status === "done" && r.text) answers[m] = r.text;
    await this.stage(job, "consensus");
    const cons: Json = Object.keys(answers).length ? await runConsensus(cfg, prompt, answers).catch(() => null) : null;
    if (cons) {
      for (const [mid, e] of Object.entries(cons.essences)) job.results[mid].essence = e;
      for (const [mid, e] of Object.entries(cons.lines || {})) if (job.results[mid]) job.results[mid].line = e;
      delete cons.lines;
      cons.line = cons.summary || "";
      job.consensus = cons;
    } else {
      job.consensus = { summary: "", score: "", dissent: [] };
    }
    if ((mode === "research" || mode === "deep") && !job.incognito) await this.saveReports(cfg, job);
    job.status = "done";
    await this.stage(job, "done");
    if (job.save && !job.incognito) {
      await this.saveSession(job);
      await this.smartgenAgent(cfg, job).catch(() => {});
    }
  }

  async saveReports(cfg: Json, job: Job) {
    const kind = job.mode === "deep" ? "Deep Research" : "Research";
    const words = job.prompt.replace(/[^\w\s-]/g, " ").split(/\s+/).filter(Boolean).slice(0, 8).join(" ") || kind;
    const label = (m: string) => roster(cfg).find((x) => x.id === m)?.label || m;
    const list = (job.sources as Source[]).map((s, i) => `${i + 1}. [${s.title || s.url}](${s.url})`).join("\n");
    for (const [mid, r] of Object.entries<Json>(job.results)) {
      if (r.status !== "done" || !r.text) continue;
      const text = r.text.trim() + (list ? "\n\n## Sources\n\n" + list : "") + "\n";
      r.file = await putFile(this.env, this.acct, "generated", `${kind} - ${words} - ${label(mid)}.md`, text, label(mid)).catch(() => undefined);
    }
  }

  async smartgenAgent(cfg: Json, job: Job) {
    const st = settings(cfg);
    const label = (m: string) => roster(cfg).find((x) => x.id === m)?.label || m;
    let items: Json[] = (await this.ctx.storage.get("smartgen")) || [];
    const said = Object.entries<Json>(job.results).filter(([, r]) => r.status === "done" && r.text)
      .map(([m, r]) => `${label(m)}:\n${r.text.slice(0, st.agentChars)}`).join("\n\n");
    const have = items.slice(0, st.smartgenKept).map((c) => `- ${c.id}: ${c.type || "card"} | ${c.project || ""} | ${c.title || ""}`).join("\n");
    const msgs = [{ role: "system", content: st.smartgenPrompt + "\n\n" + SMARTGEN_FORMAT },
      { role: "user", content: `Existing items:\n${have || "(none)"}\n\nUser's message:\n${job.prompt}\n\nResponses:\n\n${said}` }];
    for (const a of st.agentChain) {
      try {
        const out = parseJson(await callModel(cfg, a, msgs, st.agentTokens, st.agentTimeout));
        let changed = false;
        ((out.create || []) as Json[]).forEach((it, i) => {
          const title = String(it.title || "").trim();
          if (!title) return;
          items.unshift({ id: `sg_${job.id}_${i}`, session_id: job.id, type: String(it.type || "task").trim().toLowerCase(), list: "Active",
            title, content: String(it.content || "").trim(), due: String(it.due || "").trim(), project: String(it.project || "").trim(),
            prompt: job.prompt, mode: job.mode, created: now() });
          changed = true;
        });
        for (const it of (out.update || []) as Json[]) {
          for (const c of items) {
            if (c.id !== it.id) continue;
            for (const k of ["title", "content", "due"]) if (String(it[k] || "").trim()) c[k] = String(it[k]).trim();
            changed = true;
          }
        }
        if (changed) await this.ctx.storage.put("smartgen", items.slice(0, st.smartgenKept));
        return;
      } catch {}
    }
  }

  async reply(b: Json, onDraft?: (text: string) => void) {
    const cfg = await loadConfig(this.env);
    const st = settings(cfg);
    const mid = String(b.model || "");
    const raw = sanitizeMessages(b.messages || []);
    const msgs: Msg[] = [{ role: "system", content: ownSystem(cfg, mid) + st.depth(b.mode || "chat") }, ...raw.map((m) => ({ ...m }))];
    const attached = await attachmentText(this.env, this.acct, b.attachments || []);
    if (attached && msgs[msgs.length - 1]?.role === "user") msgs[msgs.length - 1].content += "\n\n" + attached;
    const text = (await streamModel(cfg, mid, msgs, st.replyTokens, onDraft ? (s) => onDraft(draftClean(s).trim()) : undefined)).trim();
    const asked = [...raw].reverse().find((m) => m.role === "user")?.content || "";
    const c: Json = text ? await runConsensus(cfg, asked, { [mid]: text }).catch(() => null) : null;
    const line = c?.lines?.[mid] || essenceOf(text);
    const thread = sanitizeMessages([...raw, { role: "assistant", content: text }]);
    const jid = String(b.job_id || b.session_id || "").trim();
    const target = jid ? await this.findJob(jid) : null;
    if (target && target.results?.[mid]) {
      Object.assign(target.results[mid], { status: "done", text, line, essence: line, messages: thread });
      delete target.results[mid].error;
      this.jobs.set(target.id, target);
      if (target.save !== false && !target.incognito) await this.saveSession(target);
    }
    return { ok: true, text, essence: line, line, messages: thread };
  }
}

// ---------------------------------------------------------------- shared: Discover feed and Enterprise leads
const IM_DEFAULTS = {
  image_provider_priority_order: ["Cloudflare", "NVIDIA", "fal"],
  cloudflare_flux_model_id: "@cf/black-forest-labs/flux-2-klein-4b",
  nvidia_flux_model_id: "black-forest-labs/flux.1-dev",
  fal_image_model_id: "xai/grok-imagine-image/v2.0/text-to-image",
  default_images_per_prompt_count: 4,
  default_image_aspect_ratio: "9:16",
  fal_image_resolution_tier: "2k",
  fal_image_quality_tier: "medium",
  max_image_generation_wait_timeout_seconds: 600,
  // Video and Music run on fal; each id is one of fal's published endpoints (fal.ai/models).
  fal_video_model_ids: ["kling/v4/text-to-video", "google/gemini-omni-flash/v1.2/text-to-video", "blackforestlabs/flux-3-max/text-to-video", "bytedance/seedance-2.5/us/text-to-video"],
  fal_music_model_ids: ["elevenlabs/music/v2.5", "google/lyria-3.5", "fal-ai/minimax-music/v2.6", "fal-ai/stable-audio-3/medium/text-to-audio"],
  max_video_generation_wait_timeout_seconds: 900,
};
const IM_LABELS: Record<string, string> = {
  "@cf/black-forest-labs/flux-2-klein-4b": "FLUX.2 Klein 4B",
  "@cf/black-forest-labs/flux-2-klein-9b": "FLUX.2 Klein 9B",
  "@cf/black-forest-labs/flux-2-dev": "FLUX.2 Dev",
  "@cf/black-forest-labs/flux-1-schnell": "FLUX.1 Schnell",
  "black-forest-labs/flux.1-dev": "FLUX.1 Dev",
  "xai/grok-imagine-image/v2.0/text-to-image": "FLUX / Studio 2K",
};
const CF_SIZE: Record<string, [number, number]> = { "9:16": [1152, 2048], "16:9": [2048, 1152], "1:1": [2048, 2048], "3:4": [1536, 2048], "4:3": [2048, 1536] };
const NV_SIZE: Record<string, [number, number]> = { "9:16": [768, 1344], "16:9": [1344, 768], "1:1": [1024, 1024], "3:4": [896, 1152], "4:3": [1152, 896] };
const imLabel = (m: string) => {
  const [p, ...rest] = m.split(":");
  const id = ["Cloudflare", "NVIDIA", "fal"].includes(p) ? rest.join(":") : m;
  return IM_LABELS[id] || id.split("/").pop() || id;
};
const imSettings = (cfg: Json) => ({ ...IM_DEFAULTS, ...(cfg.discover_market_image_generation || {}) });
const imRows = (cfg: Json, provider: string) =>
  provider === "Cloudflare" ? rowsOf(cfg).filter(isPictures)
    : provider === "fal" ? rowsOf(cfg).filter(isFal)
      : provider === "NVIDIA" ? rowsOf(cfg).filter((r) => ep(r).includes("integrate.api.nvidia.com")) : [];

async function imModels(cfg: Json) {
  const s = imSettings(cfg);
  const out: Json[] = [];
  for (const p of s.image_provider_priority_order as string[]) {
    const rs = imRows(cfg, p);
    if (!rs.length) continue;
    const ids = p === "Cloudflare" ? (modelsOf(rs[0]).length ? modelsOf(rs[0]) : [s.cloudflare_flux_model_id])
      : p === "NVIDIA" ? [s.nvidia_flux_model_id] : [s.fal_image_model_id];
    for (const m of ids as string[]) {
      const meta = p === "fal" ? await falMeta(m) : null;
      out.push({ id: `${p}:${m}`, label: meta?.label || imLabel(m), provider: p, kind: "image", desc: meta?.desc || "",
        creator: meta?.creator || (m.includes("black-forest-labs") ? "Black Forest Labs" : p) });
    }
  }
  if (imRows(cfg, "fal").length) {
    for (const [kind, key] of [["video", "fal_video_model_ids"], ["music", "fal_music_model_ids"]] as const) {
      const ids = ((s as Json)[key] || []) as string[];
      const metas = await Promise.all(ids.map((m) => falMeta(m)));
      ids.forEach((m, i) => out.push({ id: `fal:${m}`, label: metas[i]?.label || m.split("/").slice(-2).join(" "), provider: "fal", kind,
        desc: metas[i]?.desc || "", creator: metas[i]?.creator || makerOf(m) }));
    }
  }
  return out;
}

export class Hub extends DurableObject<Env> {
  async fetch(req: Request): Promise<Response> {
    const p = new URL(req.url).pathname;
    const acct = req.headers.get("X-Collider-Account-Resolved") || "guest";
    if (p === "/api/imagine" && req.method === "GET") {
      const cfg = await loadConfig(this.env);
      const all: Json[] = (await this.ctx.storage.get("imagine")) || [];
      // ?mine=1: only what this account made (its own generations); otherwise the shared Discover feed.
      const items = new URL(req.url).searchParams.get("mine") ? all.filter((it) => it.account === acct) : all;
      return json({ items, models: await imModels(cfg) });
    }
    if (p === "/api/imagine" && req.method === "POST") {
      const b: Json = await req.json().catch(() => ({}));
      return this.imagineStart(acct, b);
    }
    if (p === "/api/enterprise" && req.method === "POST") return this.enterprise(await req.json().catch(() => ({})));
    return json({ error: "unknown" }, 404);
  }

  async update(id: string, changes: Json) {
    const items: Json[] = (await this.ctx.storage.get("imagine")) || [];
    for (const it of items) if (it.id === id) Object.assign(it, changes);
    await this.ctx.storage.put("imagine", items);
  }

  async imagineStart(acct: string, b: Json): Promise<Response> {
    let items: Json[] = (await this.ctx.storage.get("imagine")) || [];
    if (b.replace) items = items.filter((it) => it.id !== b.replace);
    const text = String(b.text || "").trim();
    if (!text) return json({ error: "no words" }, 500);
    const kind = ["video", "music"].includes(b.kind) ? b.kind : "image";
    const item: Json = { id: hex(), kind, text, status: "making", created: now(), from: b.from ?? null, media: [],
      model: b.model || "", references: b.references || [], aspect: b.aspect || "", count: Number(b.count || 0), account: acct };
    items.unshift(item);
    await this.ctx.storage.put("imagine", items.slice(0, 500));
    this.ctx.waitUntil(this.imagineRun(acct, item));
    return json(item);
  }

  async imagineRun(acct: string, item: Json) {
    const cfg = await loadConfig(this.env);
    const s = imSettings(cfg);
    if (item.kind === "video" || item.kind === "music") {
      try {
        const got = await this.falMedia(cfg, s, item);
        await this.update(item.id, { status: "done", media: [got], model: item.model, label: got.label });
      } catch (e: any) {
        await this.update(item.id, { status: "failed", error: String(e?.message || e).slice(0, 200) });
      }
      return;
    }
    const chosen: string = item.model || "";
    const order = [...(chosen ? [chosen] : []), ...(s.image_provider_priority_order as string[]).filter((p) => !chosen.startsWith(p + ":")).map((p) => p + ":")];
    let last = "";
    for (const choice of order) {
      const [provider, ...rest] = choice.split(":");
      try {
        const got = await this.pictures(cfg, s, provider, rest.join(":"), item, acct);
        if (!got) continue;
        const model = `${provider}:${got.model}`;
        const stem = item.text.replace(/[^\w\- ]/g, "").slice(0, 48).trim() || "Picture";
        const media: Json[] = [];
        for (let n = 0; n < got.found.length; n++) {
          const f = got.found[n];
          const name = await putFile(this.env, acct, "generated", `${stem}${n === 0 ? "" : " " + (n + 1)}${f.ext}`, f.data, imLabel(model));
          media.push({ name, url: fileUrl(acct, "generated", name), remote: f.remote, kind: "image", width: f.w, height: f.h });
        }
        if (!media.length) continue;
        await this.update(item.id, { status: "done", media, model, label: imLabel(model) });
        return;
      } catch (e: any) {
        last = `${provider}: ${String(e?.message || e).slice(0, 120)}`;
      }
    }
    await this.update(item.id, { status: "failed", error: last || "no provider" });
  }

  async refs(acct: string, item: Json): Promise<string[]> {
    const out: string[] = [];
    for (const ref of item.references || []) {
      const [src, ...rest] = String(ref).split("/");
      const o = await this.env.FILES.get(fileKey(acct, src, safeName(rest.join("/"))));
      if (!o) continue;
      const bytes = new Uint8Array(await o.arrayBuffer());
      let bin = "";
      for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
      out.push(btoa(bin));
    }
    return out;
  }

  async pictures(cfg: Json, s: Json, provider: string, model: string, item: Json, acct: string) {
    const n = Math.max(1, Math.min(Number(item.count || s.default_images_per_prompt_count), 8));
    const aspect = item.aspect || s.default_image_aspect_ratio;
    type Pic = { data: ArrayBuffer | Uint8Array; ext: string; w: number; h: number; remote: string };
    const some = async (one: () => Promise<Pic>) => {
      const r = await Promise.allSettled(Array.from({ length: n }, one));
      const ok = r.filter((x) => x.status === "fulfilled").map((x) => (x as PromiseFulfilledResult<Pic>).value);
      if (!ok.length) throw (r[0] as PromiseRejectedResult).reason;
      return ok;
    };
    const rows = imRows(cfg, provider);
    if (!rows.length) return null;
    const row = rows[Math.floor(Math.random() * rows.length)];
    if (provider === "Cloudflare") {
      model = model || s.cloudflare_flux_model_id;
      const [w, h] = CF_SIZE[aspect] || CF_SIZE["9:16"];
      const references = await this.refs(acct, item);
      const found = await some(async () => {
        const r = await fetch(row.api_endpoint_url, { method: "POST",
          headers: { "Content-Type": "application/json", Authorization: "Key " + row.api_key, "User-Agent": "Collider/1.0" },
          body: JSON.stringify({ model, prompt: item.text, width: w, height: h, seed: 1 + Math.floor(Math.random() * 2 ** 31 - 2), references }) });
        if (!r.ok) throw new Error(`${r.status} ${(await r.text()).slice(0, 160)}`);
        return { data: await r.arrayBuffer(), ext: (r.headers.get("Content-Type") || "").includes("jpeg") ? ".jpg" : ".png", w, h, remote: "" };
      });
      return { found, model };
    }
    if (provider === "NVIDIA") {
      model = model || s.nvidia_flux_model_id;
      const [w, h] = NV_SIZE[aspect] || NV_SIZE["9:16"];
      const found = await some(async () => {
        const r = await fetch("https://ai.api.nvidia.com/v1/genai/" + model, { method: "POST",
          headers: { "Content-Type": "application/json", Accept: "application/json", Authorization: "Bearer " + row.api_key },
          body: JSON.stringify({ prompt: item.text, mode: "base", cfg_scale: 3.5, width: w, height: h, seed: 1 + Math.floor(Math.random() * 2 ** 31 - 2), steps: 50 }) });
        if (!r.ok) throw new Error(`HTTP ${r.status}`);
        const art = ((await r.json()) as Json).artifacts?.[0] || {};
        if (art.finishReason && art.finishReason !== "SUCCESS") throw new Error(art.finishReason);
        return { data: b64ToBytes(art.base64), ext: ".jpg", w, h, remote: "" };
      });
      return { found, model };
    }
    if (provider === "fal") {
      model = model || s.fal_image_model_id;
      const call = async (method: string, u: string, b?: Json) => {
        const r = await fetch(u, { method, headers: { Authorization: "Key " + row.api_key, "Content-Type": "application/json", Accept: "application/json" },
          body: b === undefined ? undefined : JSON.stringify(b) });
        if (!r.ok) throw new Error(`HTTP ${r.status} ${(await r.text()).slice(0, 200)}`);
        return (await r.json()) as Json;
      };
      const q = "https://queue.fal.run/";
      const job = await call("POST", q + model, { prompt: item.text, num_images: n, resolution: s.fal_image_resolution_tier,
        quality: s.fal_image_quality_tier, aspect_ratio: aspect, output_format: "png" });
      const statusUrl = job.status_url || `${q}${model}/requests/${job.request_id}/status`;
      const resultUrl = job.response_url || `${q}${model}/requests/${job.request_id}`;
      const giveUp = Date.now() + Number(s.max_image_generation_wait_timeout_seconds) * 1000;
      while (true) {
        const st = await call("GET", statusUrl);
        if (st.status === "COMPLETED") break;
        if (["FAILED", "ERROR"].includes(st.status) || Date.now() > giveUp) throw new Error(st.status || "timeout");
        await sleep(2000);
      }
      const out = await call("GET", resultUrl);
      const found: Pic[] = [];
      for (const i of (out.images || []) as Json[]) {
        if (!i.url) continue;
        const r = await fetch(i.url);
        found.push({ data: await r.arrayBuffer(), ext: extOf(String(i.url).split("?")[0]) || ".png", w: i.width, h: i.height, remote: i.url });
      }
      return { found, model };
    }
    return null;
  }

  // One video or one piece of music from fal. The request carries only what that endpoint publishes in its own
  // schema: the words, the shape when it takes one, its highest resolution up to 2K, and its own sound when offered.
  async falMedia(cfg: Json, s: Json, item: Json) {
    const rows = imRows(cfg, "fal");
    if (!rows.length) throw new Error("no fal provider row");
    const row = rows[Math.floor(Math.random() * rows.length)];
    const list = (item.kind === "video" ? s.fal_video_model_ids : s.fal_music_model_ids) as string[];
    const endpoint = String(item.model || "").replace(/^fal:/, "") || list[0];
    if (!endpoint) throw new Error("no model");
    const meta = await falMeta(endpoint, true);
    const comps: Json = meta?.schema?.components?.schemas || {};
    const inKey = Object.keys(comps).find((k) => /Input$/.test(k) && comps[k].properties?.prompt);
    const props: Json = inKey ? comps[inKey].properties : { prompt: {} };
    const enumOf = (k: string): string[] => (props[k]?.enum as string[]) || [];
    const body: Json = { prompt: item.text };
    const aspect = item.aspect || s.default_image_aspect_ratio;
    if (props.aspect_ratio && (!enumOf("aspect_ratio").length || enumOf("aspect_ratio").includes(aspect))) body.aspect_ratio = aspect;
    if (props.resolution) {
      const r = ["2K", "2k", "1440p", "1080p", "720p"].find((w) => enumOf("resolution").includes(w));
      if (r) body.resolution = r;
    }
    if (props.generate_audio) body.generate_audio = true;
    if (props.output_format && enumOf("output_format").includes("mp3_48000_320")) body.output_format = "mp3_48000_320";
    const call = async (method: string, u: string, b?: Json) => {
      const r = await fetch(u, { method, headers: { Authorization: "Key " + row.api_key, "Content-Type": "application/json", Accept: "application/json" },
        body: b === undefined ? undefined : JSON.stringify(b) });
      if (!r.ok) throw new Error(`HTTP ${r.status} ${(await r.text()).slice(0, 200)}`);
      return (await r.json()) as Json;
    };
    const q = "https://queue.fal.run/";
    const job = await call("POST", q + endpoint, body);
    const statusUrl = job.status_url || `${q}${endpoint}/requests/${job.request_id}/status`;
    const resultUrl = job.response_url || `${q}${endpoint}/requests/${job.request_id}`;
    const giveUp = Date.now() + Number(s.max_video_generation_wait_timeout_seconds) * 1000;
    while (true) {
      const st = await call("GET", statusUrl);
      if (st.status === "COMPLETED") break;
      if (["FAILED", "ERROR"].includes(st.status) || Date.now() > giveUp) throw new Error(st.status || "timeout");
      await sleep(3000);
    }
    const out = await call("GET", resultUrl);
    const file: Json = out.video || out.audio || out.audio_file || (out.videos || out.audios || [])[0];
    if (!file?.url) throw new Error("no file in the result");
    const r = await fetch(file.url);
    const ct = r.headers.get("Content-Type") || file.content_type || "";
    const ext = extOf(String(file.url).split("?")[0]) || (ct.includes("mp4") ? ".mp4" : ct.includes("wav") ? ".wav" : item.kind === "video" ? ".mp4" : ".mp3");
    const label = meta?.label || endpoint;
    const acct = String(item.account || "guest");
    const stem = item.text.replace(/[^\w\- ]/g, "").slice(0, 48).trim() || (item.kind === "video" ? "Video" : "Music");
    const name = await putFile(this.env, acct, "generated", `${stem}${ext}`, await r.arrayBuffer(), label);
    return { name, url: fileUrl(acct, "generated", name), remote: file.url, kind: item.kind === "video" ? "video" : "audio",
      width: file.width, height: file.height, label };
  }

  async enterprise(b: Json): Promise<Response> {
    const lead = { name: String(b.name || "").trim(), email: String(b.email || "").trim(), company: String(b.company || "").trim(),
      message: String(b.message || "").trim(), at: new Date().toISOString() };
    if (!lead.name || !lead.email.includes("@") || !lead.message) return json({ ok: false, error: "missing fields" }, 400);
    const leads: Json[] = (await this.ctx.storage.get("leads")) || [];
    leads.unshift(lead);
    await this.ctx.storage.put("leads", leads.slice(0, 1000));
    const cfg = await loadConfig(this.env);
    const mail = rowsOf(cfg).find(isMail);
    const owner = this.env.OWNER_EMAIL || "";
    if (!mail || !owner) return json({ ok: false, error: "mail sender not configured" }, 503);
    const from = modelsOf(mail)[0] || "Collider <onboarding@resend.dev>";
    const esc = (s: string) => s.replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" }[c]!));
    const summary = `<p><b>${esc(lead.name)}</b>${lead.company ? " · " + esc(lead.company) : ""}<br>${esc(lead.email)}</p><p>${esc(lead.message).replace(/\n/g, "<br>")}</p>`;
    const send = (to: string, subject: string, html: string, replyTo?: string) =>
      fetch(mail.api_endpoint_url, { method: "POST", headers: { Authorization: "Bearer " + mail.api_key, "Content-Type": "application/json" },
        body: JSON.stringify({ from, to: [to], subject, html, ...(replyTo ? { reply_to: replyTo } : {}) }) });
    const [a, c] = await Promise.all([
      send(owner, `Collider Enterprise: ${lead.company || lead.name}`, summary, lead.email),
      send(lead.email, "We received your Collider Enterprise request", `<p>Thanks, ${esc(lead.name)}. We received your request and will reply to this address.</p>${summary}`, owner),
    ]);
    return a.ok && c.ok ? json({ ok: true }) : json({ ok: false, error: `mail ${a.status}/${c.status}` }, 502);
  }
}

// ---------------------------------------------------------------- themes (live wallpapers)
const R2_PUBLIC = "https://pub-6263d41408f145baa5b058378744d787.r2.dev/";
const MEDIA_EDGE = "https://collider-media.ebridavid.workers.dev/";
const edge = (u: Json) => (typeof u === "string" && u.startsWith(R2_PUBLIC) ? MEDIA_EDGE + u.slice(R2_PUBLIC.length) : u);

async function themes(cfg: Json, ctx: ExecutionContext): Promise<Json[]> {
  const lts = cfg.live_wallpaper_themes_and_store || {};
  const src = String(lts.theme_catalog_worker_url || "https://collider-themes.ebridavid.workers.dev/").trim();
  const price = String(lts.premium_theme_pack_display_price || "$4.99");
  const perPack = Number(lts.music_tracks_per_theme_pack_count || 5);
  const cacheKey = new Request("https://collider.cache/themes?" + encodeURIComponent(src + price + perPack));
  const hit = await caches.default.match(cacheKey);
  if (hit) return hit.json();
  const listing: Json[] = await (await fetch(src, { headers: { "User-Agent": "Mozilla/5.0 Collider" } })).json();
  const parts: Record<string, Json> = {};
  for (const o of listing) {
    const m = /^(\d{3}) (.+)\.([A-Za-z0-9]+)$/.exec(o.name || "");
    if (!m) continue;
    const t = (parts[m[1]] ||= { title: m[2] });
    if (!(o.kind in t)) t[o.kind] = o;
  }
  const kind = (tags: string[]) => (tags || []).find((x) => !["live wallpaper", "mp4"].includes(x) && !/^\d+p$/.test(x)) || "";
  const nums = Object.keys(parts).sort();
  const songs = nums.filter((n) => parts[n].audio).map((n) => ({ n: +n, title: parts[n].title, url: parts[n].audio.url, k: kind(parts[n].video?.tags) }));
  const seen = new Set<string>();
  const out: Json[] = [];
  for (const num of nums) {
    const t = parts[num];
    const v = t.video;
    if (!v) continue;
    const key = String(v.url);
    if (seen.has(key)) continue;
    seen.add(key);
    const k = kind(v.tags), n = +num;
    const picks = [...songs].sort((a, b) => (+(a.n !== n) - +(b.n !== n)) || (+(a.k !== k) - +(b.k !== k)) || (Math.abs(a.n - n) - Math.abs(b.n - n))).slice(0, perPack);
    out.push({ id: num, name: t.title, video: edge(v.url), poster: t.image ? edge(t.image.url) : null, tags: v.tags || [], price,
      productId: "collider.theme." + num, tracks: picks.map((s) => ({ title: s.title, url: edge(s.url) })) });
  }
  ctx.waitUntil(caches.default.put(cacheKey, new Response(JSON.stringify(out), { headers: { "Cache-Control": "max-age=600" } })));
  return out;
}

// ---------------------------------------------------------------- in-app browser pages (web build)
const UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36";
const UA_MOBILE = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1";
const PAGE_SCRIPT = `<script>(function(){
var REAL=__REAL__,O=location.origin,P=O+'/api/page?url=',F=O+'/api/fetch?url=';
function abs(u){try{return new URL(u,REAL).toString()}catch(e){return u}}
function go(u){location.href=P+encodeURIComponent(abs(u))}
function report(){try{parent.postMessage({collider:'nav',url:REAL,title:document.title||''},'*')}catch(e){}}
report();document.addEventListener('DOMContentLoaded',report);window.addEventListener('load',report);
document.addEventListener('click',function(e){
 if(e.defaultPrevented||e.button)return;
 var a=e.target&&e.target.closest&&e.target.closest('a[href]');if(!a)return;
 var h=a.getAttribute('href');if(!h||/^(javascript|mailto|tel|data|blob):/i.test(h))return;
 if(h.charAt(0)==='#'){e.preventDefault();var t=document.getElementById(h.slice(1))||document.getElementsByName(h.slice(1))[0];if(t)t.scrollIntoView();return}
 var u=abs(h);if(!/^https?:/.test(u))return;
 e.preventDefault();e.stopPropagation();go(u);
},true);
document.addEventListener('submit',function(e){
 var f=e.target,m=(f.getAttribute('method')||'get').toLowerCase(),act=abs(f.getAttribute('action')||REAL);
 e.preventDefault();
 if(m==='get'){var u=new URL(act);u.search='';new FormData(f).forEach(function(v,k){if(typeof v==='string')u.searchParams.append(k,v)});go(u.toString())}
 else{var pf=document.createElement('form');pf.method='post';pf.action=P+encodeURIComponent(act);pf.style.display='none';
  new FormData(f).forEach(function(v,k){if(typeof v==='string'){var i=document.createElement('input');i.type='hidden';i.name=k;i.value=v;pf.appendChild(i)}});
  document.documentElement.appendChild(pf);sub.call(pf)}
},true);
window.open=function(u){if(u)go(u);return null};
var sub=HTMLFormElement.prototype.submit;HTMLFormElement.prototype.submit=function(){var e=new Event('submit',{bubbles:true,cancelable:true});if(this.dispatchEvent(e))sub.call(this)};
['pushState','replaceState'].forEach(function(k){var o=history[k];history[k]=function(s,t){try{return o.call(history,s,t)}catch(e){}}});
function via(u){var a=abs(u);return(/^https?:/.test(a)&&a.indexOf(O)!==0)?F+encodeURIComponent(a):u}
var of=window.fetch;if(of){window.fetch=function(i,n){try{if(typeof i==='string')i=via(i);else if(i&&i.url)i=new Request(via(i.url),i)}catch(e){}return of.call(window,i,n)}}
var oo=XMLHttpRequest.prototype.open;XMLHttpRequest.prototype.open=function(m,u){try{arguments[1]=via(u)}catch(e){}return oo.apply(this,arguments)};
})();</script>`;

function targetOf(url: URL) {
  let u = url.searchParams.get("url") || "";
  if (!/^https?:\/\//.test(u)) u = "https://" + u;
  return u;
}

async function page(req: Request, url: URL): Promise<Response> {
  const target = targetOf(url);
  const mobile = (req.headers.get("Cookie") || "").includes("collider_ua=mobile");
  const html = (s: string) => new Response(s, { headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" } });
  let r: Response;
  try {
    r = await fetch(target, { method: req.method, redirect: "follow",
      headers: { "User-Agent": mobile ? UA_MOBILE : UA, "Accept-Language": "en-US,en;q=0.9",
        "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
        ...(req.method === "POST" ? { "Content-Type": req.headers.get("Content-Type") || "application/x-www-form-urlencoded" } : {}) },
      body: req.method === "POST" ? await req.arrayBuffer() : undefined });
  } catch (e: any) {
    const esc = target.replace(/</g, "&lt;");
    return html(`<html><body style='font:15px system-ui;padding:24px;color:#464652;background:#E1E8EB'><div>${esc}</div><div style='color:#7F7F7F;margin-top:8px'>${String(e?.message || e).slice(0, 160).replace(/</g, "&lt;")}</div><script>try{parent.postMessage({collider:'nav',url:${JSON.stringify(target)},title:''},'*')}catch(e){}</script></body></html>`);
  }
  const ctype = r.headers.get("Content-Type") || "text/html";
  if (!ctype.toLowerCase().includes("html")) return new Response(r.body, { status: r.status, headers: { "Content-Type": ctype } });
  const final = r.url || target;
  let text = await r.text();
  text = text.replace(/<meta[^>]+http-equiv=["']?Content-Security-Policy[^>]*>/gi, "").replace(/<base\b[^>]*>/gi, "");
  text = text.replace(/(http-equiv=["']?refresh["']?[^>]*content=["']\s*\d+\s*;\s*url=)([^"'>]+)/gi,
    (_m, a, b) => a + "/api/page?url=" + encodeURIComponent(new URL(b.trim(), final).toString()));
  const inject = `<base href="${final.replace(/"/g, "%22")}"><style>html{scrollbar-width:none}html::-webkit-scrollbar,body::-webkit-scrollbar{width:0;height:0;display:none}</style>` +
    PAGE_SCRIPT.replace("__REAL__", JSON.stringify(final));
  const m = /<head[^>]*>/i.exec(text);
  return html(m ? text.slice(0, m.index + m[0].length) + inject + text.slice(m.index + m[0].length) : inject + text);
}

async function proxyFetch(req: Request, url: URL): Promise<Response> {
  try {
    const r = await fetch(targetOf(url), { method: req.method, headers: { "User-Agent": UA, ...(req.headers.get("Content-Type") ? { "Content-Type": req.headers.get("Content-Type")! } : {}) },
      body: req.method === "POST" ? await req.arrayBuffer() : undefined });
    return new Response(r.body, { status: r.status, headers: { "Content-Type": r.headers.get("Content-Type") || "application/octet-stream" } });
  } catch (e: any) {
    return new Response(String(e?.message || e).slice(0, 200), { status: 502 });
  }
}

// ---------------------------------------------------------------- the Worker
function accountOf(req: Request, url: URL) {
  const raw = req.headers.get("X-Collider-Account") || url.searchParams.get("a") || "";
  return /^[A-Za-z0-9_-]{6,80}$/.test(raw) ? raw : "guest";
}

async function serveFile(env: Env, req: Request, path: string): Promise<Response> {
  const [, , acct, source, ...rest] = path.split("/");
  const name = decodeURIComponent(rest.join("/"));
  if (!acct || !SOURCES.includes(source) || !name) return json({ error: "not found" }, 404);
  const key = fileKey(acct, source, safeName(name));
  const range = req.headers.get("Range");
  const m = range ? /bytes=(\d*)-(\d*)$/.exec(range.trim()) : null;
  const head = await env.FILES.head(key);
  if (!head) return json({ error: "not found" }, 404);
  const size = head.size;
  if (m && (m[1] || m[2])) {
    const start = m[1] === "" ? Math.max(0, size - +m[2]) : +m[1];
    const end = m[1] === "" ? size - 1 : Math.min(m[2] ? +m[2] : size - 1, size - 1);
    if (start > end || start >= size) return new Response(null, { status: 416, headers: { "Content-Range": `bytes */${size}` } });
    const o = await env.FILES.get(key, { range: { offset: start, length: end - start + 1 } });
    return new Response(o!.body, { status: 206, headers: { "Content-Type": mimeOf(name), "Accept-Ranges": "bytes",
      "Content-Range": `bytes ${start}-${end}/${size}`, "Content-Length": String(end - start + 1), ...CORS } });
  }
  const o = await env.FILES.get(key);
  return new Response(o!.body, { headers: { "Content-Type": mimeOf(name), "Content-Length": String(size), "Accept-Ranges": "bytes",
    "Cache-Control": "private, max-age=3600", ...CORS } });
}

async function listFiles(env: Env, acct: string) {
  const out: Record<string, Json[]> = {};
  for (const s of SOURCES) {
    const rows: Json[] = [];
    let cursor: string | undefined;
    do {
      const l = await env.FILES.list({ prefix: `f/${acct}/${s}/`, cursor, include: ["customMetadata"] as any });
      for (const o of l.objects) {
        const name = o.key.slice(`f/${acct}/${s}/`.length);
        rows.push({ name, source: s, size: o.size, modified: o.uploaded.getTime() / 1000, kind: kindOf(name),
          url: fileUrl(acct, s, name), model: s === "generated" ? o.customMetadata?.model || "" : "" });
      }
      cursor = l.truncated ? l.cursor : undefined;
    } while (cursor);
    out[s] = rows.sort((a, b) => b.modified - a.modified);
  }
  return out;
}

async function transcribe(cfg: Json, b: Json): Promise<string> {
  const row = nextRow(cfg, isSpeech, "speech");
  if (!row || !b.b64) return "";
  const mime = String(b.mime || "audio/webm").split(";")[0];
  const ext = ({ "audio/webm": "webm", "audio/ogg": "ogg", "audio/mp4": "m4a", "audio/wav": "wav", "audio/mpeg": "mp3" } as Json)[mime] || "webm";
  const fd = new FormData();
  fd.append("model", modelsOf(row)[0] || "whisper-large-v3-turbo");
  fd.append("response_format", "json");
  fd.append("file", new Blob([b64ToBytes(b.b64)], { type: mime }), `speech.${ext}`);
  const r = await fetch(row.api_endpoint_url, { method: "POST", headers: { Authorization: "Bearer " + row.api_key, Accept: "application/json" }, body: fd });
  return String(((await r.json()) as Json).text || "").trim();
}

async function formInitial(env: Env, url: URL): Promise<Json> {
  const cfg = await loadConfig(env);
  const o = await env.FILES.get("config/form_initial.json");
  const base: Json = o ? await o.json() : {};
  const provs = cfg.api_providers_and_keys || [];
  const settingsKeys = ["ticker_response_models", "consensus_and_smartgen_agents", "prompt_modes_configuration", "model_execution_and_stream_limits",
    "in_app_browser_and_storage_limits", "discover_market_image_generation", "live_wallpaper_themes_and_store"];
  return { ...base, host: url.port || (url.protocol === "https:" ? "443" : "80"), providers: provs, settings: Object.fromEntries(settingsKeys.filter((k) => k in cfg).map((k) => [k, cfg[k]])) };
}

export default {
  async fetch(req: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(req.url);
    const p = url.pathname;
    if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
    if (p.startsWith("/files/")) return serveFile(env, req, p);
    if (!p.startsWith("/api/")) return env.ASSETS.fetch(req);

    const acct = accountOf(req, url);
    const fwd = (ns: DurableObjectNamespace, name: string): Promise<Response> => {
      const h = new Headers(req.headers);
      h.set("X-Collider-Account-Resolved", acct);
      const stub = ns.get(ns.idFromName(name)) as unknown as { fetch(r: Request): Promise<Response> };
      return stub.fetch(new Request(req, { headers: h }));
    };
    try {
      if (p === "/api/ask" || p.startsWith("/api/stream/") || p.startsWith("/api/job/") || p === "/api/jobs" ||
        p.startsWith("/api/reply") || p === "/api/history" || p === "/api/smartgen" || p === "/api/ratings") return fwd(env.ACCOUNT as unknown as DurableObjectNamespace, acct);
      if (p === "/api/imagine" || p === "/api/enterprise") return fwd(env.HUB as unknown as DurableObjectNamespace, "hub");

      const cfg = await loadConfig(env);
      const body = async () => (req.method === "POST" ? ((await req.json().catch(() => ({}))) as Json) : {});
      switch (p) {
        case "/api/models": {
          const descs = await catalogDescs(env);
          return json({ models: roster(cfg).map((m) => ({ ...m, desc: descs[m.id] || "" })), agent: settings(cfg).primary, search: rowsOf(cfg).some(isSearch),
            keys: rowsOf(cfg).filter((r) => !isSearch(r)).length });
        }
        case "/api/themes":
          return json(await themes(cfg, ctx));
        case "/api/store":
          return json({ bypass: !!cfg.live_wallpaper_themes_and_store?.bypass_purchase_paywall_for_testing });
        case "/api/whoami":
          return json({ root: "cloudflare", port: 443, account: acct });
        case "/api/phone":
          return json({ link: "", qr: "", tunnel: "" });
        case "/api/files":
          return json(await listFiles(env, acct));
        case "/api/files/thumb": {
          const s = url.searchParams.get("source") || "", n = url.searchParams.get("name") || "";
          if (kindOf(n) !== "image") return new Response(null, { status: 404 });
          return serveFile(env, req, `/files/${acct}/${s}/${encodeURIComponent(n)}`);
        }
        case "/api/files/upload": {
          const b = await body();
          return json({ name: await putFile(env, acct, "uploaded", b.name || "file", b64ToBytes(b.b64 || "")) });
        }
        case "/api/files/generated": {
          const b = await body();
          return json({ name: await putFile(env, acct, "generated", b.name || "note.md", String(b.text || ""), String(b.model || "")) });
        }
        case "/api/files/save": {
          const b = await body();
          if (b.replace) await env.FILES.delete(fileKey(acct, "generated", safeName(b.replace)));
          return json({ name: await putFile(env, acct, "generated", b.name || "document.docx", b64ToBytes(b.b64 || "")) });
        }
        case "/api/files/download": {
          const b = await body();
          const r = await fetch(String(b.url || ""), { headers: { "User-Agent": UA } });
          if (!r.ok) return json({ error: `HTTP ${r.status}` }, 502);
          const cd = r.headers.get("Content-Disposition") || "";
          const fromCd = /filename\*?=(?:UTF-8'')?"?([^";]+)"?/i.exec(cd)?.[1];
          const name = decodeURIComponent(fromCd || new URL(r.url).pathname.split("/").pop() || new URL(r.url).hostname || "download");
          return json({ name: await putFile(env, acct, "downloaded", name, await r.arrayBuffer()) });
        }
        case "/api/files/openwith":
          return json({ ok: false }, 404);
        case "/api/transcribe":
          return json({ text: await transcribe(cfg, await body()) });
        case "/api/page":
          return page(req, url);
        case "/api/fetch":
          return proxyFetch(req, url);
        case "/api/config/data":
          return json(await formInitial(env, url));
        case "/api/config":
        case "/api/launch": {
          const b = await body();
          const next = { ...cfg };
          const provs = b.providers ?? b.api_providers_and_keys;
          if (Array.isArray(provs)) {
            next.api_providers_and_keys = provs
              .map((r: Json) => ({ provider_name: String(r.provider_name ?? r.name ?? "").trim(), purpose_in_app: r.purpose_in_app || "",
                api_endpoint_url: String(r.api_endpoint_url ?? r.endpoint ?? "").trim(), api_key: String(r.api_key ?? r.key ?? "").trim(),
                extra_model_ids: String(r.extra_model_ids ?? r.models ?? "").trim() }))
              .filter((r: Json) => r.provider_name || r.api_endpoint_url || r.api_key);
          }
          Object.assign(next, b.settings || {});
          await saveConfig(env, next);
          return p === "/api/launch" ? json({ url: url.origin + "/", port: 443 }) : json({ ok: true });
        }
        case "/api/config/defaults": {
          const b = await body();
          const o = await env.FILES.get("config/defaults.json");
          const defaults: Json = o ? await o.json() : {};
          const next = { ...cfg };
          if (b.group && b.group in defaults) next[b.group] = defaults[b.group];
          else if (!b.group) Object.assign(next, defaults);
          await saveConfig(env, next);
          return json(await formInitial(env, url));
        }
      }
      return json({ error: "unknown" }, 404);
    } catch (e: any) {
      return json({ error: String(e?.message || e) }, 500);
    }
  },
} satisfies ExportedHandler<Env>;
