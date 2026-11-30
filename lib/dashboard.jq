# Input: none (jq -n). Args: $projects (array of {dir, report|null}), $logs (exec sessions, --serve only), $office (build_office data),
# $prices (slurped only so a broken lib/prices.json fails the render), $now, $since, $live ("" = static).
# Output: one self-contained HTML page, the agent office. Every $ comes from report tokens x prices (run records of cost-report.sh --json).
# Data reaches the page only as the JSON block #od ("<" escaped); the JS reads it with textContent and builds the DOM without innerHTML.

# ---- untrusted text: control/bidi strip, cap, redact, cap; never HTML-escaped (it only ever becomes JSON, then textContent) ----
# control/bidi strip is linear (no gsub): it must run on the whole string, before any cap, so stripped chars cannot push a secret past the cut
def strip: explode | map(select((. <= 8 or (. >= 11 and . <= 31) or . == 127 or (. >= 8234 and . <= 8238) or (. >= 8294 and . <= 8297)) | not)) | implode;
# key contains a keyword (aws_secret_key, x-api-key), may be (escaped-)quoted; a quoted value is masked up to its closing quote, else up to whitespace
# backtracking is bounded: whitespace runs are atomic (?>\s*), the key suffix is {0,64}, the value alternatives never fail after matching
# (unbounded backtracking \s* before a failing value hit Oniguruma's retry limit and failed the whole render); gsub is quadratic in matches, so lgt caps input at 2200 first
def redact: gsub("(?<k>(token|secret|passw(or)?d|api[_-]?key|authorization|bearer)[\\w-]{0,64}(\\\\?[\"'])?(?>\\s*)(?:[=:](?>\\s*))?)(bearer(?>\\s+))?(\\\\?\"[^\"]*\"?|\\\\?'[^']*'?|\\S+)"; "\(.k)***"; "i")
  | gsub("sk-ant-\\S+|gh[pousr]_\\w+|AKIA[0-9A-Z]{16}|k=[0-9a-f]+"; "***");
def lgtn($n): tostring | strip | .[:2200] | redact | .[:$n];
def lgt: lgtn(200);
def lgto($n): if . == null then null else lgtn($n) end;
# One API message yields one event per content block: keep its usage on the first (newest) line of that mid only.
def dedup: . as $E | [range(length) as $i | $E[$i] | if .mid != null and any($E[:$i][]; .mid == $E[$i].mid) then .u = null else . end];
def rr: if . == null then null else {usd, in, out, think, cr, cw5m, cw1h, calls, tools, dur, start, verdict, model: (.model | lgto(80))} end;

