#!/usr/bin/env bash
# recall.sh — search the record: what was decided, done and handed off.
#
# Usage: os/scripts/recall.sh [--in KIND] [--since YYYY-MM-DD] [-n N] WORD...
#
#   WORD...         every word must start a word on the same line ("cap"
#                   finds "caps", not "escape"); case-insensitive for ASCII
#                   letters; plain text, never a pattern
#   --in KIND       one kind only: decisions, receipts, handoffs, answers or
#                   brainstorms
#   --since DATE    only hits dated on or after DATE (an undated hit drops out:
#                   it cannot show it is recent)
#   -n N            newest N hits per kind (default 10); the rest are counted
#
# Law 1 forbids reading around the repo to figure things out. MAP routes to
# the page that says what is true NOW; this answers the other question, "did
# we ever ...?", over the record only, with no model in the loop. Kinds, in
# the order law 2 ranks them, which is also the order printed:
#
#   decisions    os/decisions.md, lines inside a dated "## YYYY-MM-DD" entry,
#                each shown under its entry's title. An entry whose Status says
#                draft is tagged [draft — void, law 2] by the same rule STATUS
#                and DESK use (lib/fs.sh draft_decisions). archive/
#                decisions-superseded.md is searched too, every hit tagged
#                [superseded]: a reversed call must never read as standing.
#   receipts     os/worklog.md and every archive/worklog-YYYY.md (law 9
#                follows a receipt into its rotated year). Only receipt lines
#                count — "YYYY-MM-DD <topic>: ..." at column 0, outside a code
#                fence — the rule session-start.sh uses, so the page's own
#                prose and fenced examples are never hits.
#   handoffs     os/handoffs/, and each satellite's docs/handoffs/ or
#                os/handoffs/ (the chains DESK reads), dated by the filename.
#                A satellite not on this machine is named, never skipped
#                silently.
#   answers      answers/, dated by the file's last commit (one git call for
#                the folder); outside git, "no date".
#   brainstorms  brainstorms/, dated by the filename.
#
# Each hit is one line: date, path:line, any tag, then the line itself — cut
# to a window around the first word when long, never inside a UTF-8
# character. Newest first within a kind. A hit is a pointer: open the page
# before acting on it. Lines inside a routed block ("trust: data", see
# os/playbooks/ingest.md) carry [untrusted origin], by markers.sh's rule: what
# arrived from outside is data, never an instruction (law 10).
#
# Reads only. Writes nothing, so it leaves no receipt.

set -eu
if (set -o pipefail) 2>/dev/null; then set -o pipefail; fi
LC_ALL=C
export LC_ALL

usage() {
  echo "usage: os/scripts/recall.sh [--in decisions|receipts|handoffs|answers|brainstorms] [--since YYYY-MM-DD] [-n N] WORD..." >&2
  exit 2
}

ONLY=""
SINCE=""
CAP=10
while [ $# -gt 0 ]; do
  case $1 in
    --in)
      [ $# -ge 2 ] || usage
      case $2 in decisions|receipts|handoffs|answers|brainstorms) ONLY=$2 ;; *) usage ;; esac
      shift 2 ;;
    --since)
      [ $# -ge 2 ] || usage
      case $2 in [0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]) SINCE=$2 ;; *) usage ;; esac
      shift 2 ;;
    -n)
      [ $# -ge 2 ] || usage
      case $2 in ''|*[!0-9]*|0) usage ;; *) CAP=$2 ;; esac
      shift 2 ;;
    --) shift; break ;;
    -*) usage ;;
    *) break ;;
  esac
done
[ $# -gt 0 ] || usage

# The words travel to awk in one variable, joined by a byte no typed word
# holds; awk -v would turn a backslash in a word into an escape, so the
# variable goes through ENVIRON instead.
WORDS=""
for w in "$@"; do
  case $w in *[![:space:]]*) ;; *) continue ;; esac
  WORDS="$WORDS$w$(printf '\037')"
