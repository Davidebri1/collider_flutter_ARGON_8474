"""Collider. Made by Claude. Signed: DeepSeek V4.1 Flash (2026-10-23).
Folder: C:\\Users\\D\\Documents\\collider_flutter__CLAUDE_live-models-consensus_20260927

The one thing to open. A launch window comes up first (rebuilt 2026-10-17 on David's request):
  - the host number at the top, a free random one each time, typed over to choose another;
  - every provider with its address, key and models, each showing where in the app it is read;
  - where the themes come from;
  - whether purchases are bypassed (on: a Buy completes at once, for development).
The fields arrive filled in, written into the page before it opens (2026-10-17: they had been fetched after
the page loaded, which left them blank).
Enter saves it all to data\\collider_config.json and opens the app at that host in the same window.
The last configuration comes back next time, so usually Enter is all it takes.

  Collider.exe                      launch window, then the app
  Collider.exe --host 30111 --go    no window questions: that host, the saved configuration
  Collider.exe --web <folder>       the same, serving another Collider build's web output (e.g. a newer revision)
"""
import json
import os
import random
import socket
import subprocess
import sys
import threading
import time
import webbrowser

FROZEN = getattr(sys, "frozen", False)
# The folder Collider.exe sits in (run from source: the project folder).
HERE = os.path.dirname(sys.executable) if FROZEN else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUNDLE = getattr(sys, "_MEIPASS", HERE)
DATA = os.path.join(HERE, "data")
os.makedirs(DATA, exist_ok=True)
if not FROZEN:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collider_config as ccfg  # noqa: E402


def _web_folder():
    # --web <folder>: serve another Collider build's web output (any revision built against this server)
    a = sys.argv[1:]
    if "--web" in a and a.index("--web") + 1 < len(a):
        return os.path.abspath(a[a.index("--web") + 1])
    for p in (os.path.join(HERE, "build", "web"), os.path.join(BUNDLE, "web")):
        if os.path.isfile(os.path.join(p, "index.html")):
            return p
    return os.path.join(BUNDLE, "web")


def _log(*a):
    try:
        with open(os.path.join(DATA, "collider_app.log"), "a", encoding="utf-8") as f:
            f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + " ".join(str(x) for x in a) + "\n")
    except Exception:
        pass


def free(port):
    s = socket.socket()
    try:
        s.bind(("127.0.0.1", int(port)))
        return True
    except (OSError, ValueError, OverflowError):
        return False
    finally:
        s.close()


