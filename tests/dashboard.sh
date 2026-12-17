#!/usr/bin/env bash
# Fixture test for bin/dashboard.sh (static office page). Never touches the real ~/.claude (HOME=temp) or the real lib/prices.json.
# Usage: ./tests/dashboard.sh
set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
wf=$tmp/wf; mkdir -p "$wf"; cp -r "$repo/bin" "$repo/hooks" "$repo/lib" "$wf/"
git -C "$wf" init -q -b main; git -C "$wf" add -A; GIT_AUTHOR_DATE=2026-06-01T00:00:00Z GIT_COMMITTER_DATE=2026-06-01T00:00:00Z git -C "$wf" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m wf
# sonnet: input 4, cw5m 5, cw1h 8, cache_read 0.4, output 20 ($ per 1M); older row = price history.
cat > "$wf/lib/prices.json" <<'J'
[
{"model":"claude-sonnet-5-5","since":"2026-01-01","input":4,"cw5m":5,"cw1h":8,"cache_read":0.4,"output":20},
{"model":"claude-sonnet-5-5","since":"2025-12-01","input":3,"cw5m":3.75,"cw1h":6,"cache_read":0.3,"output":15}
]
J
fail=0; n=0
ok() { n=$((n+1)); grep -qF -- "$2" "$html" || { echo "FAIL: $1 — missing: $2"; fail=1; }; }
no() { n=$((n+1)); ! grep -qF -- "$2" "$html" || { echo "FAIL: $1 — unexpected: $2"; fail=1; }; }
eq() { n=$((n+1)); [ "$2" = "$3" ] || { echo "FAIL: $1 — got '$2', want '$3'"; fail=1; }; }
od() { sed -n 's|.*<script type=application/json id=od>\([^<]*\)</script>.*|\1|p' "$1"; }   # the data block holds no "<"
q() { jq -r "$1" "$J"; }

H=$tmp/home; L=$H/.claude/logs; mkdir -p "$L/exec" "$L/bench/x"
BAD='<script>alert(1)</script> & " '"'"
msg() { # file ts in out id [model]
  jq -nc --arg ts "$2" --argjson i "$3" --argjson o "$4" --arg id "$5" --arg mo "${6:-claude-sonnet-5-5}" '{type:"assistant",timestamp:$ts,message:{id:$id,model:$mo,
    usage:{input_tokens:$i,output_tokens:$o},content:[]}}' >> "$1"
}
proj() { # dir -> sets P, B (transcript dir)
  P=$1; mkdir -p "$P"; B=$H/.claude/projects/$(printf '%s' "$(cd "$P" && pwd -P)" | sed 's|[^A-Za-z0-9]|-|g'); mkdir -p "$B"
  printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$P" >> "$L/workflow-version.log"
}
sess() { # id start end out   (main, $20/1M output)
  msg "$B/$1.jsonl" "$2" 0 "$4" "$1-a"; msg "$B/$1.jsonl" "$3" 0 0 "$1-b"
}
c=0
sub() { # session desc ts in out [model]  -> f = transcript path
  c=$((c+1)); mkdir -p "$B/$1/subagents"; f=$B/$1/subagents/agent-a$c.jsonl; msg "$f" "$3" "$4" "$5" "$1-s$c" "${6:-claude-sonnet-5-5}"
  jq -nc --arg d "$2" '{agentType:"implementer",description:$d}' > "${f%.jsonl}.meta.json"
}
idof() { basename "$1" .jsonl; }