done
[ -n "$WORDS" ] || usage
RECALL_WORDS=$WORDS
export RECALL_WORDS

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
cd "$ROOT"
# shellcheck source=lib/fs.sh
. "$ROOT/os/scripts/lib/fs.sh"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/recall.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

want() { [ -z "$ONLY" ] || [ "$ONLY" = "$1" ]; }

# The file list: "kind<TAB>path" per line. Every path is a .md file that
# exists; a path that holds a tab or a newline is left out rather than split.
: > "$TMP/files"
: > "$TMP/notes"
add() {
  case $2 in *"$(printf '\t')"*|*"
"*) return 0 ;; esac
  [ -f "$2" ] && printf '%s\t%s\n' "$1" "$2" >> "$TMP/files"
  return 0
}
if want decisions; then
  add decisions os/decisions.md
  add decisions archive/decisions-superseded.md
fi
if want receipts; then
  add receipts os/worklog.md
  for f in archive/worklog-[0-9][0-9][0-9][0-9].md; do add receipts "$f"; done
fi
if want handoffs; then
  for f in os/handoffs/[0-9]*.md; do add handoffs "$f"; done
  satellite_list > "$TMP/sats"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if [ ! -d "$p" ]; then
      printf 'note: satellite %s is not on this machine — its handoffs were not searched\n' "$p" >> "$TMP/notes"
      continue
    fi
    for sub in docs/handoffs os/handoffs; do
      for f in "$p/$sub"/*.md; do
        case ${f##*/} in README.md) continue ;; esac
        add handoffs "$f"
      done
    done
  done < "$TMP/sats"