def random_host():
    for _ in range(200):
        p = random.randint(20000, 60999)
        if free(p):
            return p
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def start_server(port, cfg):
    import collider_server as cs
    from http.server import ThreadingHTTPServer
    cs.setup(HERE, _web_folder(), DATA, port, cfg)
    srv = ThreadingHTTPServer(("127.0.0.1", int(port)), cs.Handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    _log("serving", cs.WEB, "on", port)
    return f"http://127.0.0.1:{port}/"


def describe(providers):
    """For each provider row: where the app reads it."""
    import collider_server as cs
    cs.CONFIG = {"providers": providers}
    cs._extend_roster()
    return [cs.uses(r) if (r.get("key") or "").strip() else "Not read: no key" for r in providers]


_WIN = None  # the launch window. Kept off the Api object: pywebview walks every public attribute of js_api,
             # and walking the window from there is what crashed the form on a click (2026-10-17).


def initial():
    """Everything the form shows, filled in: a free random host, then the saved (or first-run) configuration."""
    cfg = ccfg.load(DATA)
    try:
        uses = describe(cfg["providers"])
    except Exception as e:
        _log("uses:", repr(e))
        uses = ["" for _ in cfg["providers"]]
    import collider_server as cs
    cs.apply_settings(cfg)  # every setting line, filled with its starting value where the file has none yet
    return {"host": random_host(), "providers": cfg["providers"], "themes": cfg.get("themes") or ccfg.THEMES,
            "bypass": bool(cfg.get("store_bypass", True)), "uses": uses,
            "form_order": cfg.get("form_order") or [],
            "settings": {k: cfg[k] for k in cs.SETTINGS}}


class Api:
    """What the launch window's page can ask of Python. Methods only."""

    def launch(self, form):
        try:
            try:
                port = int(str(form.get("host", "")).strip())
            except ValueError:
                return {"error": "host"}
            if not (1024 <= port <= 65535) or not free(port):
                return {"error": "host"}
            cfg = ccfg.load(DATA)  # lines the form does not show are kept
            cfg.update({"host": port,
                        "providers": [r for r in form.get("providers", []) if any((r.get(k) or "").strip() for k in ("name", "endpoint", "key"))],
                        "themes": (form.get("themes") or "").strip() or ccfg.THEMES,
                        "store_bypass": bool(form.get("bypass", True)),
                        "form_order": [str(x) for x in (form.get("form_order") or [])]})
            cfg.update(form.get("settings") or {})
            ccfg.save(DATA, cfg)
            url = start_server(port, cfg)
            threading.Thread(target=_open, args=(url,), daemon=True).start()
            return {"url": url}
        except Exception as e:
            _log("launch:", repr(e))
            return {"error": "launch"}


def _open(url):
    time.sleep(0.2)
    w = _WIN
    try:
        left, top, area_w, area_h, scale = _screen()
        width, height = min(440, int(area_w / scale)), min(940, int(area_h / scale))
        w.resize(width, height)
        w.move(int((left + (area_w - width * scale) / 2) / scale), int((top + (area_h - height * scale) / 2) / scale))
    except Exception as e:
        _log("resize:", repr(e))
    w.set_title("Collider")
    w.load_url(url)


FORM = r"""<!doctype html><html><head><meta charset="utf-8"><title>Collider</title>
<!-- Launch form written by DeepSeek V4.1 Flash (2026-10-23). -->
<style>
:root{color-scheme:dark}
*{box-sizing:border-box}
html,body{height:100%}
body{margin:0;background:#0B0D12;color:#E9EBF0;font:13px/1.4 "Segoe UI",system-ui,sans-serif;user-select:none}
form{padding:16px 16px 14px}
.host{display:flex;align-items:baseline;gap:10px;margin-bottom:14px;flex-wrap:wrap}
.host label{color:#8B90A0;font-size:12px}
.host input{font-size:26px;font-weight:600;width:130px;background:transparent;border:0;border-bottom:1px solid #2A2F3A;color:#fff;padding:2px 0;outline:none}
.host input.bad{border-bottom-color:#FF453A}
.host .hint{margin:0}
.sec{background:#10141C;border:1px solid #1F2430;border-radius:12px;margin-bottom:8px;overflow:hidden}
.sec.drag,.provider.drag,.model.drag,.chainrow.drag{opacity:.4}
.sec.over,.provider.over,.model.over,.chainrow.over{outline:2px dashed #3B82F6;outline-offset:-2px}
.sechead,.itemhead{display:flex;align-items:center;gap:6px;padding:7px 9px;background:#141822;border-bottom:1px solid #1F2430}
.itemhead{background:#0E1118;padding:5px 7px}
.grip{color:#5E6474;cursor:grab;font-size:15px;line-height:1;user-select:none;padding:0 2px}
.stitle{font-size:11px;font-weight:600;color:#B9BFCC;letter-spacing:.04em;text-transform:uppercase;flex:1}
.itemtitle{font-size:11px;color:#8B90A0;flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.sbtns,.ibtns{display:flex;gap:4px}
.sbtns button,.ibtns button{background:#1B2130;border:1px solid #2A3040;color:#8B90A0;border-radius:6px;cursor:pointer;font-size:11px;padding:2px 6px;line-height:1}
.sbtns button:hover,.ibtns button:hover{color:#fff;border-color:#3B82F6}
.secbody,.itembody{padding:10px}
.itembody{padding:7px 8px}
.field{display:grid;grid-template-columns:180px 1fr;gap:8px;align-items:center;margin:0 0 6px}
.field>label{color:#8B90A0;font-size:11px;text-align:right;padding-right:2px}
.field.wide{grid-template-columns:1fr;gap:3px}
.field.wide>label{text-align:left}
input.f,textarea.f,select.f{width:100%;background:#0E1118;border:1px solid #232836;border-radius:6px;color:#E9EBF0;padding:5px 7px;font:12px "Cascadia Mono",Consolas,monospace;outline:none;user-select:text}
input.f:focus,textarea.f:focus,select.f:focus{border-color:#3B82F6}
textarea.f{min-height:56px;resize:vertical}
.cb{width:18px;height:18px;accent-color:#0A84FF;justify-self:start}
.provider,.model{border:1px solid #232836;border-radius:9px;margin-bottom:7px;background:#0E1118}
.mgrid{display:grid;grid-template-columns:1fr 1fr;gap:6px 10px}
.mgrid .field{grid-template-columns:86px 1fr;margin:0}
.chainrow{display:flex;gap:6px;align-items:center;margin-bottom:5px;background:#0E1118;border:1px solid #232836;border-radius:7px;padding:3px 5px}
.chainrow input.f{flex:1}
.add{background:none;border:1px dashed #2A3040;color:#7D8394;width:100%;padding:5px;border-radius:7px;cursor:pointer;font-size:12px}
.add:hover{color:#fff;border-color:#3B82F6}
.uses{color:#7D8394;font-size:11px;margin:3px 0 0}
.hint{color:#5E6474;font-size:11px;margin:2px 0 7px}
.tgroup{margin:7px 0 9px;padding-top:6px;border-top:1px solid #1B2130}
.tgroup:first-child{border-top:0;margin-top:0;padding-top:0}
.tgtitle{font-size:10px;letter-spacing:.06em;text-transform:uppercase;color:#5E6474;margin:0 0 5px 2px}
.go{margin-top:14px;width:100%;padding:9px;border:0;border-radius:9px;background:#0A84FF;color:#fff;font-weight:600;cursor:pointer}
.reset{margin-top:6px;width:100%;padding:6px;border:1px solid #2A3040;border-radius:8px;background:transparent;color:#7D8394;cursor:pointer;font-size:11px}
.reset:hover{color:#fff;border-color:#3B82F6}
.where{color:#5E6474;font-size:11px;margin-top:8px;word-break:break-all}
</style></head><body>
<form id="f" autocomplete="off">
  <div class="host"><label for="host">Host</label><input id="host" inputmode="numeric" autofocus><span class="hint">a free one each time; type over it</span></div>
  <div id="sections"></div>
  <button class="go" type="submit">Launch</button>
  <button class="reset" type="button" id="reset">Reset section order</button>
  <div class="where" id="where"></div>
</form>
<script>
const C=INITIAL;
let rows=C.providers.map(function(r){return Object.assign({name:'',endpoint:'',key:'',models:''},r);});
let uses=(C.uses||[]).slice();
let themes=C.themes||'';
let bypass=!!C.bypass;
let ORDER=(C.form_order||[]).filter(Boolean);
const H=document.getElementById('host');
const S=JSON.parse(JSON.stringify(C.settings));
const MODES=[['chat','Chat'],['internet','Internet'],['research','Research'],['deep','Deep research']];
const DEFAULT=['providers','themes','purchases','agents','models','depth','line','search','limits','tuning'];
const META={
  providers:{t:'Providers'},
  themes:{t:'Themes'},
  purchases:{t:'Purchases'},
  agents:{t:'Agents'},
  models:{t:'Models'},
  depth:{t:'Answer instruction by mode'},
  line:{t:'One line'},
  search:{t:'Search'},
  limits:{t:'Limits by mode'},
  tuning:{t:'Every remaining number'}
};
const TN={
  temperature:'Temperature',answer_timeout:'Answer timeout (s)',retries:'Retries',retry_wait:'Retry wait (s)',reply_tokens:'Reply tokens',error_chars:'Error text limit',reply_error_chars:'Reply error limit',
  agent_answer_chars:'Answer chars per model',agent_tokens:'Consensus tokens',agent_backup_tokens:'Consensus backup tokens',agent_timeout:'Consensus timeout (s)',
  lines_tokens:'One-line tokens',lines_backup_tokens:'One-line backup tokens',lines_timeout:'One-line timeout (s)',line_min:'Line minimum',line_max:'Line maximum',
  essence_answer_chars:'Essence answer chars',essence_tokens:'Essence tokens',essence_timeout:'Essence timeout (s)',essence_short_line:'Essence short-line limit',essence_fallback_chars:'Essence fallback chars',
  plan_tokens:'Planning tokens',plan_backup_tokens:'Planning backup tokens',plan_timeout:'Planning timeout (s)',
  search_timeout:'Search timeout (s)',browser_search_depth:'Browser search depth',browser_search_results:'Browser search results',browser_search_timeout:'Browser search timeout (s)',search_fanout_min:'Fan-out minimum',search_fanout_factor:'Fan-out factor',
  attachments_max:'Attachments kept',attachment_chars:'Attachment chars',history_kept:'History kept',smartgen_kept:'Smart Gen cards kept',smartgen_backfill:'Smart Gen backfill',smartgen_title_chars:'Smart Gen title chars',report_words:'Report title words',
  workers:'Workers',stream_max:'Stream maximum (s)',stream_poll:'Stream poll (s)',stream_retry_poll:'Stream retry poll (s)',themes_timeout:'Themes timeout (s)',themes_refresh:'Themes refresh (s)',draft_extra_chars:'Draft extra chars',open_browser_delay:'Browser open delay (s)',
  browser_fetch_timeout:'Browser fetch timeout (s)',browser_redirects:'Browser redirects',browser_excerpt_chars:'Search excerpt chars',browser_title_chars:'Saved title chars',browser_error_chars:'Error chars',saved_page_ms:'Saved page delay (ms)'
};
const TG=[
  ['Model calls',['temperature','answer_timeout','retries','retry_wait','reply_tokens','error_chars','reply_error_chars']],
  ['Consensus agent',['agent_answer_chars','agent_tokens','agent_backup_tokens','agent_timeout']],
  ['One-line agent',['lines_tokens','lines_backup_tokens','lines_timeout','line_min','line_max']],
  ['Essence step',['essence_answer_chars','essence_tokens','essence_timeout','essence_short_line','essence_fallback_chars']],
  ['Search planning',['plan_tokens','plan_backup_tokens','plan_timeout']],
  ['Search & sources',['search_timeout','browser_search_depth','browser_search_results','browser_search_timeout','search_fanout_min','search_fanout_factor']],
  ['Limits & storage',['attachments_max','attachment_chars','history_kept','smartgen_kept','smartgen_backfill','smartgen_title_chars','report_words']],
  ['Server & stream',['workers','stream_max','stream_poll','stream_retry_poll','themes_timeout','themes_refresh','draft_extra_chars','open_browser_delay']],
  ['Browser & files',['browser_fetch_timeout','browser_redirects','browser_excerpt_chars','browser_title_chars','browser_error_chars','saved_page_ms']]
];
function typed(old,s){
  if(typeof old==='number'){ if(String(s).trim()==='') return old; const n=Number(s); return isNaN(n)?old:n; }
  if(typeof old==='boolean') return !!s;
  return s;
}
function moveArr(a,f,t){const x=a.splice(f,1)[0];a.splice(t,0,x);}
function field(label,value,set,opts){
  opts=opts||{};
  const d=document.createElement('div');
  const long=opts.area||(typeof value==='string'&&(value.length>90||value.indexOf('\n')>=0));
  d.className='field'+(long?' wide':'');
  const l=document.createElement('label'); l.textContent=label; d.appendChild(l);
  let e;
  if(long){e=document.createElement('textarea');e.className='f';e.rows=Math.min(16,(String(value||'').split('\n').length)+1);}
  else{e=document.createElement('input');e.className='f';if(opts.num)e.inputMode='decimal';}
  e.value=(value===undefined||value===null)?'':String(value);
  e.addEventListener('input',function(){set(e.value);});
  d.appendChild(e);
  return d;
}
function check(label,checked,set){
  const d=document.createElement('div'); d.className='field';
  const l=document.createElement('label'); l.textContent=label; d.appendChild(l);
  const e=document.createElement('input'); e.type='checkbox'; e.className='cb'; e.checked=!!checked;
  e.addEventListener('change',function(){set(e.checked);});
  d.appendChild(e); return d;
}
function hint(t){const d=document.createElement('div');d.className='hint';d.textContent=t;return d;}
function btn(t,fn){const b=document.createElement('button');b.type='button';b.textContent=t;b.onclick=fn;return b;}
function sortable(container,sel,onMove){
  let from=null;
  function items(){return Array.prototype.slice.call(container.querySelectorAll(sel));}
  items().forEach(function(it){
    const g=it.querySelector('.grip');
    if(g){
      g.draggable=true;
      g.addEventListener('dragstart',function(e){from=items().indexOf(it);it.classList.add('drag');e.dataTransfer.effectAllowed='move';try{e.dataTransfer.setData('text/plain','move');}catch(_){}});
      g.addEventListener('dragend',function(){it.classList.remove('drag');items().forEach(function(x){x.classList.remove('over');});from=null;});
    }
    it.addEventListener('dragover',function(e){if(from!==null&&items().indexOf(it)!==from){e.preventDefault();e.stopPropagation();it.classList.add('over');}});
    it.addEventListener('dragleave',function(){it.classList.remove('over');});
    it.addEventListener('drop',function(e){if(from===null)return;e.preventDefault();e.stopPropagation();it.classList.remove('over');const to=items().indexOf(it);if(to>=0&&to!==from)onMove(from,to);from=null;});
  });
}
function ordered(){
  const o=(ORDER||[]).filter(function(id){return !!META[id];});
  DEFAULT.forEach(function(id){if(o.indexOf(id)<0)o.push(id);});
  return o;
}
function drawChain(box){
  box.innerHTML='';
  const arr=S.agent_chain||(S.agent_chain=[]);
  arr.forEach(function(id,i){
    const row=document.createElement('div'); row.className='chainrow';
    const g=document.createElement('span'); g.className='grip'; g.textContent='⠿'; g.title='Drag to move'; row.appendChild(g);
    const e=document.createElement('input'); e.className='f'; e.value=id||''; e.placeholder='model id'; e.addEventListener('input',function(){arr[i]=e.value;}); row.appendChild(e);
    const up=btn('↑',function(){if(i>0){moveArr(arr,i,i-1);drawChain(box);}});
    const down=btn('↓',function(){if(i<arr.length-1){moveArr(arr,i,i+1);drawChain(box);}});
    const x=btn('×',function(){arr.splice(i,1);drawChain(box);});
    row.appendChild(up);row.appendChild(down);row.appendChild(x);
    box.appendChild(row);
  });
  const add=document.createElement('button'); add.type='button'; add.className='add'; add.textContent='+ Add fallback';
  add.onclick=function(){arr.push('');drawChain(box);}; box.appendChild(add);
  sortable(box,'.chainrow',function(f,t){moveArr(arr,f,t);drawChain(box);});
}
function drawProviders(box){
  box.innerHTML='';
  const list=document.createElement('div'); box.appendChild(list);
  rows.forEach(function(r,i){
    const d=document.createElement('div'); d.className='provider';
    const head=document.createElement('div'); head.className='itemhead';
    head.innerHTML='<span class="grip" title="Drag to move">⠿</span><span class="itemtitle"></span><span class="ibtns"><button type="button" class="up">↑</button><button type="button" class="down">↓</button><button type="button" class="x">×</button></span>';
    head.querySelector('.itemtitle').textContent='Provider '+(i+1)+(r.name?' — '+r.name:'');
    const body=document.createElement('div'); body.className='itembody';
    body.appendChild(field('Name',r.name||'',function(v){r.name=v;},{}));
    body.appendChild(field('Key',r.key||'',function(v){r.key=v;},{}));
    body.appendChild(field('Address',r.endpoint||'',function(v){r.endpoint=v;},{}));
    body.appendChild(field('Models',r.models||'',function(v){r.models=v;},{}));
    const u=document.createElement('div'); u.className='uses'; u.textContent=uses[i]||''; body.appendChild(u);
    head.querySelector('.up').onclick=function(){if(i>0){moveArr(rows,i,i-1);moveArr(uses,i,i-1);drawProviders(box);}};
    head.querySelector('.down').onclick=function(){if(i<rows.length-1){moveArr(rows,i,i+1);moveArr(uses,i,i+1);drawProviders(box);}};
    head.querySelector('.x').onclick=function(){rows.splice(i,1);uses.splice(i,1);drawProviders(box);};
    d.appendChild(head);d.appendChild(body);list.appendChild(d);
  });
  const add=document.createElement('button'); add.type='button'; add.className='add'; add.textContent='+ Add provider';
  add.onclick=function(){rows.push({name:'',endpoint:'',key:'',models:''});uses.push('');drawProviders(box);}; box.appendChild(add);
  sortable(list,'.provider',function(f,t){moveArr(rows,f,t);moveArr(uses,f,t);drawProviders(box);});
}
function drawModels(box){
  box.innerHTML='';
  const list=document.createElement('div'); box.appendChild(list);
  const models=S.models||(S.models=[]);
  models.forEach(function(m,i){
    const d=document.createElement('div'); d.className='model';
    const head=document.createElement('div'); head.className='itemhead';
    head.innerHTML='<span class="grip" title="Drag to move">⠿</span><span class="itemtitle"></span><span class="ibtns"><button type="button" class="up">↑</button><button type="button" class="down">↓</button><button type="button" class="x">×</button></span>';
    head.querySelector('.itemtitle').textContent='Model '+(i+1)+(m.label?' — '+m.label:'');
    const body=document.createElement('div'); body.className='itembody';
    const g=document.createElement('div'); g.className='mgrid';
    g.appendChild(field('id',m.id||'',function(v){m.id=v;},{}));
    g.appendChild(field('Label',m.label||'',function(v){m.label=v;},{}));
    g.appendChild(field('Short',m.short||'',function(v){m.short=v;},{}));
    g.appendChild(field('Provider',m.provider||'',function(v){m.provider=v;},{}));
    g.appendChild(field('Route',m.via||'',function(v){m.via=v;},{}));
    g.appendChild(field('Color',m.color||'',function(v){m.color=v;},{}));
    g.appendChild(field('Temperature',m.temperature===undefined?'':m.temperature,function(v){const t=v.trim();m.temperature=t===''?'':(isNaN(Number(t))?v:Number(t));},{num:true}));
    const sys=field('Own instruction',m.system||'',function(v){m.system=v;},{area:true}); sys.style.gridColumn='1 / -1'; g.appendChild(sys);
    body.appendChild(g);
    head.querySelector('.up').onclick=function(){if(i>0){moveArr(models,i,i-1);drawModels(box);}};
    head.querySelector('.down').onclick=function(){if(i<models.length-1){moveArr(models,i,i+1);drawModels(box);}};
    head.querySelector('.x').onclick=function(){models.splice(i,1);drawModels(box);};
    d.appendChild(head);d.appendChild(body);list.appendChild(d);
  });
  const add=document.createElement('button'); add.type='button'; add.className='add'; add.textContent='+ Add model';
  add.onclick=function(){models.push({id:'',label:'',short:'',provider:'',via:'NVIDIA',color:'#8B90A0',temperature:'',system:''});drawModels(box);}; box.appendChild(add);
  sortable(list,'.model',function(f,t){moveArr(models,f,t);drawModels(box);});
}
const DRAW={
  providers:function(box){drawProviders(box);},
  themes:function(box){box.appendChild(field('Themes address',themes,function(v){themes=v;},{}));box.appendChild(hint('Where the live wallpapers, posters and songs are read.'));},
  purchases:function(box){box.appendChild(check('Bypass purchases',bypass,function(v){bypass=v;}));box.appendChild(field('Pack price',S.pack_price,function(v){S.pack_price=v;},{}));box.appendChild(field('Tracks per pack',S.tracks_per_pack,function(v){S.tracks_per_pack=typed(S.tracks_per_pack,v);},{num:true}));},
  agents:function(box){
    box.appendChild(field('Smart Gen agent',S.smartgen_agent,function(v){S.smartgen_agent=v;},{}));
    box.appendChild(hint('This build writes Smart Gen cards from the session itself; kept for builds that call a model.'));
    box.appendChild(field('Consensus agent',S.consensus_agent,function(v){S.consensus_agent=v;},{}));
    const cb=document.createElement('div'); box.appendChild(cb); drawChain(cb);
    box.appendChild(field('Consensus agent instruction',S.agent_prompt,function(v){S.agent_prompt=v;},{area:true}));
    box.appendChild(field('One-line agent instruction',S.lines_prompt,function(v){S.lines_prompt=v;},{area:true}));
    box.appendChild(field('Essence step instruction',S.essence_prompt,function(v){S.essence_prompt=v;},{area:true}));
    box.appendChild(field('Search planning instruction',S.plan_prompt,function(v){S.plan_prompt=v;},{area:true}));
  },
  models:function(box){drawModels(box);},
  depth:function(box){MODES.forEach(function(m){box.appendChild(field(m[1],S.depth[m[0]]||'',function(v){S.depth[m[0]]=v;},{area:true}));});},
  line:function(box){box.appendChild(field('One-line rule',S.line_rule,function(v){S.line_rule=v;},{area:true}));box.appendChild(field('Line length',S.line_length,function(v){S.line_length=typed(S.line_length,v);},{num:true}));},
  search:function(box){
    MODES.forEach(function(m){
      const k=m[0],arr=S.search[k]||(S.search[k]=['basic',5]);
      const g=document.createElement('div'); g.className='mgrid';
      g.appendChild(field(m[1]+' depth',arr[0],function(v){arr[0]=v;},{}));
      g.appendChild(field(m[1]+' sources',arr[1],function(v){arr[1]=typed(5,v);},{num:true}));
      box.appendChild(g);
    });
    box.appendChild(hint('Research and Deep Research plan searches before they run.'));
    const p=document.createElement('div'); p.className='mgrid';
    ['research','deep'].forEach(function(k){if(S.plan_queries[k]!==undefined)p.appendChild(field((k==='deep'?'Deep research':'Research')+' planned searches',S.plan_queries[k],function(v){S.plan_queries[k]=typed(S.plan_queries[k],v);},{num:true}));});
    box.appendChild(p);
    const s=document.createElement('div'); s.className='mgrid';
    MODES.forEach(function(m){const k=m[0];if(S.source_chars[k]!==undefined)s.appendChild(field(m[1]+' source length',S.source_chars[k],function(v){S.source_chars[k]=typed(S.source_chars[k],v);},{num:true}));});
    box.appendChild(s);
  },
  limits:function(box){
    MODES.forEach(function(m){
      const k=m[0];
      const g=document.createElement('div'); g.className='mgrid';
      g.appendChild(field(m[1]+' max tokens',S.max_tokens[k],function(v){S.max_tokens[k]=typed(S.max_tokens[k],v);},{num:true}));
      g.appendChild(field(m[1]+' deadline (s)',S.deadline[k],function(v){S.deadline[k]=typed(S.deadline[k],v);},{num:true}));
      box.appendChild(g);
    });
    box.appendChild(field('Silence limit (all modes, s)',S.silence,function(v){S.silence=typed(S.silence,v);},{num:true}));
  },
  tuning:function(box){
    const seen={};
    TG.forEach(function(g){
      const t=document.createElement('div'); t.className='tgroup';
      const h=document.createElement('div'); h.className='tgtitle'; h.textContent=g[0]; t.appendChild(h);
      g[1].forEach(function(k){
        if(S.tuning[k]===undefined)return; seen[k]=1;
        t.appendChild(field(TN[k]||k,S.tuning[k],function(v){S.tuning[k]=typed(S.tuning[k],v);},{num:typeof S.tuning[k]==='number'}));
      });
      box.appendChild(t);
    });
    const rest=Object.keys(S.tuning).filter(function(k){return !seen[k];});
    if(rest.length){
      const t=document.createElement('div'); t.className='tgroup';
      const h=document.createElement('div'); h.className='tgtitle'; h.textContent='Other'; t.appendChild(h);
      rest.forEach(function(k){t.appendChild(field(TN[k]||k,S.tuning[k],function(v){S.tuning[k]=typed(S.tuning[k],v);},{num:typeof S.tuning[k]==='number'}));});
      box.appendChild(t);
    }
  }
};
function renderAll(){
  const box=document.getElementById('sections');
  box.innerHTML='';
  const ids=ordered();
  ids.forEach(function(id){
    const meta=META[id]; if(!meta)return;
    const sec=document.createElement('section'); sec.className='sec'; sec.dataset.id=id;
    const head=document.createElement('div'); head.className='sechead';
    head.innerHTML='<span class="grip" title="Drag to move">⠿</span><span class="stitle"></span><span class="sbtns"><button type="button" class="up">↑</button><button type="button" class="down">↓</button></span>';
    head.querySelector('.stitle').textContent=meta.t;
    const body=document.createElement('div'); body.className='secbody';
    DRAW[id](body);
    sec.appendChild(head); sec.appendChild(body); box.appendChild(sec);
  });
  sortable(box,'.sec',function(f,t){const o=ordered();moveArr(o,f,t);ORDER=o;renderAll();});
  Array.prototype.forEach.call(box.querySelectorAll('.sec'),function(sec,i){
    sec.querySelector('.up').onclick=function(){const o=ordered();if(i>0){moveArr(o,i,i-1);ORDER=o;renderAll();}};
    sec.querySelector('.down').onclick=function(){const o=ordered();if(i<o.length-1){moveArr(o,i,i+1);ORDER=o;renderAll();}};
  });
  document.getElementById('where').textContent='Saved to '+WHERE;
}
H.value=C.host;
document.getElementById('where').textContent='Saved to '+WHERE;
document.getElementById('reset').onclick=function(){ORDER=[];renderAll();};
renderAll();H.focus();H.select();
H.addEventListener('input',function(){H.classList.remove('bad');});
let busy=false;
document.getElementById('f').onsubmit=async function(e){
  e.preventDefault();
  if(busy||!window.pywebview)return;
  busy=true;
  try{
    const r=await pywebview.api.launch({host:H.value,providers:rows,themes:themes,bypass:bypass,form_order:ordered(),settings:S});
    if(r&&r.error){H.classList.add('bad');H.focus();H.select();}
  }finally{busy=false;}
};
</script></body></html>"""


def _screen():
    """The usable screen (without the taskbar) in screen pixels: left, top, width, height; and the display scale."""
    try:
        import ctypes
        from ctypes import wintypes
        try:
            ctypes.windll.shcore.SetProcessDpiAwareness(2)
        except Exception:
            pass
        u = ctypes.windll.user32
        r = wintypes.RECT()
        u.SystemParametersInfoW(0x0030, 0, ctypes.byref(r), 0)
        return r.left, r.top, r.right - r.left, r.bottom - r.top, u.GetDpiForSystem() / 96.0
    except Exception:
        return 0, 0, 1280, 720, 1.0


def _launch_window():
    """The launch window; after Enter the same window becomes the app. True once it has been shown and closed."""
    try:
        import webview
        global _WIN
        html = FORM.replace("WHERE", json.dumps(ccfg.path(DATA))).replace("INITIAL", json.dumps(initial()))
        left, top, area_w, area_h, scale = _screen()
        width, height = min(760, int(area_w / scale)), min(860, int(area_h / scale))
        x = int((left + (area_w - width * scale) / 2) / scale)
        y = int((top + (area_h - height * scale) / 2) / scale)
        _WIN = webview.create_window("Collider", html=html, js_api=Api(), width=width, height=height, x=x, y=y,
                                           min_size=(360, 480), background_color="#0B0D12")
        webview.start(private_mode=False, storage_path=os.path.join(DATA, "window"))
        return True
    except Exception as e:
        _log("window:", repr(e))
        return False


def _browser_window(url):
    """Fallback when the window library is missing: the app as a borderless window in Edge or Chrome."""
    for exe in (r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
                r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
                r"C:\Program Files\Google\Chrome\Application\chrome.exe",
                r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"):
        if os.path.exists(exe):
            subprocess.Popen([exe, f"--app={url}", "--window-size=440,940", "--no-first-run",
                              f"--user-data-dir={os.path.join(DATA, 'window-browser')}"]).wait()
            return True
    return False


def main():
    args = sys.argv[1:]
    if "--go" in args:
        cfg = ccfg.load(DATA)
        port = int(args[args.index("--host") + 1]) if "--host" in args else (cfg.get("host") if free(cfg.get("host") or 0) else random_host())
        url = start_server(port, cfg)
        print(url, flush=True)
        if "--server-only" in args or _browser_window(url):
            threading.Event().wait()
        return
    if _launch_window():
        return
    # No window library: the saved configuration, a random host, the browser.
    cfg = ccfg.load(DATA)
    url = start_server(random_host(), cfg)
    if not _browser_window(url):
        webbrowser.open(url)
    threading.Event().wait()


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        _log("fatal:", repr(e))
        raise