def office_data:
  $projects[0] as $P | ($office[0] // {}) as $o | ($o.now // 0) as $t0
  | ($logs | map(objects | {key: (.s | tostring), value: .}) | from_entries) as $X
  | ($P | map(.dir)) as $dirs
  | {live: ($live != ""),
     floors: [$dirs + ([($o.employees // [])[], ($o.managers // [])[] | .project] | unique - $dirs) | .[] as $p
       | (($P | map(select(.dir == $p)) | first // {}) | .report.runs // []) as $runs
       | ($runs | map({key: (.id | tostring), value: .}) | from_entries) as $R
       | {project: $p, people: (
           [($o.managers // [])[] | select(.project == $p) | .session as $s | $X[$s] as $x
            | ([$runs[] | select(.agent == "main" and .session == $s)] | first | rr) as $r
            | {id: $s, mgr: true, sess: $s, kind, type: "main", desc: ((if .kind == "execute" then "Execute" else "Chat" end) + " · phiên " + $s[:8]),
               model: $r.model, st: .status, end: ($t0 - .mt), r: $r,
               verdict: (if $x.res then (if $x.res.err or $x.res.sub != "success" then "error" else "done" end) else null end),
               fin: (if $live != "" and ($x.res.h // "") != "" then $x.res.h | lgtn(400) else null end),
               ev: (if $live == "" then [] else [$x.ev[]? | {t: lgt, at: null, d: -1, u: null}] end)}]
         + [($o.employees // [])[] | select(.project == $p)
            | {id, mgr: false, sess: .session, type: (.type | lgto(80)), desc: (.desc | lgto(200)), model: (.model | lgto(80)), st: (if .finished then "done" elif .mt < 120 then "working" else "waiting" end),
               end: ($t0 - .mt), r: ($R[.id | tostring] | rr),
               fin: (if $live != "" and .fin != null then .fin | lgtn(400) else null end),
               ev: (if $live == "" then [] else [.ev[]? | {t: (.t | lgt), at, d, u, mid}] | dedup end)}])}],
     msgs: [($o.msgs // [])[] | {session, at, kind, from: (.from | lgto(200)), to: (.to | lgto(200)), text: (.text | lgt)}]};

def mono: "'JetBrains Mono',ui-monospace,monospace";
def css: ":root{--bg:#EEF1F6;--surface:#FFFFFF;--sunk:#E3E8F0;--line:#CCD4E1;--fg:#172033;--muted:#566178;--accent:#3B63E8;--work:#3B82F6;--wait:#D99A00;--done:#22A05B}
@media(prefers-color-scheme:dark){:root{--bg:#10151F;--surface:#171E2B;--sunk:#0C1018;--line:#2B3548;--fg:#E8EDF6;--muted:#97A3B8;--accent:#7C9BFF;--work:#60A5FA;--wait:#F2B530;--done:#3CCB7F;color-scheme:dark}}
*{box-sizing:border-box}html,body{height:100%}
body{background:var(--bg);color:var(--fg);font:14px/1.5 'Inter',system-ui,sans-serif;display:flex;flex-direction:column;margin:0;padding:12px 16px;gap:10px}
header{display:flex;align-items:center;gap:12px;flex-wrap:wrap}h1{font:700 20px/1.2 system-ui,sans-serif;margin:0}
.tag{font:500 11px/1 \(mono);color:var(--muted);border:1px solid var(--line);border-radius:4px;padding:5px 7px}
.legend{display:flex;gap:14px;margin-left:auto;flex-wrap:wrap;color:var(--muted);font-size:13px}
.dot{display:inline-block;flex:none;width:9px;height:9px;border-radius:50%;margin-right:6px;vertical-align:1px}
.s-working{background:var(--work)}.s-waiting{background:var(--wait)}.s-done{background:var(--done)}
main{flex:1;min-height:0;display:grid;grid-template-columns:270px minmax(0,1fr) 400px;grid-template-areas:'list stage panel';gap:12px}
.card{min-width:0;display:flex;flex-direction:column;background:var(--surface);border:1px solid var(--line);border-radius:10px;overflow:hidden}
#list{grid-area:list}#panel{grid-area:panel}.stage{grid-area:stage}
.stage{position:relative;min-width:0;min-height:320px;border:1px solid var(--line);border-radius:10px;overflow:hidden;background:var(--sunk)}
.hint{position:absolute;top:10px;left:10px;font-size:12px;color:var(--muted)}
button{font:inherit;cursor:pointer}button:focus-visible,summary:focus-visible{outline:2px solid var(--accent);outline-offset:2px}
.floors{display:flex;gap:6px;padding:10px;border-bottom:1px solid var(--line);flex-wrap:wrap}
.floors button{flex:1 1 110px;min-width:0;font:500 12px/1.3 system-ui,sans-serif;color:var(--fg);background:var(--sunk);border:1px solid transparent;border-radius:6px;padding:7px 9px;text-align:left}
.floors button b{display:block;font:600 11px/1.2 \(mono);color:var(--muted)}
.floors button span{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.floors button[aria-pressed=true]{background:var(--surface);border-color:var(--accent)}.floors button[aria-pressed=true] b{color:var(--accent)}
.groups{overflow-y:auto;flex:1;min-height:0;padding:4px 6px 10px}
.grp{border-bottom:1px solid var(--line);padding-bottom:6px}.grp:last-child{border-bottom:0}
.grp h4{display:flex;align-items:center;gap:8px;margin:10px 6px 4px;font:600 12px/1.2 system-ui,sans-serif;text-transform:uppercase;letter-spacing:.06em}
.grp h4 i{width:10px;height:10px;border-radius:3px;flex:none}
.grp h4 span{margin-left:auto;font:500 11px/1 \(mono);color:var(--muted);text-transform:none;letter-spacing:0}
.done summary{margin:4px 8px 2px;cursor:pointer;list-style:none;color:var(--muted);font-size:12px}
.done summary::-webkit-details-marker{display:none}.done summary::before{content:'▸ '}.done[open] summary::before{content:'▾ '}
.row{width:100%;display:grid;grid-template-columns:auto minmax(0,1fr) auto;align-items:center;gap:2px 8px;padding:7px 8px;border:1px solid transparent;border-radius:7px;background:none;color:var(--fg);text-align:left;transition:background-color 150ms}
.row:hover{background:var(--sunk)}.row[aria-pressed=true]{background:var(--sunk);border-color:var(--accent)}
.row .dot{margin:0}.row b{font:600 13px/1.25 system-ui,sans-serif;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.row small{grid-column:2/4;color:var(--muted);font-size:12px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.row em{font:400 11.5px/1 \(mono);color:var(--muted);font-style:normal;font-variant-numeric:tabular-nums}
.none{margin:2px 8px 4px;color:var(--muted);font-size:12px}
.scroll{overflow-y:auto;flex:1;min-height:0}.ph{padding:16px 16px 12px;display:grid;gap:10px}
.ph h2{font:700 17px/1.25 system-ui,sans-serif;margin:0;overflow-wrap:anywhere}
.meta{display:flex;flex-wrap:wrap;gap:6px}.chip{font:500 12px/1 \(mono);padding:5px 8px;border-radius:5px;background:var(--sunk);color:var(--muted)}.chip.st{color:var(--fg)}
.run{font-size:13px;color:var(--muted);font-variant-numeric:tabular-nums;margin:0;overflow-wrap:anywhere}.run b{color:var(--fg)}
.result{border:1px solid var(--done);border-radius:8px;padding:12px;display:grid;gap:10px}
.result .rh{display:flex;gap:8px;align-items:center;font-weight:600}.result .rh span{font:500 12px/1 \(mono);color:var(--done)}
.result p{margin:0;font:12.5px/1.5 \(mono);overflow-wrap:anywhere}
.stats,.kv{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px;font-variant-numeric:tabular-nums}
.stats div,.kv div{background:var(--sunk);border-radius:6px;padding:7px 8px}
.kv small,.stats small{display:block;color:var(--muted);font-size:11px;text-transform:uppercase;letter-spacing:.05em}
.kv b,.stats b{font:600 15px/1.3 \(mono)}.kv .sub{display:block;color:var(--muted);font:400 11px/1.3 \(mono)}
.logh{display:flex;justify-content:space-between;padding:12px 16px 6px;border-top:1px solid var(--line);color:var(--muted);font-size:12px;text-transform:uppercase}
.note{padding:0 16px 8px;color:var(--muted);font-size:12px}
ol.log{list-style:none;margin:0;padding:0 16px 16px;font:12.5px/1.5 \(mono)}
ol.log li{display:grid;grid-template-columns:62px minmax(0,1fr);gap:8px;padding:6px 0;border-top:1px dashed var(--line);overflow-wrap:anywhere}
ol.log li:first-child{border-top:0}ol.log time{color:var(--muted)}
ol.log .u{display:block;color:var(--muted);font-size:11.5px;font-variant-numeric:tabular-nums}ol.log .live{color:var(--work)}
.empty{padding:24px 16px;color:var(--muted)}
@media(max-width:1200px){main{grid-template-columns:minmax(0,1fr) minmax(0,1.3fr);grid-template-rows:minmax(380px,58vh) minmax(0,auto);grid-template-areas:'stage stage' 'list panel'}.card{max-height:70vh}}
@media(max-width:720px){main{grid-template-columns:1fr;grid-template-rows:minmax(280px,45vh) auto auto;grid-template-areas:'stage' 'list' 'panel'}body{padding:8px}}
@media(prefers-reduced-motion:reduce){*{transition:none!important}}";

# Office UI: list (floors -> rooms -> active, then Đã xong), right panel. DOM creation and textContent only (never innerHTML).
# office() re-reads #od; the live swap replaces #od's text and calls it again: selection (by id), open groups and scroll positions live in JS/DOM outside #lb.
def js: "var ROOMS={mgr:['Quản lý','#8FA8D6'],plan:['Planning','#7FA3E0'],impl:['Implement','#E5A66B'],review:['Review','#A98AD8']},RO=['mgr','plan','impl','review'],
IMPL=['implementer','runner'],REV=['reviewer','security-reviewer'],STT={working:'đang làm',waiting:'đang chờ',done:'xong'};
var D={floors:[]},sel=null,opener=null,floor=0,fname=null,doneOpen={};
var FE=document.getElementById('floors'),GE=document.getElementById('groups'),PE=document.getElementById('panel');
function roomOf(p){return p.mgr?'mgr':IMPL.indexOf(p.type)>=0?'impl':REV.indexOf(p.type)>=0?'review':'plan'}
function el(t,c,x){var e=document.createElement(t);if(c)e.className=c;if(x!=null)e.textContent=x;return e}
function fk(n){n=n||0;return n>=1e6?(n/1e6).toFixed(2)+'M':n>=1e3?(n/1e3).toFixed(1)+'k':String(n)}
function fd(s){s=Math.max(0,Math.round(s));return s<60?s+'s':s<3600?Math.floor(s/60)+'m '+String(s%60).padStart(2,'0')+'s':Math.floor(s/3600)+'h '+String(Math.floor(s%3600/60)).padStart(2,'0')+'m'}
function ms(t){var x=t?Date.parse(t):NaN;return isNaN(x)?null:x}
function hm(x){return x==null?'—':new Date(x).toTimeString().slice(0,8)}
function usd(v){return v==null?'$?':'$'+v.toFixed(2)}
function who(p){return p.mgr?'★ '+(p.kind==='execute'?'Execute':'Chat'):p.type}
function stx(p){return p.mgr&&p.st==='done'?'phiên đã kết thúc':STT[p.st]||p.st}
function t0(p){return p.r?ms(p.r.start):null}
function dur(p){return p.r?p.r.dur||0:0}
function live(e,t,pre){e.dataset.t0=t;e.dataset.pre=pre;e.textContent=pre+fd((Date.now()-t)/1000);return e}
function people(){var a=[];D.floors.forEach(function(f,i){f.people.forEach(function(p){p.fl=i;p.room=roomOf(p);a.push(p)})});return a}
function byId(id){return people().filter(function(p){return p.id===id})[0]}
function uline(u){var a=['in '+fk(u.in),'out '+fk(u.out)+(u.think?' (think '+fk(u.think)+')':'')];
 [['cr',u.cr],['cw5m',u.cw5m],['cw1h',u.cw1h]].forEach(function(x){if(x[1])a.push(x[0]+' '+fk(x[1]))});return a.join(' · ')}
function row(p){var b=el('button','row'),s=t0(p);b.dataset.id=p.id;
 b.append(el('i','dot s-'+p.st),el('b',null,who(p)),p.st==='done'?el('em',null,usd(p.r&&p.r.usd)+' · '+fd(dur(p))):s==null?el('em'):live(el('em'),s,''),el('small',null,p.desc));
 b.setAttribute('aria-pressed',String(p.id===sel));b.setAttribute('aria-label',who(p)+', '+stx(p)+', '+p.desc);b.onclick=function(){pick(p.id)};return b}
function renderList(){FE.replaceChildren();
 D.floors.forEach(function(f,i){var b=el('button'),n=f.people.filter(function(p){return p.st!=='done'}).length;
  b.append(el('b',null,'T'+(i+1)+' · '+n+' đang làm'),el('span',null,f.project));b.title=f.project;b.setAttribute('aria-pressed',String(i===floor));
  b.onclick=function(){floor=i;fname=f.project;renderList()};FE.append(b)});
 var f=D.floors[floor],keep=GE.scrollTop;GE.replaceChildren();if(!f)return;
 RO.forEach(function(rm){var ps=f.people.filter(function(p){return p.room===rm}),act=ps.filter(function(p){return p.st!=='done'}),
  dn=ps.filter(function(p){return p.st==='done'}).sort(function(a,b){return b.end-a.end}),g=el('section','grp'),h=el('h4'),sw=el('i');
  sw.style.background=ROOMS[rm][1];h.append(sw,document.createTextNode(ROOMS[rm][0]),el('span',null,act.length+' đang làm · '+dn.length+' xong'));g.append(h);
  if(!act.length)g.append(el('p','none',rm==='mgr'?'Không có phiên nào đang mở':'Không ai đang làm'));
  act.forEach(function(p){g.append(row(p))});
  if(dn.length){var k=f.project+'|'+rm,d=el('details','done');d.append(el('summary',null,'Đã xong ('+dn.length+')'));d.open=!!doneOpen[k];
   d.ontoggle=function(){doneOpen[k]=d.open};dn.forEach(function(p){d.append(row(p))});g.append(d)}
  GE.append(g)});
 GE.scrollTop=keep}
function stat(k,v,sub){var d=el('div');d.append(el('small',null,k),el('b',null,v));if(sub)d.append(el('span','sub',sub));return d}
function renderPanel(keep){var p=byId(sel),y=keep&&PE.firstChild?PE.firstChild.scrollTop:0;PE.replaceChildren();
 if(!p){PE.append(el('div','empty','Chọn một nhân viên trong danh sách để xem chi tiết và log.'));return}
 var sc=el('div','scroll'),ph=el('div','ph'),meta=el('div','meta'),st=el('span','chip st'),r=p.r||{},s0=t0(p);
 st.append(el('i','dot s-'+p.st),document.createTextNode(stx(p)));
 meta.append(st,el('span','chip',p.type),el('span','chip',p.model||'?'),el('span','chip','Phòng '+ROOMS[p.room][0]),el('span','chip','T'+(p.fl+1)+' · '+D.floors[p.fl].project));
 ph.append(meta,el('h2',null,p.desc));
 if(p.st==='done'){var c=el('div','result'),rh=el('div','rh'),s=el('div','stats');
  rh.append(document.createTextNode(p.mgr?'Phiên kết thúc':'Kết quả'),el('span',null,p.verdict||r.verdict||'-'));c.append(rh);if(p.fin)c.append(el('p',null,p.fin));
  s.append(stat('Tổng chi phí',usd(r.usd)),stat('Tổng thời gian',fd(dur(p))),stat('Xong lúc',hm(s0==null?null:s0+dur(p)*1000)),
   stat('Bắt đầu',hm(s0)),stat('Lượt gọi API',String(r.calls||0)),stat('Tool call',String(r.tools||0)));c.append(s);ph.append(c)}
 else{var run=el('p','run'),b=el('b');if(s0==null)b.textContent='?';else live(b,s0,'');
  run.append(document.createTextNode('Bắt đầu '+hm(s0)+' · đã chạy '),b,document.createTextNode(' · '+usd(r.usd)+' đến giờ · '+(r.calls||0)+' lượt API'));
  ph.append(run);if(p.fin)ph.append(el('p','run',p.fin))}
 var kv=el('div','kv'),T=function(k){return r[k]||0};
 kv.append(stat('Input',fk(T('in'))),stat('Output',fk(T('out')),'gồm thinking '+fk(T('think'))),stat('Cache read',fk(T('cr'))),
  stat('Cache write 5m',fk(T('cw5m'))),stat('Cache write 1h',fk(T('cw1h'))),stat('Tổng token',fk(T('in')+T('out')+T('cr')+T('cw5m')+T('cw1h'))));
 ph.append(kv);var lh=el('div','logh');lh.append(el('span',null,'Log · mới nhất trước'),el('span',null,'Esc để đóng'));sc.append(ph,lh);
 if(!D.live)sc.append(el('div','note','Log: chạy bin/dashboard.sh --serve để xem log'));
 else{var ol=el('ol','log');(p.ev||[]).forEach(function(e){var li=el('li'),body=el('span'),line=el('span','u'),a=ms(e.at);
   body.append(document.createTextNode(e.t));
   if(e.d==null)line.append(a==null?el('span','live','⏱ đang chạy'):live(el('span','live'),a,'⏱ đang chạy '));else line.append(el('span','d',e.d<0?'—':'⏱ '+fd(e.d)));
   if(e.u)line.append(document.createTextNode(' · '+uline(e.u)));body.append(line);li.append(el('time',null,hm(a)),body);ol.append(li)});
  if(!ol.firstChild)sc.append(el('div','note','(chưa có log)'));sc.append(ol)}
 PE.append(sc);sc.scrollTop=y}
function pick(id){var p=byId(id);sel=id;opener=id;if(p){floor=p.fl;fname=D.floors[p.fl].project}renderList();renderPanel(false)}
document.addEventListener('keydown',function(e){if(e.key!=='Escape'||sel==null)return;var id=opener;sel=null;renderList();renderPanel(false);
 GE.querySelectorAll('button[data-id]').forEach(function(b){if(b.dataset.id===id)b.focus()})});
function tick(){document.querySelectorAll('[data-t0]').forEach(function(e){e.textContent=e.dataset.pre+fd((Date.now()-Number(e.dataset.t0))/1000)});setTimeout(tick,1000)}
function office(){try{D=JSON.parse(document.getElementById('od').textContent)}catch(x){D={floors:[]}}people();
 var i=D.floors.findIndex(function(f){return f.project===fname});floor=i>=0?i:Math.min(floor,Math.max(0,D.floors.length-1));
 renderList();renderPanel(true)}
office();tick();";

# --serve only: poll version.json; on a new version copy the new #od text into the page and call office(). Nothing outside #od is replaced.
def livejs: "var k=new URLSearchParams(location.search).get('k'),v=null,st=document.getElementById('st'),ag=document.getElementById('age');
function q(f){return fetch(f+'?k='+encodeURIComponent(k),{cache:'no-store'})}
function upd(t){var b=new DOMParser().parseFromString(t,'text/html').getElementById('od');
 if(!b){v=null;st.textContent='stale';return}
 document.getElementById('od').textContent=b.textContent;office()}
function poll(){q('version.json').then(function(r){return r.json()}).then(function(j){st.textContent='live';ag.textContent='dữ liệu lúc '+j.ts;
 if(j.version!==v){v=j.version;return q('index.html').then(function(r){return r.text()}).then(upd)}}).catch(function(){st.textContent='offline'})}
poll();setInterval(poll,5000);";

def esc: tostring | gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;") | gsub("\""; "&quot;") | gsub("'"; "&#39;");

"<!DOCTYPE html><html lang=vi><head><meta charset=utf-8><meta name=viewport content=\"width=device-width,initial-scale=1\"><title>Agent Office</title><style>\(css)</style></head><body>"
+ "<header><h1>Agent Office</h1><span class=tag>Generated \($now | esc)\(if $since != "" then " · since \($since | esc)" else "" end)</span>"
+ (if $live != "" then "<span class=tag><b id=st>live</b> <span id=age></span></span>" else "" end)
+ "<div class=legend aria-label=\"Chú thích trạng thái\"><span><i class=\"dot s-working\"></i>đang làm</span><span><i class=\"dot s-waiting\"></i>đang chờ</span><span><i class=\"dot s-done\"></i>xong</span></div></header>"
+ "<main><div class=card id=list role=region aria-label=\"Danh sách nhân viên\"><div class=floors id=floors role=group aria-label=\"Chọn tầng\"></div><div class=groups id=groups></div></div>"
+ "<section class=stage id=stage aria-label=\"Toà nhà văn phòng\"><div class=hint>Bấm vào nhân viên trong danh sách để xem chi tiết</div></section>"
+ "<aside class=card id=panel aria-live=polite></aside></main>"
+ "<div id=lb><script type=application/json id=od>\(office_data | tojson | gsub("<"; "\\u003c"))</script></div>"
+ "<script>\(js)</script>\(if $live != "" then "<script>\(livejs)</script>" else "" end)</body></html>"