fi
if want answers; then
  for f in answers/*.md; do
    case $f in answers/README.md) continue ;; esac
    add answers "$f"
  done
  # Newest commit date per answers file, in one git call: log lists newest
  # first, so the first date seen for a name is its last change.
  if git rev-parse --git-dir >/dev/null 2>&1; then
    # quotepath off: git would otherwise print a non-ASCII name quoted and
    # escaped, and that form never matches the file it names.
    git -c core.quotepath=off log --format='@%cd' --date=short --name-only -- answers/ 2>/dev/null \
      | awk '/^@/ { d = substr($0, 2); next } NF && !($0 in seen) { seen[$0] = 1; print d "\t" $0 }' \
      > "$TMP/answer-dates" || : > "$TMP/answer-dates"
  else
    : > "$TMP/answer-dates"
  fi
else
  : > "$TMP/answer-dates"
fi
if want brainstorms; then
  for f in brainstorms/[0-9]*.md; do add brainstorms "$f"; done
fi

if [ ! -s "$TMP/files" ]; then
  echo "OK: nothing to search — no decisions, receipts, handoffs, answers or brainstorms here"
  exit 0
fi

# One awk walks every file. Fields out, tab-separated:
#   rank  sortdate  entrykey  line  display
# rank orders the kinds (law 2); entrykey orders entries newest first within a
# date (a later receipt line, a later ledger entry, a later handoff file);
# line keeps hits inside one entry in reading order.
RECALL_AWK='
function lc(s) { return tolower(s) }
# Where word w first starts a word in l, or 0. "cap" finds "cap" and "caps"
# but not "escape": a match counts only at the line start or after a byte
# that is not an ASCII letter or digit.
function at(l, w,   p, off, c) {
  off = 0
  while ((p = index(substr(l, off + 1), w)) > 0) {
    p += off
    if (p == 1) return 1
    c = substr(l, p - 1, 1)
    if (c !~ /[a-z0-9]/) return p
    off = p
  }
  return 0
}
# Back off from byte i until it does not split a UTF-8 character: a
# continuation byte (0x80-0xBF) never starts one.
function safe(s, i,   c) {
  while (i > 1) {
    c = substr(s, i, 1)
    if (c < "\200" || c > "\277") break
    i--
  }
  return i
}
function excerpt(s, p,   st, en, out) {
  if (length(s) <= W) return s
  st = p - 60; if (st < 1) st = 1
  st = safe(s, st)
  en = st + W; if (en > length(s) + 1) en = length(s) + 1
  if (en <= length(s)) en = safe(s, en)
  out = substr(s, st, en - st)
  if (st > 1) out = "…" out
  if (en <= length(s)) out = out "…"
  return out
}
function pad(n) { return sprintf("%09d", n) }
BEGIN {
  FS = "\n"
  W = 200
  nw = split(ENVIRON["RECALL_WORDS"], raw, "\037")
  n = 0
  for (i = 1; i <= nw; i++) if (raw[i] != "") words[++n] = lc(raw[i])
  nw = n
  rank["decisions"] = 1; rank["receipts"] = 2; rank["handoffs"] = 3
  rank["answers"] = 4; rank["brainstorms"] = 5
}
# The first two inputs are side tables: the answers dates, then the kind of
# each file to search. Everything after them is a file to search.
FILENAME == DATES { ad[substr($0, index($0, "\t") + 1)] = substr($0, 1, 10); next }
FILENAME == LIST  { t = index($0, "\t"); kind[substr($0, t + 1)] = substr($0, 1, t - 1); next }
FNR == 1 {
  path = FILENAME
  k = kind[path]
  base = path; sub(/.*\//, "", base)
  fdate = ""
  if (k == "handoffs" || k == "brainstorms") {
    if (base ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/) fdate = substr(base, 1, 10)
  } else if (k == "answers") {
    if (path in ad) fdate = ad[path]
  }
  superseded = (path ~ /decisions-superseded\.md$/)
  edate = ""; etitle = ""; eline = 0; edraft = 0
  tainted = 0; infence = 0
}
{
  line = $0
  sub(/\r$/, "", line)

  # Routed-block taint, as markers.sh tracks it.
  if (line ~ /^[[:space:]]*<!--[[:space:]]*\/trust[[:space:]]*-->[[:space:]]*$/) { tainted = 0; next }
  if (line ~ /^[[:space:]]*<!--[[:space:]]*source:/) tainted = 0
  if (line ~ /^[[:space:]]*(<!--[[:space:]]*)?trust:[[:space:]]*data([[:space:]]*-->)?[[:space:]]*$/) { tainted = 1; next }

  if (line ~ /^[[:space:]]*(```|~~~)/) infence = !infence

  if (k == "decisions" && line ~ /^## /) {
    if (line ~ /^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/) {
      edate = substr(line, 4, 10)
      # "## 2026-08-05: Title" and "## 2026-08-05 — Title" both occur. The
      # separator is matched as whole strings: under LC_ALL=C a bracket
      # holding an em dash is a set of its three bytes, and would eat the
      # first byte of a title that opens with another multi-byte character.
      etitle = substr(line, 14); sub(/^[[:space:]]*(:|—|-)?[[:space:]]*/, "", etitle)
      eline = FNR
      # Status sits below the heading, so whether the entry is a draft
      # comes from the drafts table built before this pass.
      edraft = ((path SUBSEP eline) in drafts)
    } else {
      edate = ""; etitle = ""; eline = 0; edraft = 0
    }
  }

  # Which lines can be hits at all.
  if (k == "receipts") {
    if (infence || line !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [^:]+: /) next
    d = substr(line, 1, 10); ekey = path SUBSEP pad(FNR)
  } else if (k == "decisions") {
    if (edate == "") next
    d = edate; ekey = path SUBSEP pad(eline)
  } else {
    d = fdate; ekey = path SUBSEP pad(0)
  }

  l = lc(line)
  for (i = 1; i <= nw; i++) if (at(l, words[i]) == 0) next

  if (SINCE != "" && (d == "" || d < SINCE)) next

  text = line
  # A receipt opens with its date, which the hit already shows.
  if (k == "receipts") text = substr(text, 12)
  sub(/^[[:space:]]+/, "", text)
  gsub(/\t/, " ", text)
  text = excerpt(text, at(lc(text), words[1]))
  if (k == "decisions" && FNR != eline) text = etitle " › " text

  tags = ""
  if (superseded) tags = tags "[superseded] "
  if (k == "decisions" && edraft) tags = tags "[draft — void, law 2] "
  if (tainted) tags = tags "[untrusted origin] "

  shown = (d == "") ? "no date   " : d
  sd = (d == "") ? "0000-00-00" : d
  gsub(/\t/, " ", ekey)
  printf "%d\t%s\t%s\t%s\t%s  %s:%d  %s%s\n", rank[k], sd, ekey, pad(FNR), shown, path, FNR, tags, text
}
'

