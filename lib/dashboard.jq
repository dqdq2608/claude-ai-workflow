# Input: none (jq -n). Args: $projects (array of {dir, report|null, links, plans}), $errs, $prices (slurped lib/prices.json),
# $bench / $tasks (raw TSV text), $now, $since. Output: one self-contained HTML page. Every $ comes from report tokens x prices.
def esc: tostring | gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;") | gsub("\""; "&quot;") | gsub("'"; "&#39;");
def r2: . * 100 | round / 100;
def r4: . * 10000 | round / 10000;
def usd: (. // 0) | r4 | "$\(.)";
def sum(f): map(f) | add // 0;
def pctof($t): if $t > 0 then (. / $t * 100 | r2 | tostring) + "%" else "-" end;
def frac: if . == null then "-" else (. * 100 | r2 | tostring) + "%" end;
def td: "<td>\(esc)</td>";
# Cell with an inline CSS bar; a zero total (or value) gives no bar.
def bar($v; $t): if $t > 0 and $v > 0 then "<i class=bar style=\"width:\($v / $t * 100 | round)%\"></i>" else "" end;
def tdb($label; $v; $t): "<td class=n>\($label | esc)\(bar($v; $t))</td>";
def table($heads; $rows): "<table><tr>" + ($heads | map("<th>\(esc)</th>") | join("")) + "</tr>"
  + ($rows | map("<tr>" + join("") + "</tr>") | join("")) + "</table>";
def views: ["overview", "cost", "convergence", "outcomes", "tasks", "health", "prices", "logs"];
def panel($view; $title; $body): "<div class=panel data-view=\($view)><h3>\($title | esc)</h3><div class=tw>\($body)</div></div>";
def agg: {runs: length, usd: sum(.usd // 0), tok: sum(.in + .cw + .cr + .out)};
def eff: if .tok > 0 then (.usd / .tok * 1e6 | usd) else "-" end;   # effective $/1M tokens
def tk: ((.desc | capture("^(?<id>T[0-9]+)\\b") | .id)?) // .desc;
def wk: sub("\\.[0-9]+Z$"; "Z") | fromdate | strftime("%G-W%V");
def grows(f; $T): group_by(f) | map({k: (.[0] | f), a: agg}) | sort_by(-.a.usd)
  | map([(.k | td), (.a.runs | td), tdb(.a.usd | usd; .a.usd; $T), (.a | eff | td), (.a.usd | pctof($T) | td)]);
def R: .report // {runs: [], sessions: [], outcomes: [], verdict: "-", task_commits: [], unknown_price_runs: 0};
def fpa: map(.c) as $c | if ($c | length) > 0 then ($c | map(select(.attempts == 1)) | length) / ($c | length) else null end;

# ---- price table (P6) ----
def mult($p; $k): if $k == "input" or $p.input == 0 then "" else " (\($p[$k] / $p.input | r2)×)" end;
def pr($p; $k): "$\($p[$k])\(mult($p; $k))";
def prices_panel:
  panel("prices"; "Prices ($ per 1M tokens)"; table(["Model", "since", "input", "cache write 5m", "cache write 1h", "cache read", "output", "history"];
    [$prices[0] | group_by(.model)[] | sort_by(.since) as $h | $h[-1] as $p
     | [($p.model | td), ($p.since | td), ("$\($p.input)" | td), (pr($p; "cw5m") | td), (pr($p; "cw1h") | td), (pr($p; "cache_read") | td), (pr($p; "output") | td),
        ($h | map("\(.since): $\(.input)/\(.cw5m)/\(.cw1h)/\(.cache_read)/\(.output)") | join("; ") | td)]]));

# ---- Logs view: --serve only; untrusted text -> redact BEFORE cap, then escape; only ever element text ----
# control/bidi strip is linear (no gsub): it must run on the whole string, before any cap, so stripped chars cannot push a secret past the cut
def strip: explode | map(select((. <= 8 or (. >= 11 and . <= 31) or . == 127 or (. >= 8234 and . <= 8238) or (. >= 8294 and . <= 8297)) | not)) | implode;
# key contains a keyword (aws_secret_key, x-api-key), may be (escaped-)quoted; a quoted value is masked up to its closing quote, else up to whitespace
# backtracking is bounded: whitespace runs are atomic (?>\s*), the key suffix is {0,64}, the value alternatives never fail after matching
# (unbounded backtracking \s* before a failing value hit Oniguruma's retry limit and failed the whole render); gsub is quadratic in matches, so lg caps input at 2200 first
def redact: gsub("(?<k>(token|secret|passw(or)?d|api[_-]?key|authorization|bearer)[\\w-]{0,64}(\\\\?[\"'])?(?>\\s*)(?:[=:](?>\\s*))?)(bearer(?>\\s+))?(\\\\?\"[^\"]*\"?|\\\\?'[^']*'?|\\S+)"; "\(.k)***"; "i")
  | gsub("sk-ant-\\S+|gh[pousr]_\\w+|AKIA[0-9A-Z]{16}|k=[0-9a-f]+"; "***");
def lg: tostring | strip | .[:2200] | redact | .[:200] | esc;
def logs_panel:
  if $live == "" then panel("logs"; "Logs"; "<p>Logs: chạy `bin/dashboard.sh --serve` để xem</p>")
  else
    ($now | fromdateiso8601) as $n
    | panel("logs"; "Sessions (exec logs)"; if ($logs | length) == 0 then "<p>(no logs)</p>" else
        $logs | map(
          (if .res then (if .res.err or .res.sub != "success" then "error" else "done" end)
           elif $n - .mt < 300 then "running" else "idle" end) as $st
          | "<p><b>\(.s | lg)</b> · \(.cwd | lg) · \(.mt | todate) · \($st)\(if .res and .res.h != "" then " · \(.res.h | lg)" else "" end)</p>"
            + "<ul>" + (.ev | map("<li>\(lg)</li>") | join("")) + "</ul>") | join("") end)
    + panel("logs"; "Subagents (agents.log)"; ($agents | split("\n") | map(select(. != "")) | reverse) as $a
        | if ($a | length) == 0 then "<p>(no logs)</p>" else "<ul>" + ($a | map("<li>\(lg)</li>") | join("")) + "</ul>" end)
  end;

# ---- bench.tsv trend (P3) ----
def bench_rows: [ $bench | split("\n")[] | split("\t") | select(length >= 10) | {t: .[0], wf: .[1], usd: (.[4] | tonumber? // empty), pass: (.[7] | tonumber? // 0)} ]
  | group_by(.wf) | map({wf: .[0].wf, start: (map(.t) | min), n: length, usd: (sum(.usd) / length), pass: sum(.pass)}) | sort_by(.start);

def section($tasks):
  . as $P | R as $r | $r.runs as $runs | ($runs | agg) as $T
  | ($runs | map(select(.agent == "main")) | agg) as $mn | ($runs | map(select(.agent != "main")) | agg) as $sb
  | ($r.task_commits | map(.c)) as $tc
  | ($runs | map(select(.start != "")) | map(.start) | sort) as $st
  | [ $tasks | split("\n")[1:][] | split("\t") | select(length >= 7 and .[0] == $P.dir) | {t: .[2], files: .[5], lines: .[6]} ] as $tt
  | "<section data-project=\"\($P.dir | esc)\"><h2>\($P.dir | esc)</h2>"
  + "<p class=rh>Period: \($st | first // "?" | esc) → \($st | last // "?" | esc) · Generated \($now | esc)</p>"
  + "<p>" + ($P.links | map("<a href=\"\(esc)\">\(split("/") | last | esc)</a>") | join(" · ")) + "</p>"
  + panel("cost"; "Cost";"<p>Total \($T.usd | usd) · effective \($T | eff) per 1M tokens</p>"
      + table(["Plan (session)", "start", "workflow", "$"]; [$r.sessions[] | [(.s[0:8] | td), (.start[0:16] | td), (.wf | td), tdb(.usd | usd; .usd; $T.usd)]])
      + table(["Agent", "runs", "$", "$/1M tokens", "share"]; $runs | grows(.agent; $T.usd))
      + table(["Model", "runs", "$", "$/1M tokens", "share"]; $runs | grows(.model // "?"; $T.usd))
      + table(["Main vs subagent", "runs", "$", "share"]; [["main", $mn], ["subagents", $sb]] | map([(.[0] | td), (.[1].runs | td), tdb(.[1].usd | usd; .[1].usd; $T.usd), (.[1].usd | pctof($T.usd) | td)]))
      + table(["Week", "$"]; [$runs | map(select(.start != "")) | group_by(.start | wk)[] | [(.[0].start | wk | td), tdb(agg.usd | usd; agg.usd; $T.usd)]]))
  + panel("convergence"; "Convergence";"<p>First-pass accuracy (FPA): \($r.task_commits | fpa | frac) of \($tc | length) task commits</p>"
      + table(["Attempts", "task commits"]; [$tc | group_by(.attempts)[] | [(.[0].attempts | td), tdb(length | tostring; length; $tc | length)]])
      + table(["Reviewer verdict", "runs"]; [$runs | map(select(.agent != "main")) | group_by(.verdict)[] | [(.[0].verdict | td), tdb(length | tostring; length; $sb.runs)]]))
  + panel("outcomes"; "Outcomes by workflow version";table(["Workflow", "sessions", "$", "N", "FPA", "C ($/N)", "E", "T"];
        [$r.outcomes[] | [(.wf | td), (.n | td), (.usd | usd | td), (.N | td), (.FPA | frac | td), (if .C == null then "-" else .C | usd end | td), (.E | frac | td), (if .T == null then "-" else "\(.T | round)s" end | td)]])
      + "<p>Verdict (indicative): \($r.verdict | esc)</p>"
      + table(["Bench workflow", "runs", "mean $", "passes"]; [bench_rows[] | [(.wf | td), (.n | td), (.usd | usd | td), (.pass | td)]]))
  + panel("tasks"; "Tasks";table(["Task", "runs", "duration", "files", "lines", "$"];
        [$runs | map(select(.agent == "implementer")) | group_by(.session + "|" + tk)[] | (.[0] | tk) as $k | ([$tt[] | select(.t == $k)] | first) as $x
         | [($k | td), (length | td), ("\(sum(.dur))s" | td), (($x.files // "-") | td), (($x.lines // "-") | td), (agg.usd | usd | td)]])
      + table(["Top 10 runs", "task", "model", "$", "duration"];
        [$runs | sort_by(-(.usd // 0)) | .[:10][] | [(.agent | td), (.desc | td), (.model | td), tdb(.usd | usd; .usd // 0; $T.usd), ("\(.dur)s" | td)]]))
  + panel("health"; "Health";"<ul>"
      + (if $P.report == null then "<li>(no transcript)</li>" else "" end)
      + ($runs | map(select(.usd == null)) | map("<li>unknown price: \("\(.agent) \(.desc) \(.model)" | esc)</li>") | join(""))
      + ($P.plans | map("<li>In Progress: \(esc)</li>") | join(""))
      + ($errs | map("<li>err \(.f | esc): \(.t | esc)</li>") | join(""))
      + (if $P.report != null and ($P.plans | length) == 0 and ($errs | length) == 0 and $r.unknown_price_runs == 0 then "<li>ok</li>" else "" end)
      + "</ul>")
  + "</section>";

# Print layout: one rule set, emitted under @media print and under body.pv (the preview button).
def light: "--bg:#FFFFFF;--card:#F8FAFC;--mut:#F1F5F9;--mfg:#475569;--bd:#CBD5E1;--fg:#0F172A;--ac:#16A34A;--de:#DC2626";
def prt: "@@.noprint{display:none!important}@@nav{display:none}@@.rh{display:block}@@section[hidden]{display:block}@@section{break-after:page}@@.panel{break-inside:avoid}@@.panel{display:block!important}@@.panel[data-view=logs]{display:none!important}";
def mono: "\"JetBrains Mono\",ui-monospace,monospace";
def css: "body{--bg:#0F172A;--card:#1B2336;--mut:#272F42;--mfg:#94A3B8;--bd:#475569;--fg:#F8FAFC;--ac:#22C55E;--de:#EF4444;background:var(--bg);color:var(--fg);font:14px/1.5 \"IBM Plex Sans\",system-ui,sans-serif;margin:0}"
  + "@media(prefers-color-scheme:light){body{\(light)}}"
  + "*{box-sizing:border-box}.app{display:flex;min-height:100vh}main{flex:1;min-width:0;padding:24px 32px}"
  + "nav.side{width:224px;flex:none;position:sticky;top:0;height:100vh;overflow:auto;display:flex;flex-direction:column;gap:8px;padding:24px 16px;background:var(--card);border-right:1px solid var(--bd)}"
  + "nav.side h1{font:600 16px \(mono);margin:0 0 16px}"
  + "nav.side a{color:var(--mfg);text-decoration:none;padding:8px 16px;border:1px solid transparent;border-radius:6px;cursor:pointer;transition:color 150ms,background-color 150ms}"
  + "nav.side a:hover{color:var(--fg);background:var(--mut)}nav.side a[aria-current=page]{color:var(--ac);border-color:var(--ac)}"
  + "select,button{font:inherit;color:var(--fg);background:var(--mut);border:1px solid var(--bd);border-radius:6px;padding:8px;cursor:pointer;transition:border-color 200ms}"
  + "select:hover,button:hover{border-color:var(--ac)}a:focus-visible,button:focus-visible,select:focus-visible{outline:2px solid var(--ac);outline-offset:2px}"
  + "h2{font:600 20px \(mono);margin:32px 0 8px}.panel{background:var(--card);border:1px solid var(--bd);border-radius:8px;padding:16px;margin:16px 0}"
  + ".panel h3{font:600 14px \(mono);margin:0 0 8px}.tw{overflow-x:auto}"
  + ".kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(160px,1fr));gap:16px;margin-bottom:16px}"
  + ".kpi{background:var(--mut);border:1px solid var(--bd);border-radius:8px;padding:16px;transition:border-color 200ms}.kpi:hover{border-color:var(--ac)}"
  + ".kpi b{display:block;font:600 24px \(mono);font-variant-numeric:tabular-nums}.kpi small{color:var(--mfg)}.kpi.bad b{color:var(--de)}"
  + "table{border-collapse:collapse;margin:8px 0}th,td{border:1px solid var(--bd);padding:8px;text-align:left;font-variant-numeric:tabular-nums}th{color:var(--mfg);font-weight:600}"
  + "td.n{position:relative;text-align:right;font-family:\(mono)}.bar{position:absolute;left:0;bottom:0;height:3px;background:var(--ac)}.rh{display:none;color:var(--mfg)}"
  + (views | map("body[data-view=\(.)] .panel:not([data-view=\(.)]){display:none}") | join(""))
  + "@media(max-width:768px){.app{flex-direction:column}nav.side{width:auto;height:auto;position:static;flex-direction:row;flex-wrap:wrap;align-items:center;border-right:0;border-bottom:1px solid var(--bd)}nav.side h1{margin:0 16px 0 0}main{padding:16px}}"
  + "@media(prefers-reduced-motion:reduce){*{transition:none!important}}"
  + "@media print{@page{size:A4}body{\(light)}\(prt | gsub("@@"; ""))}"
  + "body.pv{\(light)}\(prt | gsub("@@"; "body.pv "))";
# Hash state: #<view>[&p=<project dir>]. go() renders it; changing #sel writes it back only when different, so the live swap (which calls s.onchange) is idempotent.
def js: "var s=document.getElementById('sel'),V=\(views | tojson);"
  + "function dc(x){try{return decodeURIComponent(x)}catch(e){return ''}}"
  + "function fl(){document.querySelectorAll('section[data-project]').forEach(function(e){e.hidden=!!s.value&&e.dataset.project!==s.value})}"
  + "function go(){var h=location.hash.slice(1).split('&'),v=V.indexOf(h[0])<0?'overview':h[0],p='';"
  + "h.slice(1).forEach(function(x){if(x.slice(0,2)=='p=')p=dc(x.slice(2))});"
  + "document.body.dataset.view=v;document.querySelectorAll('nav a').forEach(function(a){if(a.getAttribute('href')=='#'+v)a.setAttribute('aria-current','page');else a.removeAttribute('aria-current')});"
  + "s.value=p;if(s.selectedIndex<0)s.value='';fl()}"
  + "function hs(v){return '#'+v+(s.value?'&p='+encodeURIComponent(s.value):'')}"
  + "s.onchange=function(){fl();var n=hs(document.body.dataset.view);if((location.hash||'#overview')!==n)location.hash=n};"
  + "document.querySelectorAll('nav a').forEach(function(a){a.onclick=function(e){e.preventDefault();location.hash=hs(a.getAttribute('href').slice(1))}});"
  + "window.onhashchange=go;go();"
  + "function pv(){document.body.classList.toggle('pv')}document.onkeydown=function(e){if(e.key=='Escape')document.body.classList.remove('pv')};";

# --serve only: poll version.json, swap the #lb content (summary, prices, sections) and the project list in place; selection, scroll and preview mode live outside #lb.
def livejs: "var k=new URLSearchParams(location.search).get('k'),v=null,st=document.getElementById('st'),ag=document.getElementById('age');"
  + "function q(f){return fetch(f+'?k='+encodeURIComponent(k),{cache:'no-store'})}"
  + "function upd(t){var d=new DOMParser().parseFromString(t,'text/html'),y=window.scrollY,c=s.value,b=d.getElementById('lb');"
  + "if(!b){v=null;st.textContent='stale';return}"
  + "document.getElementById('lb').innerHTML=b.innerHTML;s.innerHTML=d.getElementById('sel').innerHTML;s.value=c;s.onchange();window.scrollTo(0,y)}"
  + "function tick(){q('version.json').then(function(r){return r.json()}).then(function(j){st.textContent='live';ag.textContent='dữ liệu lúc '+j.ts;"
  + "if(j.version!==v){v=j.version;return q('index.html').then(function(r){return r.text()}).then(upd)}}).catch(function(){st.textContent='offline'})}"
  + "tick();setInterval(tick,5000);";

$projects[0] as $projects
| ($projects | map(R as $r | {p: ., a: ($r.runs | agg)})) as $sm
| ($sm | map(.a.usd) | max // 0) as $mx
| def kpi($v; $l; $c): "<div class=\"kpi\($c)\"><b>\($v)</b><small>\($l)</small></div>";
  ($sm | sum(.p | R | .unknown_price_runs)) as $unk
| ("<div class=kpis>" + kpi("Total \($sm | sum(.a.usd) | usd)"; "all projects"; "") + kpi($sm | sum(.a.runs); "runs"; "")
    + kpi($sm | sum(.p | R | .sessions | length); "sessions"; "") + kpi($unk; "unknown-price runs"; if $unk > 0 then " bad" else "" end) + "</div>") as $kpis
| "<!DOCTYPE html><html lang=en><head><meta charset=utf-8><meta name=viewport content=\"width=device-width,initial-scale=1\"><title>Workflow dashboard</title><style>\(css)</style></head><body data-view=overview>"
+ "<div class=app><nav class=\"side noprint\"><h1>Workflow dashboard</h1>"
+ (views | map("<a href=\"#\(.)\">\((.[0:1] | ascii_upcase) + .[1:])</a>") | join(""))
+ "<select id=sel><option value=\"\">All</option>"
+ ($projects | map("<option value=\"\(.dir | esc)\">\(.dir | esc)</option>") | join(""))
+ "</select>\(if $live != "" then "<span><b id=st>live</b> <span id=age></span></span>" else "" end)<button onclick=\"pv()\">Xem trước báo cáo</button><button onclick=\"window.print()\">Xuất PDF</button></nav>"
+ "<main><div id=lb><p class=rh>Workflow dashboard · Generated \($now | esc)</p>"
+ "<p>Generated \($now | esc)\(if $since != "" then " · since \($since | esc)" else "" end)</p>"
+ panel("overview"; "Summary"; $kpis + table(["Project", "runs", "sessions", "$", "$/1M tokens", "FPA", "unknown price"];
    [$sm[] | .p as $p | ($p | R) as $r
     | [($p.dir | td), (.a.runs | td), ($r.sessions | length | td), tdb(.a.usd | usd; .a.usd; $mx), (.a | eff | td), ($r.task_commits | fpa | frac | td), ($r.unknown_price_runs | td)]]))
+ prices_panel
+ logs_panel
+ ($projects | map(section($tasks)) | join(""))
+ "</div></main></div><script>\(js)</script>\(if $live != "" then "<script>\(livejs)</script>" else "" end)</body></html>"