# Project A: 2 sessions; same-desc runs (id join); hostile descriptions; a finished run with report text (never in the static file).
proj "$tmp/proj_a"
sess sA 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000
sub sA "T1 OLDMARK $BAD" 2026-01-01T00:10:00Z 100000 100000
sess sB 2026-01-05T00:00:00Z 2026-01-05T01:00:00Z 200000
sub sB "T2 late" 2026-01-05T00:10:00Z 0 1000
sub sB "T3 mystery" 2026-01-05T00:20:00Z 10 10 claude-zzz
sub sB DUPDESC 2026-01-05T00:21:00Z 0 111; d1=$(idof "$f")
sub sB DUPDESC 2026-01-05T00:22:00Z 0 222; d2=$(idof "$f")
sub sB '</script><img onerror=x>' 2026-01-05T00:23:00Z 0 1
sub sB '<!--<script' 2026-01-05T00:24:00Z 0 1
sub sB 'SECDESC sk-ant-api03-Zq9xVb7Lk2Mn4Pw8Rt6Ys' 2026-01-05T00:24:30Z 0 1
sub sB FINDESC 2026-01-05T00:25:00Z 0 1
jq -nc '{type:"assistant",timestamp:"2026-01-05T00:26:00Z",message:{id:"fin1",model:"claude-sonnet-5-5",stop_reason:"end_turn",usage:{input_tokens:0,output_tokens:1},
  content:[{type:"text",text:"EVTEXTMARK status: completed"}]}}' >> "$f"