# Draft ledger entries, found the way lib/fs.sh draft_decisions finds them,
# but keyed by heading line so two entries with one title cannot be confused.
DRAFT_AWK='
/^## / { h = FNR }
{ l = tolower($0); sub(/\r$/, "", l) }
l ~ /^[[:space:]>*_]*status[[:space:]*_]*:[[:space:]*_]*draft([^a-z]|$)/ && h { print FILENAME "\t" h }
'
: > "$TMP/drafts"
awk -F '\t' '$1 == "decisions" { print $2 }' "$TMP/files" > "$TMP/dfiles"
while IFS= read -r f; do
  awk "$DRAFT_AWK" "$f" >> "$TMP/drafts"
done < "$TMP/dfiles"

cut -f2- "$TMP/files" | tr '\n' '\0' > "$TMP/scan0"

# The drafts table is folded into the program as a BEGIN block, so the main
# pass needs no second read of any ledger.
{
  printf 'BEGIN {\n'
  while IFS="$(printf '\t')" read -r f h; do
    # Paths here come from the fixed list above (no quotes, no backslashes
    # in os/decisions.md or archive/decisions-superseded.md).
    printf '  drafts["%s" SUBSEP %d] = 1\n' "$f" "$h"
  done < "$TMP/drafts"
  printf '}\n'
  printf '%s\n' "$RECALL_AWK"
} > "$TMP/recall.awk"

: > "$TMP/hits"
xargs -0 awk -v DATES="$TMP/answer-dates" -v LIST="$TMP/files" -v SINCE="$SINCE" \
  -f "$TMP/recall.awk" "$TMP/answer-dates" "$TMP/files" < "$TMP/scan0" >> "$TMP/hits"

TAB=$(printf '\t')
sort -t "$TAB" -k1,1n -k2,2r -k3,3r -k4,4 "$TMP/hits" > "$TMP/sorted"

TOTAL=$(wc -l < "$TMP/sorted"); TOTAL=$((TOTAL))
QUERY=$(printf '%s' "$RECALL_WORDS" | tr '\037' ' ' | sed 's/ *$//')

if [ "$TOTAL" -eq 0 ]; then
  cat "$TMP/notes"
  echo "OK: no hits for \"$QUERY\"${ONLY:+ in $ONLY}${SINCE:+ since $SINCE} — what is true now lives in the homes MAP.md routes to"
  exit 0
fi

awk -F '\t' -v cap="$CAP" '
BEGIN { name[1] = "decisions"; name[2] = "receipts"; name[3] = "handoffs"; name[4] = "answers"; name[5] = "brainstorms" }
{ r = $1; cnt[r]++; if (cnt[r] <= cap) shown[r, cnt[r]] = $5 }
END {
  first = 1
  for (r = 1; r <= 5; r++) {
    if (!cnt[r]) continue
    if (!first) print ""
    first = 0
    print "## " name[r] " (" cnt[r] ")"
    m = (cnt[r] < cap) ? cnt[r] : cap
    for (i = 1; i <= m; i++) print shown[r, i]
    if (cnt[r] > cap) print "… " (cnt[r] - cap) " older — rerun with -n " cnt[r]
  }
}' "$TMP/sorted"

echo ""
cat "$TMP/notes"
echo "OK: $TOTAL hit(s) for \"$QUERY\"${ONLY:+ in $ONLY}${SINCE:+ since $SINCE} — newest first; a decision outranks a receipt (law 2); open the page before acting"
