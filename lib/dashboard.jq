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
def panel($title; $body): "<div class=panel><h3>\($title | esc)</h3>\($body)</div>";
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
  panel("P6 Prices ($ per 1M tokens)"; table(["Model", "since", "input", "cache write 5m", "cache write 1h", "cache read", "output", "history"];
    [$prices[0] | group_by(.model)[] | sort_by(.since) as $h | $h[-1] as $p
     | [($p.model | td), ($p.since | td), ("$\($p.input)" | td), (pr($p; "cw5m") | td), (pr($p; "cw1h") | td), (pr($p; "cache_read") | td), (pr($p; "output") | td),
        ($h | map("\(.since): $\(.input)/\(.cw5m)/\(.cw1h)/\(.cache_read)/\(.output)") | join("; ") | td)]]));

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
  + panel("P1 Cost"; "<p>Total \($T.usd | usd) · effective \($T | eff) per 1M tokens</p>"
      + table(["Plan (session)", "start", "workflow", "$"]; [$r.sessions[] | [(.s[0:8] | td), (.start[0:16] | td), (.wf | td), tdb(.usd | usd; .usd; $T.usd)]])
      + table(["Agent", "runs", "$", "$/1M tokens", "share"]; $runs | grows(.agent; $T.usd))
      + table(["Model", "runs", "$", "$/1M tokens", "share"]; $runs | grows(.model // "?"; $T.usd))
      + table(["Main vs subagent", "runs", "$", "share"]; [["main", $mn], ["subagents", $sb]] | map([(.[0] | td), (.[1].runs | td), tdb(.[1].usd | usd; .[1].usd; $T.usd), (.[1].usd | pctof($T.usd) | td)]))
      + table(["Week", "$"]; [$runs | map(select(.start != "")) | group_by(.start | wk)[] | [(.[0].start | wk | td), tdb(agg.usd | usd; agg.usd; $T.usd)]]))
  + panel("P2 Convergence"; "<p>First-pass accuracy (FPA): \($r.task_commits | fpa | frac) of \($tc | length) task commits</p>"
      + table(["Attempts", "task commits"]; [$tc | group_by(.attempts)[] | [(.[0].attempts | td), tdb(length | tostring; length; $tc | length)]])
      + table(["Reviewer verdict", "runs"]; [$runs | map(select(.agent != "main")) | group_by(.verdict)[] | [(.[0].verdict | td), tdb(length | tostring; length; $sb.runs)]]))
  + panel("P3 Outcomes by workflow version"; table(["Workflow", "sessions", "$", "N", "FPA", "C ($/N)", "E", "T"];
        [$r.outcomes[] | [(.wf | td), (.n | td), (.usd | usd | td), (.N | td), (.FPA | frac | td), (if .C == null then "-" else .C | usd end | td), (.E | frac | td), (if .T == null then "-" else "\(.T | round)s" end | td)]])
      + "<p>Verdict (indicative): \($r.verdict | esc)</p>"
      + table(["Bench workflow", "runs", "mean $", "passes"]; [bench_rows[] | [(.wf | td), (.n | td), (.usd | usd | td), (.pass | td)]]))
  + panel("P4 Tasks"; table(["Task", "runs", "duration", "files", "lines", "$"];
        [$runs | map(select(.agent == "implementer")) | group_by(.session + "|" + tk)[] | (.[0] | tk) as $k | ([$tt[] | select(.t == $k)] | first) as $x
         | [($k | td), (length | td), ("\(sum(.dur))s" | td), (($x.files // "-") | td), (($x.lines // "-") | td), (agg.usd | usd | td)]])
      + table(["Top 10 runs", "task", "model", "$", "duration"];
        [$runs | sort_by(-(.usd // 0)) | .[:10][] | [(.agent | td), (.desc | td), (.model | td), tdb(.usd | usd; .usd // 0; $T.usd), ("\(.dur)s" | td)]]))
  + panel("P5 Health"; "<ul>"
      + (if $P.report == null then "<li>(no transcript)</li>" else "" end)
      + ($runs | map(select(.usd == null)) | map("<li>unknown price: \("\(.agent) \(.desc) \(.model)" | esc)</li>") | join(""))
      + ($P.plans | map("<li>In Progress: \(esc)</li>") | join(""))
      + ($errs | map("<li>err \(.f | esc): \(.t | esc)</li>") | join(""))
      + (if $P.report != null and ($P.plans | length) == 0 and ($errs | length) == 0 and $r.unknown_price_runs == 0 then "<li>ok</li>" else "" end)
      + "</ul>")
  + "</section>";

# Print layout: one rule set, emitted under @media print and under body.pv (the preview button).
def light: "--bg:#fff;--fg:#000;--mut:#555;--bar:#9bbcf0;--bd:#ccc";
def prt: "@@.noprint{display:none!important}@@.rh{display:block}@@section[hidden]{display:block}@@section{break-after:page}@@.panel{break-inside:avoid}";
def css: "body{--bg:#fff;--fg:#111;--mut:#555;--bar:#9bbcf0;--bd:#ccc;background:var(--bg);color:var(--fg);font:14px system-ui,sans-serif;margin:1em}"
  + "@media(prefers-color-scheme:dark){body{--bg:#16181d;--fg:#e6e6e6;--mut:#999;--bar:#3a6ab0;--bd:#444}}"
  + "table{border-collapse:collapse;margin:.5em 0}th,td{border:1px solid var(--bd);padding:2px 8px;text-align:left}td.n{position:relative}"
  + ".bar{position:absolute;left:0;bottom:0;height:3px;background:var(--bar)}.rh{display:none;color:var(--mut)}.panel{margin:1em 0}"
  + "@media print{@page{size:A4}body{\(light)}\(prt | gsub("@@"; ""))}"
  + "body.pv{\(light)}\(prt | gsub("@@"; "body.pv "))";
def js: "var s=document.getElementById('sel');s.onchange=function(){document.querySelectorAll('section[data-project]').forEach(function(e){e.hidden=!!s.value&&e.dataset.project!==s.value})};"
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
| "<!DOCTYPE html><html lang=en><head><meta charset=utf-8><title>Workflow dashboard</title><style>\(css)</style></head><body>"
+ "<div class=noprint><h1>Workflow dashboard</h1><select id=sel><option value=\"\">All</option>"
+ ($projects | map("<option value=\"\(.dir | esc)\">\(.dir | esc)</option>") | join(""))
+ "</select> \(if $live != "" then "<b id=st>live</b> <span id=age></span> " else "" end)<button onclick=\"pv()\">Xem trước báo cáo</button> <button onclick=\"window.print()\">Xuất PDF</button></div>"
+ "<div id=lb><p class=rh>Workflow dashboard · Generated \($now | esc)</p>"
+ "<p>Generated \($now | esc)\(if $since != "" then " · since \($since | esc)" else "" end)</p>"
+ panel("Summary"; table(["Project", "runs", "sessions", "$", "$/1M tokens", "FPA", "unknown price"];
    [$sm[] | .p as $p | ($p | R) as $r
     | [($p.dir | td), (.a.runs | td), ($r.sessions | length | td), tdb(.a.usd | usd; .a.usd; $mx), (.a | eff | td), ($r.task_commits | fpa | frac | td), ($r.unknown_price_runs | td)]]))
+ prices_panel
+ ($projects | map(section($tasks)) | join(""))
+ "</div><script>\(js)</script>\(if $live != "" then "<script>\(livejs)</script>" else "" end)</body></html>"
