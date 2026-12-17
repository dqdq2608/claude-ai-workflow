# Input: none (jq -n). Args: $projects (array of {dir, report|null}), $logs (exec sessions, --serve only), $office (build_office data),
# $prices (slurped only so a broken lib/prices.json fails the render), $three (lib/vendor/three.min.js, inlined once outside #lb), $now, $since, $live ("" = static).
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
       | {project: $p, more: ($o.more[$p] // 0), people: (
           [($o.managers // [])[] | select(.project == $p) | .session as $s | $X[$s] as $x
            | ([$runs[] | select(.agent == "main" and .session == $s)] | first | rr) as $r
            | {id: $s, mgr: true, sess: $s, kind, type: "main", desc: ((if .kind == "execute" then "Execute" else "Chat" end) + " · phiên " + $s[:8]),
               model: $r.model, st: .status, end: ($t0 - .mt), r: $r,
               verdict: (if $x.res then (if $x.res.err or $x.res.sub != "success" then "error" else "done" end) else null end),
               fin: (if $live != "" and ($x.res.h // "") != "" then $x.res.h | lgtn(400) else null end),
               ev: (if $live == "" then [] else [$x.ev[]? | {t: lgt, at: null, d: -1, u: null}] end)}]
         + [($o.employees // [])[] | select(.project == $p)
            | {id, mgr: false, sess: .session, type: (.type | lgto(80)), desc: (.desc | lgto(200)), model: (.model | lgto(80)), st: (if .finished then "done" elif .mt < 120 then "working" elif .mt < 1800 then "waiting" else "stalled" end),
               end: ($t0 - .mt), r: ($R[.id | tostring] | rr),
               fin: (if $live != "" and .fin != null then .fin | lgtn(400) else null end),
               ev: (if $live == "" then [] else [.ev[]? | {t: (.t | lgt), at, d, u, mid}] | dedup end)}])}],
     msgs: [($o.msgs // [])[] | {session, at, kind, from: (.from | lgto(200)), to: (.to | lgto(200)), text: (.text | lgt)}]};

def mono: "'JetBrains Mono',ui-monospace,monospace";
def css: ":root{--bg:#EEF1F6;--surface:#FFFFFF;--sunk:#E3E8F0;--line:#CCD4E1;--fg:#172033;--muted:#566178;--accent:#3B63E8;--work:#3B82F6;--wait:#D99A00;--done:#22A05B;--stall:#8A93A5}
@media(prefers-color-scheme:dark){:root{--bg:#10151F;--surface:#171E2B;--sunk:#0C1018;--line:#2B3548;--fg:#E8EDF6;--muted:#97A3B8;--accent:#7C9BFF;--work:#60A5FA;--wait:#F2B530;--done:#3CCB7F;--stall:#7C879B;color-scheme:dark}}
*{box-sizing:border-box}html,body{height:100%}
body{background:var(--bg);color:var(--fg);font:14px/1.5 'Inter',system-ui,sans-serif;display:flex;flex-direction:column;margin:0;padding:12px 16px;gap:10px}
header{display:flex;align-items:center;gap:12px;flex-wrap:wrap}h1{font:700 20px/1.2 system-ui,sans-serif;margin:0}
.tag{font:500 11px/1 \(mono);color:var(--muted);border:1px solid var(--line);border-radius:4px;padding:5px 7px}
.legend{display:flex;gap:14px;margin-left:auto;flex-wrap:wrap;color:var(--muted);font-size:13px}
.dot{display:inline-block;flex:none;width:9px;height:9px;border-radius:50%;margin-right:6px;vertical-align:1px}
.s-working{background:var(--work)}.s-waiting{background:var(--wait)}.s-done{background:var(--done)}.s-stalled{background:var(--stall)}
main{flex:1;min-height:0;display:grid;grid-template-columns:270px minmax(0,1fr) 400px;grid-template-areas:'list stage panel';gap:12px}
.card{min-width:0;display:flex;flex-direction:column;background:var(--surface);border:1px solid var(--line);border-radius:10px;overflow:hidden}
#list{grid-area:list}#panel{grid-area:panel}.stage{grid-area:stage}
.stage{position:relative;min-width:0;min-height:320px;border:1px solid var(--line);border-radius:10px;overflow:hidden;background:var(--sunk)}
.hint{position:absolute;top:10px;left:10px;font-size:12px;color:var(--muted);background:var(--surface);padding:4px 8px;border-radius:6px}
.stage canvas{position:absolute;inset:0;display:block;width:100%;height:100%;cursor:grab;touch-action:none}.stage canvas:active{cursor:grabbing}
.nowebgl{position:absolute;inset:0;display:grid;place-items:center;color:var(--muted);padding:24px;text-align:center}.nowebgl[hidden]{display:none}
.feed{position:absolute;top:10px;right:10px;width:min(330px,60%);background:var(--surface);opacity:.94;border:1px solid var(--line);border-radius:8px;padding:8px 10px;font-size:12px}
.feed h3{margin:0 0 6px;font:600 11px/1.2 system-ui,sans-serif;text-transform:uppercase;letter-spacing:.06em;color:var(--muted)}
.feed ol{list-style:none;margin:0;padding:0;display:grid;gap:4px}.feed li{display:grid;grid-template-columns:54px minmax(0,1fr);gap:6px;overflow-wrap:anywhere;line-height:1.4}
.feed time{color:var(--muted);font:400 11px/1.4 \(mono)}.feed .to{color:var(--accent);font-weight:600}.feed .back{color:var(--done);font-weight:600}.feed p{margin:6px 0 0;color:var(--muted);font-size:11px}
@media(max-width:600px){.feed{display:none}}
button{font:inherit;cursor:pointer}button:focus-visible,summary:focus-visible{outline:2px solid var(--accent);outline-offset:2px}
.floors{display:flex;gap:6px;padding:10px;border-bottom:1px solid var(--line);flex-wrap:wrap;max-height:210px;overflow-y:auto}
.floors button{flex:1 1 110px;min-width:0;font:500 12px/1.3 system-ui,sans-serif;color:var(--fg);background:var(--sunk);border:1px solid transparent;border-radius:6px;padding:7px 9px;text-align:left}
.floors button b{display:block;font:600 11px/1.2 \(mono);color:var(--muted)}
.floors button>span,.floors button small{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.floors button small{color:var(--muted);font-size:10.5px}
.floors button.off{opacity:.62}.floors button.off b{font-style:italic}
.floors button.tog{flex:1 1 100%;text-align:center;background:none;border:1px dashed var(--line);color:var(--accent);font-weight:600}
.cn{margin-right:8px;white-space:nowrap;color:var(--fg);font-weight:500}
.sess{display:flex;gap:6px;padding:8px 10px;border-bottom:1px solid var(--line);flex-wrap:wrap;max-height:110px;overflow-y:auto}.sess[hidden]{display:none}
.sess button{font:500 12px/1.3 system-ui,sans-serif;color:var(--fg);background:var(--sunk);border:1px solid transparent;border-radius:14px;padding:5px 10px;text-align:left}
.sess button[aria-pressed=true]{background:var(--surface);border-color:var(--accent)}
.sw{display:inline-block;width:9px;height:9px;border-radius:2px;margin-right:5px}
.stall{font:600 11px/1 system-ui,sans-serif;color:var(--surface);background:var(--stall);border-radius:4px;padding:3px 6px}
.stag{display:inline-block;font:600 10.5px/1 \(mono);color:var(--fg);border:1px solid;border-radius:4px;padding:2px 4px;margin-right:6px}
.cap{margin:8px 4px 4px;padding-top:8px;border-top:1px dashed var(--line);color:var(--muted);font-size:12px}
.floors button[aria-pressed=true]{background:var(--surface);border-color:var(--accent)}.floors button[aria-pressed=true] b{color:var(--accent)}
.groups{overflow-y:auto;flex:1;min-height:0;padding:4px 6px 10px}
.grp{border-bottom:1px solid var(--line);padding-bottom:6px}.grp:last-child{border-bottom:0}
.grp h4{display:flex;flex-wrap:wrap;align-items:center;gap:8px;margin:10px 6px 4px;font:600 12px/1.2 system-ui,sans-serif;text-transform:uppercase;letter-spacing:.06em}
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
.empty button{background:var(--accent);color:#fff;border:0;border-radius:6px;padding:10px 14px;min-height:44px;font-weight:600}
@media(max-width:1200px){main{grid-template-columns:minmax(0,1fr) minmax(0,1.3fr);grid-template-rows:minmax(380px,58vh) minmax(0,auto);grid-template-areas:'stage stage' 'list panel'}.card{max-height:70vh}}
.tolist{display:none;position:sticky;top:0;z-index:1;width:100%;background:var(--surface);color:var(--accent);border:0;border-bottom:1px solid var(--line);text-align:left;padding:10px 16px}
@media(max-width:720px){main{grid-template-columns:1fr;grid-template-rows:auto minmax(280px,45vh) auto;grid-template-areas:'list' 'stage' 'panel';flex:none}html,body{height:auto}body{padding:8px}.floors,.sess{flex:none;flex-wrap:nowrap;overflow-x:auto;max-height:none}.floors button,.floors button.tog,.sess button{flex:none;max-width:60vw;white-space:nowrap}button,.row,summary{min-height:44px}.tolist{display:block}}
@media(prefers-reduced-motion:reduce){*{transition:none!important}}";

# 3D office (three.js inlined once in <script id=three>). Port of prototype v7: per floor 4 rooms (2x2) around a cross corridor, elevator at its left end,
# 6 desks and a lounge per room. makeOffice() runs once (one renderer); S.apply() adds/updates/removes floors and avatars BY ID on every office() call.
# No WebGL (or THREE missing): the try/catch hides the canvas, S stays null and the list/panel work alone. Labels are canvas fillText sprites (no HTML).
# feed(): "Giao tiếp" list (last 6 msgs, textContent) + envelope animation only for msgs newer than the previous data version.
def scene: "var S=null,CV=document.getElementById('cv'),lastAt=null;
try{S=makeOffice(CV)}catch(x){S=null;CV.style.display='none';document.getElementById('nogl').hidden=false}
function nm(id,s){if(id==='main'){var m=people().filter(function(p){return p.mgr&&p.sess===s})[0];return m?who(m):'★ main'}var p=id!=null&&byId(id);return p?who(p):id||'?'}
function parked(st){return st==='done'||st==='stalled'}
function dimmed(p){return fs!=null&&p.sess!==fs}
function feed(){var m=(D.msgs||[]).filter(function(x){return ms(x.at)!=null}).sort(function(a,b){return ms(b.at)-ms(a.at)}),ol=document.getElementById('feedl');ol.replaceChildren();
 m.filter(function(x){return fs==null||x.session===fs}).slice(0,6).forEach(function(x){var li=el('li'),s=el('span');
  s.append(el('span',x.kind==='report'?'back':'to',nm(x.from,x.session)+' → '+nm(x.to,x.session)),document.createTextNode(' · '+(x.text||'')));li.append(el('time',null,hm(ms(x.at))),s);ol.append(li)});
 var top=m.length?ms(m[0].at):0;
 if(lastAt!=null&&S)m.filter(function(x){return ms(x.at)>lastAt}).slice(0,6).reverse().forEach(function(x){S.comm(x)});
 lastAt=Math.max(lastAt||0,top)}
function makeOffice(cv){
 var T=THREE,FH=4.2,W=21.6,DP=19.4,SPEED=2.8,RW=8.6,RD=7.6,HD=RD/2,STAY=600000,LMAX=6,DOOR_X=-2.4,LANE_T=1.15,DESK_T=[-2.6,-.4],DESK_X=[-2.9,-.6,1.7],
  LOUNGE=[[.9,1.95],[2.05,1.95],[3.2,1.95],[.9,2.85],[2.05,2.85],[3.2,2.85]],
  RP={mgr:[-5.4,4.9,0xD9E2EF],plan:[-5.4,-4.9,0xDCE6F7],impl:[5.4,-4.9,0xF6E3CF],review:[5.4,4.9,0xE8DDF5]},
  COLOR={main:0x3B63E8,implementer:0xF2994A,reviewer:0x9B6BDF,'security-reviewer':0xE0525F,'architect-reviewer':0x2BB3A3,'test-strategist':0x5BBF4A,
   'requirements-critic':0x2A9FD6,Explore:0x8C99B0,'web-fetch':0xA3B1C6,runner:0xC2A05A},STC={working:0x3B82F6,waiting:0xE6A400,done:0x22A05B,stalled:0x8A93A5};
 var r=new THREE.WebGLRenderer({canvas:cv,antialias:true});
 r.setPixelRatio(Math.min(window.devicePixelRatio||1,2));r.shadowMap.enabled=true;r.shadowMap.type=T.PCFSoftShadowMap;
 var sc=new T.Scene(),cam=new T.PerspectiveCamera(42,1,.1,250),sun=new T.DirectionalLight(0xffffff,.75);sc.background=new T.Color(0xDCE3EE);
 sc.add(new T.HemisphereLight(0xffffff,0xB9C3D6,.85));sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);
 Object.assign(sun.shadow.camera,{left:-15,right:15,top:14,bottom:-14});sun.shadow.camera.updateProjectionMatrix();sc.add(sun,sun.target);
 function M(c){return new T.MeshStandardMaterial({color:c,roughness:.85})}
 function box(w,h,d,c){var m=new T.Mesh(new T.BoxGeometry(w,h,d),M(c));m.castShadow=m.receiveShadow=true;return m}
 function at(o,x,y,z){o.position.set(x,y,z);return o}
 function V(x,z){return new T.Vector3(x,0,z)}
 function flat(w,d,c,x,z,y){var m=new T.Mesh(new T.PlaneGeometry(w,d),M(c));m.rotation.x=-Math.PI/2;m.position.set(x,y||.005,z);m.receiveShadow=true;return m}
 // room-local coords: lx across the room, t from the far wall (-HD) to the door wall (+HD) that faces the corridor
 function W_(k,lx,t){var R=RP[k];return V(R[0]+lx,R[1]+(R[1]<0?1:-1)*t)}
 var ELEV=V(-W/2+.8,0),FL={},nodes={},flights=[],first=true,cur=-1;
 function drop(o){if(!o)return;if(o.parent)o.parent.remove(o);o.traverse(function(x){if(x.geometry)x.geometry.dispose();if(x.material){if(x.material.map)x.material.map.dispose();x.material.dispose()}})}
 function label(text,size,dark){if(text.length>48)text=text.slice(0,47)+'…';
  var c=document.createElement('canvas'),x=c.getContext('2d'),f=44*size,font='600 '+f+'px Inter, system-ui, sans-serif';
  x.font=font;c.width=Math.ceil(x.measureText(text).width)+36;c.height=f+26;x.font=font;
  x.fillStyle=dark?'#172033':'#ffffff';x.beginPath();if(x.roundRect)x.roundRect(0,0,c.width,c.height,16);else x.rect(0,0,c.width,c.height);x.fill();
  x.fillStyle=dark?'#ffffff':'#172033';x.textBaseline='middle';x.fillText(text,18,c.height/2+2);
  var s=new T.Sprite(new T.SpriteMaterial({map:new T.CanvasTexture(c),depthTest:false}));s.scale.set(c.width/c.height*.42*size,.42*size,1);s.renderOrder=10;return s}
 function mkFloor(){var g=new T.Group(),F={g:g,desk:{},spots:{},lab:null,txt:'',i:0};sc.add(g);
  g.add(at(box(W,.3,DP,0xC9D1DD),0,-.15,0),at(box(.3,2.6,1.8,0x9AA6B8),-W/2+.15,1.3,0),at(box(.1,.25,.25,0x4ADE80),-W/2+.32,2.75,.6),at(label('Thang máy',.8,false),-W/2+.6,3.2,0));
  RO.forEach(function(k){var R=RP[k],d=R[1]<0?1:-1,big=k==='mgr',gl=DOOR_X-.85,gr=DOOR_X+.85;F.desk[k]=[];F.spots[k]=Array(LMAX).fill(null);
   function wall(lx,t,w,dp){g.add(at(box(w,1.1,dp,0xF2F4F8),R[0]+lx,.55,R[1]+d*t))}
   g.add(flat(RW,RD,R[2],R[0],R[1],.01));
   wall(0,-HD,RW+.15,.15);wall(-RW/2,0,.15,RD);wall(RW/2,0,.15,RD);wall((-RW/2+gl)/2,HD,gl+RW/2,.15);wall((gr+RW/2)/2,HD,RW/2-gr,.15);   // door: 1.7 gap at DOOR_X
   var lc=W_(k,2.05,2.4),so=W_(k,2.05,3.4),pl=W_(k,-RW/2+.5,-HD+.5),sg=W_(k,0,-HD),ls=W_(k,2.05,1.2);
   g.add(flat(3.7,2.1,0xF4EBDD,lc.x,lc.z,.02),at(box(2.8,.42,.6,0x5B6B8C),so.x,.21,so.z),at(label('khu nghỉ',.6,false),ls.x,.9,ls.z));
   g.add(at(new T.Mesh(new T.SphereGeometry(.45,12,9),M(0x4E9F5D)),pl.x,.85,pl.z),at(box(.45,.45,.45,0xB6714A),pl.x,.22,pl.z),at(label(ROOMS[k][0],1.2,false),sg.x,2.4,sg.z));
   for(var i=0;i<6;i++){var q=W_(k,DESK_X[i%3],DESK_T[Math.floor(i/3)]),dk=at(new T.Group(),q.x,0,q.z);
    dk.add(at(box(big?1.8:1.5,.09,.9,big?0x7A5A43:0xC9A27E),0,.78,0),at(box(.08,.78,.8,0x6B7280),-.68,.39,0),at(box(.08,.78,.8,0x6B7280),.68,.39,0),
     at(box(.72,.46,.06,0x222833),0,1.13,.22),at(box(.55,.1,.5,0x394357),0,.45,-.85),at(box(.55,.6,.08,0x394357),0,.8,-1.1));g.add(dk)}});
  return F}
 function desk(n){var A=n.F.desk[n.rm],i=A.indexOf(null);if(i<0)i=A.push(null)-1;A[i]=n.p.id;n.dk=i;
  // shortcut: 6 desks per room, a 7th+ concurrent employee shares desk i%6 (avatars overlap); add a desk row when rooms often hold more than 6
  var j=i%6,q=W_(n.rm,DESK_X[j%3],DESK_T[Math.floor(j/3)]);n.seat=V(q.x,q.z-.85)}
 function freeDesk(n){if(n.dk!=null){n.F.desk[n.rm][n.dk]=null;n.dk=null}}
 function spot(n){var A=n.F.spots[n.rm],i=A.indexOf(n.p.id);   // lounge cap LMAX per room: the earliest finisher leaves first
  if(i<0){i=A.indexOf(null);
   if(i<0){var o=null;A.forEach(function(id){var m=nodes[id];if(m&&(!o||m.p.end<o.p.end))o=m});if(o)leave(o);i=Math.max(0,A.indexOf(null))}
   A[i]=n.p.id}
  return W_(n.rm,LOUNGE[i][0],LOUNGE[i][1])}
 function freeSpot(n){var A=n.F.spots[n.rm],i=A.indexOf(n.p.id);if(i>=0)A[i]=null}
 // routes: seat -> beside the desk -> room lane -> door -> corridor -> elevator (and back); lounge trips stay inside the room
 function walk(n,dest,then){var k=n.rm,lane=function(x){return W_(k,x-RP[k][0],LANE_T)},door=[W_(k,DOOR_X,LANE_T),W_(k,DOOR_X,HD),W_(k,DOOR_X,HD+1)],pts=[],side;
  if(n.loc==='seat'&&n.seat){side=V(n.seat.x+1.15,n.seat.z);pts.push(side,lane(side.x))}
  else if(n.loc==='elev')pts.push(V(door[2].x,0),door[2],door[1],door[0]);
  else pts.push(lane(n.pos.x));
  if(dest==='elev')pts.push(door[0],door[1],door[2],V(door[2].x,0),ELEV.clone());
  else if(dest==='seat'){side=V(n.seat.x+1.15,n.seat.z);pts.push(lane(side.x),side,n.seat.clone())}
  else{var s=spot(n);pts.push(lane(s.x),s)}
  n.loc=dest;n.path=pts;n.mode='walk';n.then=then}
 function leave(n){freeSpot(n);walk(n,'elev','gone')}
 function kill(n){freeDesk(n);freeSpot(n);n.gone=true;drop(n.av);delete nodes[n.p.id]}
 function add(p,F){var av=new T.Group(),
  body=at(new T.Mesh(new T.CapsuleGeometry(.27,.5,6,14),M(p.mgr?COLOR.main:COLOR[p.type]||0x8C99B0)),0,.85,0),head=at(new T.Mesh(new T.SphereGeometry(.24,20,14),M(0xF1C9A5)),0,1.5,0),
  legs=[-.12,.12].map(function(x){var g=at(new T.Group(),x,.5,0);g.add(at(box(.13,.45,.15,0x2E3648),0,-.22,0));return g}),
  beacon=at(new T.Mesh(new T.SphereGeometry(.14,16,12),new T.MeshStandardMaterial({emissiveIntensity:1.1})),0,2.15,0),
  ring=at(new T.Mesh(new T.TorusGeometry(.6,.05,8,40),new T.MeshBasicMaterial({color:0x3B63E8})),0,.03,0);
  ring.rotation.x=Math.PI/2;ring.visible=false;body.castShadow=head.castShadow=true;body.userData.id=head.userData.id=p.id;
  [-.08,.08].forEach(function(x){av.add(at(new T.Mesh(new T.SphereGeometry(.032,8,6),new T.MeshBasicMaterial({color:0x1B2230})),x,1.53,.215))});
  av.add(body,head,legs[0],legs[1],beacon,ring);F.g.add(av);
  var n=nodes[p.id]={p:p,F:F,rm:p.room,av:av,body:body,head:head,legs:legs,beacon:beacon,ring:ring,tag:null,txt:'',bub:null,dk:null,seat:null,pos:new T.Vector3(),
   loc:'seat',path:[],mode:'sit',t:0,prev:p.st,ph:Math.random()*6,doneAt:(p.end||0)*1000};
  if(parked(p.st)){n.pos.copy(spot(n));n.loc='lounge';n.mode='stand'}   // finished before this page saw it: starts in the lounge
  else{desk(n);n.pos.copy(n.seat);if(!first){n.pos.copy(ELEV);n.loc='elev';walk(n,'seat','sit')}}   // new on a swap: elevator -> corridor -> room -> desk
  av.position.copy(n.pos);return n}
 function tag(n){var p=n.p,t=who(p)+(p.st==='done'?'  ✓ '+usd(p.r&&p.r.usd)+' · '+fd(dur(p)):'');if(t===n.txt)return;
  drop(n.tag);n.txt=t;n.tag=at(label(t,.75,true),0,2.6,0);n.tag.visible=n.F.i===floor;n.av.add(n.tag)}
 function apply(){var now=Date.now(),seen={},fs={};
  D.floors.forEach(function(f,i){var F=FL[f.project]||(FL[f.project]=mkFloor()),t='T'+(i+1)+' · '+(f.project.split('/').pop()||f.project);fs[f.project]=1;F.i=i;F.g.position.y=i*FH;
   if(F.txt!==t){drop(F.lab);F.txt=t;F.lab=at(label(t,1.1,true),0,3.6,-DP/2+.3);F.g.add(F.lab)}});
  people().sort(function(a,b){return a.end-b.end}).forEach(function(p){var n=nodes[p.id],F=FL[D.floors[p.fl].project];seen[p.id]=1;
   if(n&&(n.F!==F||n.rm!==p.room||(n.gone&&!parked(p.st)))){kill(n);n=null}   // moved, or resumed after leaving: comes back in by the elevator
   if(!n){if(p.st==='stalled'||p.st==='done'&&now-p.end*1000>STAY)return;n=add(p,F)}   // already stalled when first seen: list and panel only
   n.p=p;if(n.gone)return;
   var c=STC[p.st]||STC.waiting;n.beacon.material.color.setHex(c);n.beacon.material.emissive.setHex(c);
   if(n.prev!==p.st){if(parked(p.st)){if(!parked(n.prev)){freeDesk(n);n.doneAt=now;n.mode=p.mgr||p.st==='stalled'?'rest':'cheer';n.t=0}}   // ended manager and stalled rest, no celebration
    else if(parked(n.prev)){freeSpot(n);desk(n);walk(n,'seat','sit')}
    n.prev=p.st}
   tag(n)});
  Object.keys(nodes).forEach(function(id){if(!seen[id])kill(nodes[id])});
  Object.keys(FL).forEach(function(k){if(!fs[k]){drop(FL[k].g);delete FL[k]}});
  first=false;fade()}
 // floors above the current one hidden, floors below faded; the camera eases to the current floor
 var th=.4,phi=.9,rad=32,tgt=new T.Vector3(0,.8,0),want=tgt.clone();
 function fade(){cur=floor;want.set(0,floor*FH+.8,0);
  Object.keys(FL).forEach(function(k){var F=FL[k],on=F.i===floor;F.g.visible=F.i<=floor;
   F.g.traverse(function(o){if(o.isSprite){o.visible=on;return}var m=o.material;if(m&&m.isMeshStandardMaterial){m.transparent=!on;m.opacity=on?1:.14;m.depthWrite=on}})});
  Object.keys(nodes).forEach(function(id){shade(nodes[id])})}
 // session filter: avatar and labels of other sessions are dimmed (needsUpdate: three recompiles when transparency flips)
 function shade(n){var dm=dimmed(n.p),on=n.F.i===floor;n.av.traverse(function(o){var m=o.material;if(!m)return;
  var a=(dm?.25:1)*(on||o.isSprite||!m.isMeshStandardMaterial?1:.14),tr=a<1||!!o.isSprite;if(m.transparent!==tr){m.transparent=tr;m.needsUpdate=true}m.opacity=a;m.depthWrite=a===1})}
 function place(){cam.position.set(tgt.x+rad*Math.sin(phi)*Math.sin(th),tgt.y+rad*Math.cos(phi),tgt.z+rad*Math.sin(phi)*Math.cos(th));cam.lookAt(tgt);
  sun.position.set(tgt.x-12,tgt.y+24,tgt.z+14);sun.target.position.copy(tgt)}
 // hand-written drag-orbit, wheel and pinch zoom; a click without drag raycasts and selects like the list button
 var drag=null,moved=0,pinch=0,ptrs=new Map();
 cv.addEventListener('pointerdown',function(e){cv.setPointerCapture(e.pointerId);ptrs.set(e.pointerId,e);drag={x:e.clientX,y:e.clientY};moved=0});
 cv.addEventListener('pointermove',function(e){if(!ptrs.has(e.pointerId))return;ptrs.set(e.pointerId,e);
  if(ptrs.size===2){var v=Array.from(ptrs.values()),d=Math.hypot(v[0].clientX-v[1].clientX,v[0].clientY-v[1].clientY);if(pinch)rad=Math.min(60,Math.max(9,rad*pinch/d));pinch=d;moved=99;return}
  var dx=e.clientX-drag.x,dy=e.clientY-drag.y;moved+=Math.abs(dx)+Math.abs(dy);th-=dx*.006;phi=Math.min(1.35,Math.max(.35,phi-dy*.005));drag={x:e.clientX,y:e.clientY}});
 function up(e){ptrs.delete(e.pointerId);pinch=0;if(moved>=6||e.type!=='pointerup')return;
  var b=cv.getBoundingClientRect(),rc=new T.Raycaster(),hs=[];rc.setFromCamera(new T.Vector2((e.clientX-b.left)/b.width*2-1,-(e.clientY-b.top)/b.height*2+1),cam);
  Object.keys(nodes).forEach(function(id){var n=nodes[id];if(!n.gone&&n.F.i===floor)hs.push(n.body,n.head)});
  var h=rc.intersectObjects(hs,false)[0];if(h)pick(h.object.userData.id)}
 cv.addEventListener('pointerup',up);cv.addEventListener('pointercancel',up);
 cv.addEventListener('wheel',function(e){e.preventDefault();rad=Math.min(60,Math.max(9,rad*(1+e.deltaY*.001)))},{passive:false});
 // communication: envelope on a dashed arc (blue task/send, green report), speech bubbles at both ends
 function bubble(n,text){if(n.gone)return;drop(n.bub);n.bub=at(label(text.length>36?text.slice(0,35)+'…':text,.72,false),0,3.15,0);n.bub.visible=n.F.i===floor;n.bubT=3;n.av.add(n.bub);shade(n)}
 function end(id,s){if(id==='main'){var k=Object.keys(nodes).filter(function(k){return nodes[k].p.mgr&&nodes[k].p.sess===s})[0];return k?nodes[k]:null}return id!=null&&nodes[id]||null}
 function comm(m){var a=end(m.from,m.session),b=end(m.to,m.session),back=m.kind==='report';if(!a||!b||a===b||a.gone||b.gone||a.F!==b.F)return;
  var col=back?0x22A05B:0x3B63E8,env=new T.Group(),line=new T.Line(new T.BufferGeometry(),new T.LineDashedMaterial({color:col,dashSize:.25,gapSize:.15,transparent:true}));
  env.add(new T.Mesh(new T.BoxGeometry(.42,.28,.05),new T.MeshStandardMaterial({color:0xffffff,emissive:col,emissiveIntensity:.35})),at(new T.Mesh(new T.BoxGeometry(.42,.07,.06),new T.MeshBasicMaterial({color:col})),0,.1,0));
  env.visible=line.visible=a.F.i===floor;a.F.g.add(env,line);flights.push({a:a,b:b,env:env,line:line,back:back,t:0,fade:.8});bubble(a,m.text||(back?'báo cáo':'giao việc'))}
 function fly(dt){for(var i=flights.length-1;i>=0;i--){var f=flights[i],p0=f.a.pos.clone().setY(1.9),p2=f.b.pos.clone().setY(1.9),p1=p0.clone().lerp(p2,.5).setY(4.4),
   bz=function(u){return p0.clone().multiplyScalar((1-u)*(1-u)).add(p1.clone().multiplyScalar(2*u*(1-u))).add(p2.clone().multiplyScalar(u*u))};
   if(f.t<1){f.t=Math.min(1,f.t+dt/1.8);f.env.position.copy(bz(f.t));f.env.rotation.y+=dt*3;
    var pts=[];for(var k=0;k<=24;k++)pts.push(bz(f.t*k/24));f.line.geometry.setFromPoints(pts);f.line.computeLineDistances();
    if(f.t>=1){drop(f.env);bubble(f.b,f.back?'đã nhận báo cáo':'đã nhận việc')}}
   else{f.fade-=dt;f.line.material.opacity=Math.max(0,f.fade/.8);if(f.fade<=0){drop(f.line);flights.splice(i,1)}}}}
 var still=matchMedia('(prefers-reduced-motion: reduce)').matches,last=0,chk=0;   // reduced motion: no jumps, no bobbing
 function size(){var w=cv.clientWidth,h=cv.clientHeight;if(!w||!h)return;r.setSize(w,h,false);cam.aspect=w/h;cam.updateProjectionMatrix()}
 new ResizeObserver(size).observe(cv);size();
 r.setAnimationLoop(function(tm){var s=tm/1000,dt=Math.min(.05,Math.max(0,s-last)),now=Date.now();last=s;if(floor!==cur)fade();
  if(s-chk>1){chk=s;Object.keys(nodes).forEach(function(id){var n=nodes[id];if(!n.gone&&parked(n.p.st)&&n.mode==='stand'&&now-n.doneAt>STAY)leave(n)})}   // lounge stay: 10 min
  tgt.lerp(want,.08);place();
  Object.keys(nodes).forEach(function(id){var n=nodes[id],y=0,sw=0;if(!n||n.gone)return;n.ring.visible=id===sel;
   if(n.bub&&(n.bubT-=dt)<=0){drop(n.bub);n.bub=null}
   if(n.mode==='walk'){var d=n.path[0].clone().sub(n.pos),L=d.length(),st=SPEED*dt;
    if(L<=st){n.pos.copy(n.path.shift());if(!n.path.length){n.mode=n.then;n.av.rotation.y=0}}else{d.multiplyScalar(st/L);n.pos.add(d);n.av.rotation.y=Math.atan2(d.x,d.z)}
    sw=Math.sin(s*11)*.6;y=still?0:Math.abs(Math.sin(s*11))*.05}
   else if(n.mode==='cheer'||n.mode==='rest'){n.t+=dt;if(n.mode==='cheer'&&!still){y=Math.abs(Math.sin(n.t*8))*.45;n.av.rotation.y=n.t*4}
    if(n.t>1.4){n.av.rotation.y=0;walk(n,'lounge','stand')}}
   else if(n.mode==='sit')y=-.12+(!still&&n.p.st==='working'?Math.abs(Math.sin(s*3+n.ph))*.07:0);
   else if(n.mode==='gone'){n.gone=true;freeSpot(n);drop(n.av);if(sel===id)renderPanel(true);return}   // left the building: list only
   n.legs[0].rotation.x=sw;n.legs[1].rotation.x=-sw;n.av.position.set(n.pos.x,y,n.pos.z);
   n.beacon.scale.setScalar(!still&&n.p.st==='waiting'?1+Math.sin(s*4)*.18:1)});
  fly(dt);r.render(sc,cam)});
 place();
 return {apply:apply,comm:comm,has:function(id){return !!nodes[id]&&!nodes[id].gone}}}
";

# Office UI: list (floors -> rooms -> active, then Đã xong), right panel. DOM creation and textContent only (never innerHTML).
# office() re-reads #od; the live swap replaces #od's text and calls it again: selection (by id), open groups and scroll positions live in JS/DOM outside #lb.
def js: "var ROOMS={mgr:['Quản lý','#8FA8D6'],plan:['Planning','#7FA3E0'],impl:['Implement','#E5A66B'],review:['Review','#A98AD8']},RO=['mgr','plan','impl','review'],
IMPL=['implementer','runner'],REV=['reviewer','security-reviewer'],STT={working:'đang làm',waiting:'đang chờ',done:'xong',stalled:'dừng dở'};
var D={floors:[]},sel=null,opener=null,floor=0,fname=null,doneOpen={};
var ALL=[],showAll=false,fs=null,SC=Object.create(null),nSC=0,ACC=['#8B5CF6','#EC4899','#14B8A6','#F97316'];
var FE=document.getElementById('floors'),SE=document.getElementById('sess'),GE=document.getElementById('groups'),PE=document.getElementById('panel');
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
// msgs as log lines at both ends: sender '→ <to>: text', receiver '← <from> giao|báo cáo: text'; a manager owns 'main'/null ends of its own session only. Pure: lab(id,session) names an end.
function msgLines(p,msgs,lab){var me=function(id,m){return p.mgr?(id==='main'||id==null||id===p.id)&&p.sess===m.session:id!=null&&id===p.id},a=[];
 (msgs||[]).forEach(function(m){var x=m.text||'';
  if(me(m.from,m))a.push({t:'→ '+lab(m.to,m.session)+': '+x,at:m.at,d:-1,u:null});
  if(me(m.to,m))a.push({t:'← '+lab(m.from,m.session)+(m.kind==='report'?' báo cáo: ':' giao: ')+x,at:m.at,d:-1,u:null})});
 return a}
function uline(u){var a=['in '+fk(u.in),'out '+fk(u.out)+(u.think?' (think '+fk(u.think)+')':'')];
 [['cr',u.cr],['cw5m',u.cw5m],['cw1h',u.cw1h]].forEach(function(x){if(x[1])a.push(x[0]+' '+fk(x[1]))});return a.join(' · ')}
function row(p){var b=el('button','row'),s=t0(p);b.dataset.id=p.id;
 b.append(el('i','dot s-'+p.st),el('b',null,who(p)),p.st==='stalled'?el('span','stall','dừng dở'):p.st==='done'?el('em',null,usd(p.r&&p.r.usd)+' · '+fd(dur(p))):s==null?el('em'):live(el('em'),s,''),el('small',null,p.desc));
 b.setAttribute('aria-pressed',String(p.id===sel));b.setAttribute('aria-label',who(p)+', '+stx(p)+', '+p.desc);b.onclick=function(){pick(p.id)};return b}
function cnt(ps){var c={working:0,waiting:0,done:0,stalled:0};ps.forEach(function(p){c[p.st]++});return c}
function counts(e,c){[['working',' làm'],['waiting',' chờ']].forEach(function(x){var s=el('span','cn');s.append(el('i','dot s-'+x[0]),document.createTextNode(c[x[0]]+x[1]));e.append(s)});return e}
// session ids of a floor, the ones with working or waiting people first
function sessions(f){var ids=[],busy={};f.people.forEach(function(p){if(ids.indexOf(p.sess)<0)ids.push(p.sess);if(p.st==='working'||p.st==='waiting')busy[p.sess]=1});
 return ids.sort(function(a,b){return (busy[a]?0:1)-(busy[b]?0:1)})}
function sid(s){return String(s).slice(0,8)}
function tog(){var b=el('button','tog',showAll?'Chỉ tầng hoạt động ('+ALL.filter(active).length+')':'Hiện tất cả ('+ALL.length+')');
 b.setAttribute('aria-pressed',String(showAll));b.onclick=function(){showAll=!showAll;show()};return b}
function renderFloors(){FE.replaceChildren();
 D.floors.forEach(function(f,i){var on=active(f),b=el('button',on?'':'off'),h=el('b',null,'T'+(i+1)+' ');
  if(on)counts(h,cnt(f.people));else h.append(document.createTextNode('· không hoạt động 24h'));
  b.append(h,el('span',null,f.project.split('/').pop()||f.project),el('small',null,f.project));b.title=f.project;b.setAttribute('aria-pressed',String(i===floor));
  b.onclick=function(){if(fname!==f.project)fs=null;fname=f.project;show()};FE.append(b)});
 FE.append(tog())}
function renderSess(f){var ids=f?sessions(f):[];SE.replaceChildren();SE.hidden=ids.length<2;if(SE.hidden)return;
 function chip(id,label){var b=el('button'),ps=id==null?f.people:f.people.filter(function(p){return p.sess===id});
  if(id!=null){var sw=el('i','sw');sw.style.background=SC[id];b.append(sw)}
  b.append(document.createTextNode(label+' '));counts(b,cnt(ps));b.setAttribute('aria-pressed',String(fs===id));b.onclick=function(){fs=id;show()};SE.append(b)}
 chip(null,'Tất cả ('+ids.length+' phiên)');
 ids.forEach(function(id){var m=f.people.filter(function(p){return p.mgr&&p.sess===id})[0];chip(id,(m?who(m)+' · ':'')+sid(id))})}
function renderList(){renderFloors();var f=D.floors[floor],keep=GE.scrollTop;renderSess(f);GE.replaceChildren();
 if(!f){var e=el('div','empty'),t=tog();t.className='';e.append(el('p',null,'Không có project nào hoạt động trong 24 giờ qua'),t);GE.append(e);return}
 if(!active(f)){GE.append(el('p','none','Tầng này không hoạt động 24h: không có nhân viên nào.'));return}
 var tags=fs==null&&sessions(f).length>=2,all=f.people.filter(function(p){return fs==null||p.sess===fs});
 function add(to,p){var b=row(p);if(tags){var s=el('span','stag',sid(p.sess));s.style.borderColor=SC[p.sess];s.title=p.sess;
   var sm=b.lastChild;sm.textContent='';sm.append(s,document.createTextNode(p.desc||''))}to.append(b)}
 function by(ps,st){return ps.filter(function(p){return p.st===st}).sort(function(a,b){return b.end-a.end})}
 RO.forEach(function(rm){var ps=all.filter(function(p){return p.room===rm}),act=ps.filter(function(p){return p.st==='working'||p.st==='waiting'}),
  dn=by(ps,'done'),sd=by(ps,'stalled'),c=cnt(ps),g=el('section','grp'),h=el('h4'),sw=el('i');
  sw.style.background=ROOMS[rm][1];h.append(sw,document.createTextNode(ROOMS[rm][0]),el('span',null,c.working+' làm · '+c.waiting+' chờ · '+c.done+' xong'+(c.stalled?' · '+c.stalled+' dừng':'')));g.append(h);
  if(!act.length)g.append(el('p','none',rm==='mgr'?'Không có phiên nào đang mở':'Không ai đang làm'));
  act.forEach(function(p){add(g,p)});
  if(dn.length||sd.length){var k=f.project+'|'+rm,d=el('details','done'),parts=[];
   if(dn.length)parts.push('Đã xong ('+dn.length+')');if(sd.length)parts.push((dn.length?'dừng dở (':'Dừng dở (')+sd.length+')');
   d.append(el('summary',null,parts.join(' · ')));d.open=!!doneOpen[k]||sd.some(function(p){return p.id===sel});
   d.ontoggle=function(){doneOpen[k]=d.open};dn.concat(sd).forEach(function(p){add(d,p)});g.append(d)}
  GE.append(g)});
 if(f.more>0)GE.append(el('p','cap','Chỉ hiện các nhân viên mới nhất của tầng này (còn '+f.more+' người cũ hơn)'));
 GE.scrollTop=keep}
function stat(k,v,sub){var d=el('div');d.append(el('small',null,k),el('b',null,v));if(sub)d.append(el('span','sub',sub));return d}
function renderPanel(keep){var p=byId(sel),y=keep&&PE.firstChild?PE.firstChild.scrollTop:0;PE.replaceChildren();
 if(!p){PE.append(el('div','empty','Chọn một nhân viên trong danh sách để xem chi tiết và log.'));return}
 var sc=el('div','scroll'),ph=el('div','ph'),meta=el('div','meta'),st=el('span','chip st'),r=p.r||{},s0=t0(p);
 st.append(el('i','dot s-'+p.st),document.createTextNode(stx(p)));
 meta.append(st,el('span','chip',p.type),el('span','chip',p.model||'?'),el('span','chip','Phòng '+ROOMS[p.room][0]),el('span','chip','T'+(p.fl+1)+' · '+D.floors[p.fl].project));
 if(parked(p.st)&&S&&!S.has(p.id))meta.append(el('span','chip','đã rời toà nhà'));
 ph.append(meta,el('h2',null,p.desc));
 if(p.st==='done'){var c=el('div','result'),rh=el('div','rh'),s=el('div','stats');
  rh.append(document.createTextNode(p.mgr?'Phiên kết thúc':'Kết quả'),el('span',null,p.verdict||r.verdict||'-'));c.append(rh);if(p.fin)c.append(el('p',null,p.fin));
  s.append(stat('Tổng chi phí',usd(r.usd)),stat('Tổng thời gian',fd(dur(p))),stat('Xong lúc',hm(s0==null?null:s0+dur(p)*1000)),
   stat('Bắt đầu',hm(s0)),stat('Lượt gọi API',String(r.calls||0)),stat('Tool call',String(r.tools||0)));c.append(s);ph.append(c)}
 else if(p.st==='stalled'){ph.append(el('p','run','Dừng dở · hoạt động cuối '+hm(p.end*1000)+' · '+usd(r.usd)+' · '+(r.calls||0)+' lượt API'));if(p.fin)ph.append(el('p','run',p.fin))}
 else{var run=el('p','run'),b=el('b');if(s0==null)b.textContent='?';else live(b,s0,'');
  run.append(document.createTextNode('Bắt đầu '+hm(s0)+' · đã chạy '),b,document.createTextNode(' · '+usd(r.usd)+' đến giờ · '+(r.calls||0)+' lượt API'));
  ph.append(run);if(p.fin)ph.append(el('p','run',p.fin))}
 var kv=el('div','kv'),T=function(k){return r[k]||0};
 kv.append(stat('Input',fk(T('in'))),stat('Output',fk(T('out')),'gồm thinking '+fk(T('think'))),stat('Cache read',fk(T('cr'))),
  stat('Cache write 5m',fk(T('cw5m'))),stat('Cache write 1h',fk(T('cw1h'))),stat('Tổng token',fk(T('in')+T('out')+T('cr')+T('cw5m')+T('cw1h'))));
 ph.append(kv);var lh=el('div','logh');lh.append(el('span',null,'Log · mới nhất trước'),el('span',null,'Esc để đóng'));
 var bk=el('button','tolist','← Danh sách');bk.onclick=function(){document.getElementById('list').scrollIntoView()};sc.append(bk,ph,lh);
 if(!D.live)sc.append(el('div','note','Log: chạy bin/dashboard.sh --serve để xem log'));
 var k=9e15,E=(D.live?p.ev||[]:[]).map(function(e){var a=ms(e.at);if(a!=null)k=a;return [k,e]})   // ev without a time stays next to its predecessor
  .concat(msgLines(p,D.msgs,nm).map(function(e){var a=ms(e.at);return [a==null?-1:a,e]})).sort(function(a,b){return b[0]-a[0]});
 {var ol=el('ol','log');E.forEach(function(z){var e=z[1],li=el('li'),body=el('span'),line=el('span','u'),a=ms(e.at);
   body.append(document.createTextNode(e.t));
   if(e.d==null&&p.st==='stalled')line.append(el('span','d','—'));else if(e.d==null)line.append(a==null?el('span','live','⏱ đang chạy'):live(el('span','live'),a,'⏱ đang chạy '));else line.append(el('span','d',e.d<0?'—':'⏱ '+fd(e.d)));
   if(e.u)line.append(document.createTextNode(' · '+uline(e.u)));body.append(line);li.append(el('time',null,hm(a)),body);ol.append(li)});
  if(!ol.firstChild&&D.live)sc.append(el('div','note','(chưa có log)'));sc.append(ol)}
 PE.append(sc);sc.scrollTop=y}
function pick(id){var p=byId(id),clr=!!p&&dimmed(p);sel=id;opener=id;if(p){if(p.fl!==floor||clr)fs=null;floor=p.fl;fname=D.floors[p.fl].project}
 if(clr)show();else renderList();renderPanel(false);if(p&&matchMedia('(max-width:720px)').matches)PE.scrollIntoView()}
document.addEventListener('keydown',function(e){if(e.key!=='Escape'||sel==null)return;var id=opener;sel=null;renderList();renderPanel(false);
 GE.querySelectorAll('button[data-id]').forEach(function(b){if(b.dataset.id===id)b.focus()})});
function tick(){document.querySelectorAll('[data-t0]').forEach(function(e){e.textContent=e.dataset.pre+fd((Date.now()-Number(e.dataset.t0))/1000)});setTimeout(tick,1000)}
function active(f){return f.people.length>0}
// D.floors is what show() leaves visible; ALL keeps every floor, active first, so the T<n> labels do not move on toggle.
function show(){D.floors=showAll?ALL:ALL.filter(active);people();
 var i=D.floors.findIndex(function(f){return f.project===fname});if(i<0){i=0;fs=null}floor=i;var f=D.floors[i];fname=f?f.project:null;
 if(fs!=null){var ids=f?sessions(f):[];if(ids.length<2||ids.indexOf(fs)<0)fs=null}
 if(S)try{S.apply()}catch(x){console.error(x)}
 renderList();renderPanel(true);feed()}
function office(){try{D=JSON.parse(document.getElementById('od').textContent)}catch(x){D={floors:[]}}
 ALL=D.floors.filter(active).concat(D.floors.filter(function(f){return !active(f)}));
 ALL.forEach(function(f){f.people.forEach(function(p){if(!SC[p.sess])SC[p.sess]=ACC[nSC++%ACC.length]})});show()}
" + scene + "office();tick();";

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
+ "<div class=legend aria-label=\"Chú thích trạng thái\"><span><i class=\"dot s-working\"></i>đang làm</span><span><i class=\"dot s-waiting\"></i>đang chờ</span><span><i class=\"dot s-done\"></i>xong</span><span><i class=\"dot s-stalled\"></i>dừng dở</span></div></header>"
+ "<main><div class=card id=list role=region aria-label=\"Danh sách nhân viên\"><div class=floors id=floors role=group aria-label=\"Chọn tầng\"></div><div class=sess id=sess role=group aria-label=\"Lọc theo phiên\" hidden></div><div class=groups id=groups></div></div>"
+ "<section class=stage id=stage aria-label=\"Toà nhà văn phòng\"><canvas id=cv aria-hidden=true></canvas><div class=hint>Kéo để xoay · cuộn để zoom · bấm vào nhân viên</div>"
+ "<div class=feed aria-label=\"Giao tiếp giữa các agent\"><h3>Giao tiếp</h3><ol id=feedl></ol><p>Xanh dương: agent chính giao việc. Xanh lá: subagent báo cáo.</p></div>"
+ "<div class=nowebgl id=nogl hidden>Trình duyệt không bật WebGL. Danh sách và panel vẫn dùng được.</div></section>"
+ "<aside class=card id=panel aria-live=polite></aside></main>"
+ "<div id=lb><script type=application/json id=od>\(office_data | tojson | gsub("<"; "\\u003c"))</script></div>"
+ "<script id=three>\(if $three | test("</script|<!--"; "i") then error("three.min.js must not contain </script or <!--") else $three end)</script>"
+ "<script>\(js)</script>\(if $live != "" then "<script>\(livejs)</script>" else "" end)</body></html>"