# Project with a quote in its path, and one without transcripts. Bench cwd and missing cwd must not get floors.
proj "$tmp/q\"uote"; sess sQ 2026-01-02T00:00:00Z 2026-01-02T01:00:00Z 50000
mkdir -p "$tmp/empty_proj"; printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$tmp/empty_proj" >> "$L/workflow-version.log"
mkdir -p "$L/bench/x"; printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$L/bench/x" >> "$L/workflow-version.log"
printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$tmp/gone_dir" >> "$L/workflow-version.log"
printf 'a b proj_a x in=1 out=1 $99999 5s T1\n' > "$L/agents.log"
printf '{"type":"system","subtype":"init","cwd":"/STATICLOGMARK"}\n' > "$L/exec/sA.jsonl"; echo STATICLOGMARK >> "$L/agents.log"
html=$tmp/out.html; full=$tmp/full.html; J=$tmp/od.json
dash() { (cd "$tmp" && HOME=$H DASH_NOW=2026-02-01T00:00:00Z bash "$wf/bin/dashboard.sh" "$@"); }
# The page without the vendored three.js (<script id=three>): grep asserts about the office's own markup/JS must not see the library.
nothree() { LC_ALL=C awk 'BEGIN{RS="\001"} {i=index($0,"<script id=three>"); if(!i){printf "%s",$0; next} r=substr($0,i); j=index(r,"</script>"); printf "%s%s",substr($0,1,i-1),substr(r,j+9)}' "$1"; }
# Every inline non-JSON <script> of page $1 -> $2/s<i>.js; prints the count (node only).
scripts() { node -e 'const fs=require("fs"),h=fs.readFileSync(process.argv[1],"utf8"),re=/<script(?![^>]*application\/json)[^>]*>([\s\S]*?)<\/script>/g;let m,i=0;
  while((m=re.exec(h)))fs.writeFileSync(process.argv[2]+"/s"+(++i)+".js",m[1]);console.log(i)' "$1" "$2"; }
dash > "$full" || { echo "FAIL: exit code"; fail=1; }
nothree "$full" > "$html"
od "$html" > "$J"

# Old views are gone (O0).
for t in '<nav' 'data-view=' '<select id=sel>' 'Total $' 'window.print' 'Xem trước' '<table'; do no removed "$t"; done
# Layout: list, stage, panel outside #lb; #lb holds only the data block.
for t in 'id=list' 'id=floors' 'id=groups' 'id=stage' 'id=panel' 'aria-live=polite'; do ok layout "$t"; done
n=$((n+1)); grep -qE '<div id=lb><script type=application/json id=od>[^<]*</script></div>' "$html" || { echo "FAIL: #lb holds only #od"; fail=1; }
o_lb=$(grep -bo 'id=lb' "$html" | cut -d: -f1)
for t in id=list id=stage id=panel; do o=$(grep -bo "$t" "$html" | head -1 | cut -d: -f1); n=$((n+1)); [ "$o" -lt "$o_lb" ] || { echo "FAIL: $t inside/after #lb"; fail=1; }; done
eq od-parses "$(q type)" object; eq static-live "$(q .live)" false
eq scripts "$(grep -o '<script' "$full" | wc -l)" 3
# O3-O10: three.js inlined once, outside #lb, by bin/dashboard.sh; one renderer; no-WebGL branch; scene from primitives with hand-written controls.
n=$((n+1)); grep -qF -- '--rawfile three "$lib/vendor/three.min.js"' "$repo/bin/dashboard.sh" || { echo "FAIL: dashboard.sh does not pass --rawfile three"; fail=1; }
eq three-once "$(grep -o 'Copyright 2010-2023 Three.js Authors' "$full" | wc -l)" 1
eq renderer-once "$(grep -o 'new THREE.WebGLRenderer' "$full" | wc -l)" 1
o3=$(grep -bo '<script id=three>' "$full" | cut -d: -f1); n=$((n+1)); [ -n "$o3" ] && [ "$o3" -gt "$(grep -bo 'id=lb' "$full" | cut -d: -f1)" ] || { echo "FAIL: three.js not after #lb"; fail=1; }
ok no-webgl "catch(x){S=null;CV.style.display='none';document.getElementById('nogl').hidden=false}"; ok no-webgl-msg 'id=nogl hidden'
for t in 'id=cv' 'fillText' 'CapsuleGeometry' 'Raycaster' "addEventListener('wheel'" "'pointermove'" 'setAnimationLoop' "prefers-reduced-motion: reduce" "'Thang máy'" "'khu nghỉ'" \
  'STAY=600000' 'LMAX=6' '// shortcut: ' "'đã rời toà nhà'" 'Giao tiếp' 'id=feedl' 'LineDashedMaterial' "✓ '+usd(" 'S.apply()' "mode=p.mgr||p.st==='stalled'?'rest':'cheer'" 'stalled:0x8A93A5' 'function parked(st)' 'function dimmed(p)'; do ok scene "$t"; done
no orbit OrbitControls; no three-cdn 'cdn.jsdelivr'
# Floors: one per project, bench and missing cwds skipped.
eq floors "$(q '.floors | length')" 3; no bench-cwd "$L/bench/x"; no missing-cwd gone_dir
eq floor-quote "$(q '[.floors[].project | select(endswith("q\"uote"))] | length')" 1; no raw-quote 'q"uote'
# Escaping: descriptions raw in the data, never raw in the page.
no raw-desc1 '</script><img'; no raw-desc2 '<img onerror'; no raw-desc3 '<!--<script'; no raw-desc4 '<script>alert(1)'
eq desc-data "$(q '[.floors[].people[].desc | select(. == "</script><img onerror=x>" or . == "<!--<script")] | length')" 2
# Short fields are redacted too: a token in a description never reaches the shareable page.
no desc-secret 'Zq9xVb7Lk2Mn4Pw8Rt6Ys'; eq desc-masked "$(q '[.floors[].people[].desc | select(. == "SECDESC ***")] | length')" 1
# Static privacy: no event text, no report text, no exec log, hint instead.
no static-log STATICLOGMARK; no static-ev EVTEXTMARK; ok hint 'chạy bin/dashboard.sh --serve để xem log'
eq static-no-ev "$(q '[.floors[].people[].ev[]] | length')" 0; eq static-no-fin "$(q '[.floors[].people[].fin | select(. != null)] | length')" 0
eq finished "$(q '.floors[].people[] | select(.desc == "FINDESC") | [.st, .r.verdict] | @json')" '["done","completed"]'
# Rooms data: managers per session (★ Chat), employees with type.
eq managers-a "$(jq -r --arg p "$tmp/proj_a" '[.floors[] | select(.project == $p) | .people[] | select(.mgr) | .sess] | sort | @json' "$J")" '["sA","sB"]'
eq mgr-kind "$(q '[.floors[].people[] | select(.mgr) | [.sess, .kind]] | sort | @json')" '[["sA","execute"],["sB","chat"],["sQ","chat"]]'   # exec/sA.jsonl -> Execute
# Tokens and $ from run records joined by transcript id: same desc, own totals; manager = main run of its session.
eq id-join "$(q '[.floors[].people[] | select(.desc == "DUPDESC") | [.id, .r.out]] | sort_by(.[1]) | @json')" "[[\"$d1\",111],[\"$d2\",222]]"
eq mgr-main "$(q '.floors[].people[] | select(.mgr and .sess == "sA") | [.r.out, .r.usd] | @json')" '[400000,8]'
eq emp-usd "$(q '.floors[].people[] | select(.desc | startswith("T1 OLDMARK")) | [.r.in, .r.out, .r.usd] | @json')" '[100000,100000,2.4]'
eq unknown-price "$(q '.floors[].people[] | select(.desc == "T3 mystery") | .r.usd')" null
# JS: DOM only, buttons with aria, Esc handler, office hook; no polling in the static file.
for t in "el('button','row')" "setAttribute('aria-pressed'" "setAttribute('aria-label'" "e.key!=='Escape'" "b.focus()" 'function office()' 'textContent' "'Đã xong ('" 'Quản lý' 'Planning' 'Implement' 'Review' "'⏱ đang chạy '" "'—'" 'Kết quả' 'Phiên kết thúc' 'Cache write 1h'; do ok js "$t"; done
no innerHTML innerHTML; n=$((n+1)); ! grep -qE 'setInterval|fetch\(|id=st>' "$html" || { echo "FAIL: static polling"; fail=1; }
if command -v node >/dev/null; then
  mkdir "$tmp/js"; eq inline-scripts "$(scripts "$full" "$tmp/js")" 2   # three.js + office JS
  for f in "$tmp"/js/s*.js; do n=$((n+1)); node --check "$f" 2>/dev/null || { echo "FAIL: inline script ${f##*/} does not parse"; fail=1; }; done
  # O7: a task main -> agent-x and its report back show as log lines at both ends; another session's manager sees neither.
  ml=$(node -e 'const s=require("fs").readFileSync(process.argv[1],"utf8"),i=s.indexOf("function msgLines"),src=s.slice(i,s.indexOf("\n return a}",i)+11);
    const msgLines=new Function(src+";return msgLines")(),lab=(id,ss)=>id==="main"?"★ Execute":id,
      M={id:"S1",mgr:true,sess:"S1"},E={id:"agent-x",mgr:false,sess:"S1"},O={id:"S2",mgr:true,sess:"S2"},
      msgs=[{session:"S1",at:"2026-01-01T00:00:00Z",from:"main",to:"agent-x",kind:"task",text:"do it"},{session:"S1",at:"2026-01-01T00:01:00Z",from:"agent-x",to:"main",kind:"report",text:"done"}];
    console.log(JSON.stringify([M,E,O].map(p=>msgLines(p,msgs,lab).map(l=>l.t+"@"+l.at+"/"+l.d))))' "$tmp/js/s2.js")
  eq msg-lines "$ml" '[["→ agent-x: do it@2026-01-01T00:00:00Z/-1","← agent-x báo cáo: done@2026-01-01T00:01:00Z/-1"],["← ★ Execute giao: do it@2026-01-01T00:00:00Z/-1","→ ★ Execute: done@2026-01-01T00:01:00Z/-1"],[]]'
else echo "NOTE: node not found, inline <script> syntax and msg log lines not checked"; fi
# Office UI in node with a small DOM stub (no THREE, setTimeout a no-op): floors, toggle, counts, session chips, live update.
cat > "$tmp/ui.js" <<'EOF'
const fs=require('fs'),vm=require('vm'),assert=require('assert');
const scrolled=[];
class N{scrollIntoView(){scrolled.push(this)}constructor(t){this.tag=t;this.kids=[];this.dataset={};this.style={};this.attrs={};this.className='';this.text=''}
 get firstChild(){return this.kids[0]}get lastChild(){return this.kids[this.kids.length-1]}
 get textContent(){return this.text+this.kids.map(k=>k.textContent).join('')}set textContent(v){this.kids=[];this.text=String(v)}
 append(...a){this.kids.push(...a)}replaceChildren(...a){this.kids=a;this.text=''}setAttribute(k,v){this.attrs[k]=v}addEventListener(){}
 all(f){return this.kids.flatMap(k=>(f(k)?[k]:[]).concat(k.all(f)))}}
const ids={},get=i=>ids[i]||(ids[i]=new N(i)),text=t=>{const n=new N('#text');n.text=String(t);return n};
const c={console,document:{getElementById:get,createElement:t=>new N(t),createTextNode:text,addEventListener(){},querySelectorAll:()=>[]},setTimeout(){},matchMedia:()=>({matches:true})};
get('od').textContent='{broken';
vm.createContext(c);vm.runInContext(fs.readFileSync(process.argv[2],'utf8'),c);
const floors=()=>get('floors').kids.filter(b=>b.className!=='tog'),labels=()=>floors().map(b=>b.kids[0].textContent.split(' ')[0]+' '+b.title),
 tog=()=>get('floors').kids.find(b=>b.className==='tog'),chips=()=>get('sess').hidden?[]:get('sess').kids,
 by=cl=>get('groups').all(n=>n.className===cl),txt=cl=>by(cl).map(n=>n.textContent),heads=()=>get('groups').all(n=>n.tag==='h4').map(h=>h.lastChild.textContent),
 sums=()=>get('groups').all(n=>n.tag==='summary').map(n=>n.textContent),pressed=a=>a.map(b=>b.attrs['aria-pressed']);
// broken #od: empty state, no crash
assert(get('groups').textContent.includes('Không có project nào hoạt động trong 24 giờ qua'));
const A='aaaaaaaa-1111',B='bbbbbbbb-2222';
const P=(id,type,st,sess,end)=>({id,mgr:type==='main',sess,kind:sess===A?'execute':'chat',type,desc:'<i>'+id,st,end:end||0,r:null});
const idle={project:'/w/idle',more:0,people:[]},city={project:'/w/city',more:0,people:[P('c1','main','working','cccccccc-3333')]};
const shop={project:'/w/shop',more:7,people:[P(B,'main','waiting',B),P(A,'main','working',A),P('i1','implementer','working',A),P('v1','reviewer','waiting',A),
 P('r1','runner','done',B),P('i2','implementer','stalled',A)]};
const load=f=>{get('od').textContent=JSON.stringify({live:false,msgs:[],floors:f});c.office()};
load([idle,shop,city]);
assert.deepStrictEqual(labels(),['T1 /w/shop','T2 /w/city']);
assert.deepStrictEqual(floors()[0].all(n=>n.className==='cn').map(n=>n.textContent),['2 làm','2 chờ']);
assert.deepStrictEqual(heads(),['1 làm · 1 chờ · 0 xong','0 làm · 0 chờ · 0 xong','1 làm · 0 chờ · 1 xong · 1 dừng','0 làm · 1 chờ · 0 xong']);
assert.deepStrictEqual(sums(),['Đã xong (1) · dừng dở (1)']);
assert.deepStrictEqual(txt('stall'),['dừng dở']);
assert.deepStrictEqual(txt('cap'),['Chỉ hiện các nhân viên mới nhất của tầng này (còn 7 người cũ hơn)']);
assert.strictEqual(tog().textContent,'Hiện tất cả (3)');assert.strictEqual(tog().attrs['aria-pressed'],'false');
tog().onclick();
assert.deepStrictEqual(labels(),['T1 /w/shop','T2 /w/city','T3 /w/idle']);
assert.strictEqual(tog().textContent,'Chỉ tầng hoạt động (2)');assert.strictEqual(tog().attrs['aria-pressed'],'true');
floors()[2].onclick();assert(get('groups').textContent.includes('không hoạt động 24h'));
tog().onclick();assert.deepStrictEqual(labels(),['T1 /w/shop','T2 /w/city']);assert.deepStrictEqual(pressed(floors()),['true','false']);
floors()[1].onclick();assert.strictEqual(chips().length,0);assert.strictEqual(by('stag').length,0);
floors()[0].onclick();
assert.deepStrictEqual(chips().map(b=>b.textContent),['Tất cả (2 phiên) 2 làm2 chờ','★ Chat · bbbbbbbb 0 làm1 chờ','★ Execute · aaaaaaaa 2 làm1 chờ']);
assert.strictEqual(by('stag').length,6);
const color=()=>chips()[2].kids[0].style.background,col=color();
chips()[2].onclick();assert.strictEqual(by('row').length,4);assert.strictEqual(by('stag').length,0);assert.deepStrictEqual(pressed(chips()),['false','false','true']);
// live update: toggle, floor, filter and session colour stay, also with an earlier floor added
tog().onclick();
load([{project:'/w/new',more:0,people:[P('n1','main','working','dddddddd-4444')]},idle,shop,city]);
assert.strictEqual(tog().attrs['aria-pressed'],'true');assert.deepStrictEqual(pressed(floors()),['false','true','false','false']);
assert.deepStrictEqual(pressed(chips()),['false','false','true']);assert.strictEqual(color(),col);assert.strictEqual(by('row').length,4);
// only stalled left in a room; a vanished session resets the filter
load([idle,{project:'/w/shop',more:0,people:[P(B,'main','waiting',B),P('e1','Explore','stalled',B),P('c2','main','working','cccccccc-3333')]},city]);
assert.deepStrictEqual(pressed(chips()),['true','false','false']);assert.strictEqual(by('row').length,3);assert.deepStrictEqual(sums(),['Dừng dở (1)']);assert.strictEqual(by('cap').length,0);
// scene rules, feed and envelopes (fake S records the calls), stalled panel, phone navigation
assert.deepStrictEqual(['working','waiting','done','stalled'].map(s=>c.parked(s)),[false,false,true,true]);
const flown=[];c.S={apply(){},comm:m=>flown.push(m.text),has:()=>false};c.lastAt=null;
const C='cccccccc-3333',msg=(session,min,text)=>({session,at:'2026-01-01T00:0'+min+':00Z',from:'main',to:'x',kind:'task',text}),msgs=[msg(B,1,'mB'),msg(C,2,'mC')],
 swap=()=>{get('od').textContent=JSON.stringify({live:false,msgs,floors:[{project:'/w/shop',more:0,people:[P(B,'main','waiting',B),P('s1','Explore','stalled',B,1767225600),P('c2','main','working',C)]}]});c.office()},
 feed=()=>get('feedl').kids.map(li=>li.textContent.split(' · ').pop());
swap();assert.strictEqual(flown.length,0);assert.deepStrictEqual(feed(),['mC','mB']);assert.strictEqual(c.dimmed({sess:C}),false);
const chip=id=>chips().find(b=>b.textContent.includes(id.slice(0,8)));
chip(B).onclick();assert.strictEqual(flown.length,0);assert.deepStrictEqual(feed(),['mB']);assert.deepStrictEqual([c.dimmed({sess:B}),c.dimmed({sess:C})],[false,true]);
msgs.push(msg(C,3,'late'));swap();assert.deepStrictEqual(flown,['late']);assert.deepStrictEqual(feed(),['mB']);
chips()[0].onclick();assert.strictEqual(flown.length,1);assert.deepStrictEqual(feed(),['late','mC','mB']);
// picking a dimmed person clears the filter; on a phone the panel is scrolled to and has a way back
scrolled.length=0;chip(B).onclick();c.pick('c2');assert.deepStrictEqual(pressed(chips()),['true','false','false']);assert.strictEqual(feed().length,3);
assert.deepStrictEqual(scrolled,[get('panel')]);get('panel').all(n=>n.className==='tolist')[0].onclick();assert.strictEqual(scrolled[1],get('list'));
c.pick('s1');const pt=get('panel').textContent;
for(const t of ['dừng dở','hoạt động cuối '+c.hm(1767225600000),'đã rời toà nhà'])assert(pt.includes(t),t);
assert(!pt.includes('đã chạy')&&!pt.includes('đang chạy'));
console.log('ok')
EOF
if command -v node >/dev/null; then eq office-ui "$(node "$tmp/ui.js" "$tmp/js/s2.js" 2>&1)" ok
else echo "NOTE: node not found, office UI (AC1, AC2, AC3, AC4, AC6, AC8) not checked"; fi
ok msg-panel 'msgLines(p,D.msgs,nm)'
# Self-contained, design.
n=$((n+1)); ! grep -qiE 'https?://|(href|src)=' "$html" || { echo "FAIL: external ref"; fail=1; }
for t in '@media(max-width:1200px)' '@media(max-width:720px)' 'prefers-color-scheme:dark' 'prefers-reduced-motion' ':focus-visible' 'tabular-nums'; do ok design "$t"; done
# O9: only 1200 (list|panel share a row under the stage) and 720 (one column) breakpoints.
no bp-860 'max-width:860px'; ok bp-720-stack "@media(max-width:720px){main{grid-template-columns:1fr;"
m720=$(grep '^@media(max-width:720px)' "$html")
for t in "grid-template-areas:'list' 'stage' 'panel'" 'min-height:44px' 'overflow-x:auto'; do n=$((n+1)); grep -qF -- "$t" <<< "$m720" || { echo "FAIL: 720px block — missing: $t"; fail=1; }; done
no ac9 99999
# --since filters run records ($/tokens), not the people.
dash --since 2026-01-03 > "$html"; od "$html" > "$J"
eq since-old "$(q '.floors[].people[] | select(.desc | startswith("T1 OLDMARK")) | .r')" null
eq since-keeps "$(q '.floors[].people[] | select(.desc == "T2 late") | .r.out')" 1000
r1=$(dash); r2=$(dash); eq deterministic "$r1" "$r2"
dash "$tmp/empty_proj" > "$html" || { echo "FAIL: empty exit"; fail=1; }
od "$html" > "$J"; eq empty-floors "$(q '.floors | length')" 1; eq empty-people "$(q '.floors[0].people | length')" 0

# Renderer unit check (live mode): event text through lgt (redacted, capped, "<" escaped), usage once per mid, fin capped at 400.
SEC="tok""en=abc123SECRET"
off=$(jq -nc --arg s "$SEC" '{now: 1000, managers: [], msgs: [{session: "s", at: null, from: "main", to: "agent-x", kind: "task", text: "</script>MSG"}],
  employees: [{project: "/p", session: "s", id: "agent-x", type: "implementer", desc: "d", model: "m", finished: true, mt: 5, fin: ("F" * 600),
    ev: [{t: ("</script><b>E1 " + $s), mid: "m1", u: {in: 1, out: 2}, at: "2026-01-01T00:00:00Z", d: null},
         {t: "E2", mid: "m1", u: {in: 1, out: 2}, at: "2026-01-01T00:00:00Z", d: 1}, {t: "E3", mid: "m2", u: {in: 3, out: 4}, at: null, d: -1}]}]}')
lj() { jq -nr --argjson projects '[[{"dir":"/p","report":null}]]' --argjson prices '[[]]' --argjson logs '[]' --argjson office "[$off]" \
  --rawfile three "$wf/lib/vendor/three.min.js" --arg now x --arg since '' --arg live "$1" -f "$wf/lib/dashboard.jq"; }
lj 1 > "$html"; od "$html" > "$J"
if command -v node >/dev/null; then   # live page: three.js + office JS + poll JS
  mkdir "$tmp/lj"; eq lj-scripts "$(scripts "$html" "$tmp/lj")" 3
  for f in "$tmp"/lj/s*.js; do n=$((n+1)); node --check "$f" 2>/dev/null || { echo "FAIL: live inline script ${f##*/} does not parse"; fail=1; }; done
fi
no lj-raw '</script><b>'; eq lj-text "$(q '.floors[0].people[0].ev[0].t')" '</script><b>E1 token=***'; no lj-secret abc123SECRET
eq lj-mid "$(q '[.floors[0].people[0].ev[] | .u != null] | @json')" '[true,false,true]'
eq lj-fin "$(q '.floors[0].people[0].fin | length')" 400; eq lj-msg "$(q '.msgs[0].text')" '</script>MSG'
lj '' > "$html"; od "$html" > "$J"
eq lj-static "$(q '.floors[0].people[0] | [.ev, .fin] | @json')" '[[],null]'
# Status by age (hand-written mt) and the per-floor "more" count.
emp() { jq -nc --argjson mt "$1" --argjson f "$2" '{project: "/p", session: "s", id: "a\($mt)-\($f)", finished: $f, mt: $mt, ev: []}'; }
off=$({ for a in 119 120 1799 1800; do emp "$a" false; done; emp 90000 true; } | jq -sc '{now: 100000, managers: [], msgs: [], employees: .}')
lj '' > "$html"; od "$html" > "$J"
eq lj-status "$(q '[.floors[0].people[].st] | @json')" '["working","waiting","waiting","stalled","done"]'
eq lj-more-default "$(q '.floors[0].more')" 0
off=$(jq -c '.more = {"/p": 2}' <<< "$off"); lj '' > "$html"; od "$html" > "$J"
eq lj-more "$(q '.floors[0].more')" 2
[ "$fail" = 0 ] && echo "dashboard: $n checks passed" || exit 1
