#!/usr/bin/env python3
"""decision-ledger: AskUserQuestion の件数を session の記録から数え、TSV の台帳に残す。

台帳には数・月・session ID・project のディレクトリ名だけを書く。質問文・選択肢・答えは書かない。
"""
import glob
import json
import os
import re
import sys
import tempfile

COLUMNS = [
    "session_id", "month", "project", "asks", "questions", "multi_select",
    "unparsed", "with_rec", "took_rec", "other_option", "free_text",
]
NUM = COLUMNS[3:]
SUMMARY_TITLE = "# dev-crew を使った session 全体の質問（skill の実行中に限らない）"
SUMMARY_COLUMNS = [
    "month", "sessions", "questions", "multi_select", "unparsed",
    "with_rec", "took_rec", "took_rec_pct", "free_text",
]
# 閉じタグまで揃ったものだけを dev-crew の実行と見なす（本文中の引用を拾わない）
COMMAND_RE = re.compile(r"<command-name>/dev-crew:[^<]*</command-name>")


class UsageError(Exception):
    pass


class LedgerError(Exception):
    pass


def warn(msg):
    print("WARN: " + msg, file=sys.stderr)


def home_dir():
    return os.environ.get("HOME") or os.path.expanduser("~")


def default_ledger():
    base = os.environ.get("XDG_DATA_HOME") or os.path.join(home_dir(), ".local", "share")
    return os.path.join(base, "dev-crew", "decision-ledger.tsv")


def parse_args(argv, allowed):
    opts = {}
    i = 0
    while i < len(argv):
        a = argv[i]
        if a not in allowed:
            raise UsageError("unknown argument: " + a)
        if i + 1 >= len(argv):
            raise UsageError("missing value for " + a)
        opts[a] = argv[i + 1]
        i += 2
    return opts


# ---- ledger ---------------------------------------------------------------

def load_ledger(path):
    """{(session_id, month): [11 str]}。無ければ空。壊れていれば LedgerError。"""
    if not os.path.exists(path):
        return {}
    try:
        with open(path, encoding="utf-8") as f:
            text = f.read()
    except (OSError, UnicodeDecodeError) as e:
        raise LedgerError("cannot read ledger %s: %s" % (path, e))
    lines = text.split("\n")
    if lines and lines[-1] == "":
        lines.pop()
    if not lines or lines[0].split("\t") != COLUMNS:
        raise LedgerError("ledger header is not the expected one: " + path)
    rows = {}
    for n, line in enumerate(lines[1:], start=2):
        f = line.split("\t")
        if len(f) != len(COLUMNS):
            raise LedgerError("ledger line %d has %d columns, expected %d" % (n, len(f), len(COLUMNS)))
        for v in f[3:]:
            if not v.isdigit():
                raise LedgerError("ledger line %d has a non-numeric count" % n)
        rows[(f[0], f[1])] = f
    return rows


def write_ledger(path, rows):
    d = os.path.dirname(os.path.abspath(path))
    os.makedirs(d, exist_ok=True)
    body = "\t".join(COLUMNS) + "\n"
    for k in sorted(rows):
        body += "\t".join(rows[k]) + "\n"
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".decision-ledger.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(body)
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)
    except BaseException:
        if os.path.exists(tmp):
            os.unlink(tmp)
        raise


# ---- session reading ------------------------------------------------------

def flatten(content):
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return "".join(
            x.get("text", "") for x in content
            if isinstance(x, dict) and isinstance(x.get("text"), str))
    return ""


def read_session(path):
    """-> dict(malformed, dev_crew, asks=[(id, month, questions)], results={id: text}, warnings=[])"""
    malformed = 0
    dev_crew = False
    asks = {}
    order = []
    results = {}
    warnings = []
    # 不正なバイトを置換文字に変えて読むと、答えの行が壊れたのに壊れていないと判定され、
    # 既存の行が unparsed に上書きされる。行ごとに厳密にデコードして壊れた行に数える
    with open(path, "rb") as f:
        for raw in f:
            if not raw.strip():
                continue
            try:
                obj = json.loads(raw.decode("utf-8"))
            except ValueError:
                malformed += 1
                continue
            if not isinstance(obj, dict):
                malformed += 1
                continue
            if obj.get("isSidechain") is True:
                continue
            msg = obj.get("message")
            if not isinstance(msg, dict):
                continue
            content = msg.get("content")
            if isinstance(content, str):
                if COMMAND_RE.search(content):
                    dev_crew = True
                continue
            if not isinstance(content, list):
                continue
            ts = obj.get("timestamp")
            month = ts[:7] if isinstance(ts, str) and ts else "unknown"
            for el in content:
                if not isinstance(el, dict):
                    continue
                t = el.get("type")
                if t == "text":
                    txt = el.get("text")
                    if isinstance(txt, str) and COMMAND_RE.search(txt):
                        dev_crew = True
                elif t == "tool_use":
                    inp = el.get("input")
                    name = el.get("name")
                    if name == "Skill" and isinstance(inp, dict):
                        sk = inp.get("skill")
                        if isinstance(sk, str) and sk.startswith("dev-crew:"):
                            dev_crew = True
                    elif name == "AskUserQuestion":
                        tid = el.get("id")
                        if not isinstance(tid, str):
                            malformed += 1
                            continue
                        key = json.dumps(inp, sort_keys=True, ensure_ascii=False)
                        if tid in asks:
                            if asks[tid][2] != key:
                                warnings.append(
                                    "tool_use id %s repeated with different input" % tid)
                            continue
                        qs = inp.get("questions") if isinstance(inp, dict) else None
                        asks[tid] = (month, qs if isinstance(qs, list) else [], key)
                        order.append(tid)
                elif t == "tool_result":
                    tid = el.get("tool_use_id")
                    if not isinstance(tid, str):
                        malformed += 1
                        continue
                    if tid not in results:
                        results[tid] = flatten(el.get("content"))
    return {
        "malformed": malformed,
        "dev_crew": dev_crew,
        "asks": [(tid, asks[tid][0], asks[tid][1]) for tid in order],
        "results": results,
        "warnings": warnings,
    }


def is_rec(label):
    return "Recommended" in label or "推奨" in label


def find_marker(result, marker):
    """答えの区切り（前置きの ': ' か、答え同士をつなぐ ', '）の直後にある marker だけを採る。
    答えの後ろに 'selected preview:' の複数行ブロックが付くと、区切りの直前が '"' とは限らない。
    他の質問の自由記述の中の ' "Q2"="..."'（直前が空白）を、この質問の答えと取り違えないため。"""
    start = 0
    while True:
        idx = result.find(marker, start)
        if idx < 0:
            return -1
        head = result[:idx]
        if idx == 0 or head.endswith(", ") or head.endswith(": "):
            return idx
        start = idx + 1


def classify(q, result):
    """-> カウンタ名のリスト（questions は呼び出し側で足す）。"""
    text = q.get("question") if isinstance(q, dict) else None
    if not isinstance(text, str) or result is None:
        return ["unparsed"]
    marker = '"' + text + '"="'
    idx = find_marker(result, marker)
    if idx < 0:
        return ["unparsed"]
    if q.get("multiSelect") is True:
        return ["multi_select"]
    after = result[idx + len(marker):]
    options = q.get("options")
    labels = []
    if isinstance(options, list):
        labels = [o["label"] for o in options
                  if isinstance(o, dict) and isinstance(o.get("label"), str)]
    has_rec = any(is_rec(l) for l in labels)
    matched = [l for l in labels if after.startswith(l + '"')]
    out = []
    if has_rec:
        out.append("with_rec")
    if not matched:
        out.append("free_text")
    else:
        best = max(matched, key=len)
        out.append("took_rec" if is_rec(best) else "other_option")
    return out


def count_session(sess):
    """-> {month: {column: int}}"""
    months = {}
    for tid, month, qs in sess["asks"]:
        c = months.setdefault(month, {k: 0 for k in NUM})
        c["asks"] += 1
        result = sess["results"].get(tid)
        for q in qs:
            c["questions"] += 1
            for name in classify(q, result):
                c[name] += 1
    return months


# ---- record ---------------------------------------------------------------

def cmd_record(argv):
    opts = parse_args(argv, ("--projects-dir", "--ledger"))
    pdir = opts.get("--projects-dir") or os.path.join(home_dir(), ".claude", "projects")
    ledger_path = opts.get("--ledger") or default_ledger()
    if not os.path.isdir(pdir):
        raise UsageError("projects dir not found: " + pdir)
    ledger = load_ledger(ledger_path)

    new = upd = kept = 0
    rows = dict(ledger)
    for path in sorted(glob.glob(os.path.join(pdir, "*", "*.jsonl"))):
        if not os.path.isfile(path):
            continue
        sid = os.path.basename(path)[:-len(".jsonl")]
        # タブ・改行が入ると TSV の列が崩れ、台帳を読み戻せなくなる
        project = re.sub(r"[\t\r\n]", " ", os.path.basename(os.path.dirname(path)))
        try:
            sess = read_session(path)
        except OSError as e:
            warn("%s: cannot read file (%s)" % (sid, e))
            continue
        for w in sess["warnings"]:
            warn("%s: %s" % (sid, w))
        if sess["malformed"]:
            warn("%s: skipped %d malformed line(s)" % (sid, sess["malformed"]))
        old = {k: v for k, v in ledger.items() if k[0] == sid}
        counted = count_session(sess) if sess["dev_crew"] else {}
        if not counted and not old:
            continue
        if old:
            reason = None
            if sess["malformed"]:
                reason = "malformed lines in the session"
            elif any(counted.get(m, {}).get("questions", 0) < int(v[4])
                     for (_, m), v in old.items()):
                reason = "fewer questions than recorded"
            if reason:
                warn("%s: kept existing rows (%s)" % (sid, reason))
                kept += len(old)
                continue
        for month, c in counted.items():
            key = (sid, month)
            if key in ledger:
                upd += 1
            else:
                new += 1
            rows[key] = [sid, month, project] + [str(c[k]) for k in NUM]
    write_ledger(ledger_path, rows)
    print("recorded: new %d / updated %d / kept %d; ledger rows %d" % (new, upd, kept, len(rows)))
    return 0


# ---- summary --------------------------------------------------------------

def cmd_summary(argv):
    opts = parse_args(argv, ("--ledger",))
    ledger_path = opts.get("--ledger") or default_ledger()
    if not os.path.exists(ledger_path):
        raise UsageError("ledger not found: " + ledger_path)
    rows = load_ledger(ledger_path)
    agg = {}
    for (_, month), v in rows.items():
        a = agg.setdefault(month, {"sessions": 0, **{k: 0 for k in NUM}})
        a["sessions"] += 1
        for name, val in zip(COLUMNS[3:], v[3:]):
            a[name] += int(val)
    print(SUMMARY_TITLE)
    print("\t".join(SUMMARY_COLUMNS))
    for month in sorted(agg):
        a = agg[month]
        pct = str(100 * a["took_rec"] // a["with_rec"]) if a["with_rec"] else "-"
        print("\t".join([month, str(a["sessions"]), str(a["questions"]),
                         str(a["multi_select"]), str(a["unparsed"]),
                         str(a["with_rec"]), str(a["took_rec"]), pct,
                         str(a["free_text"])]))
    return 0


def main(argv):
    try:
        if not argv:
            raise UsageError("usage: decision-ledger.sh record|summary [options]")
        cmd, rest = argv[0], argv[1:]
        if cmd == "record":
            return cmd_record(rest)
        if cmd == "summary":
            return cmd_summary(rest)
        raise UsageError("unknown subcommand: " + cmd)
    except UsageError as e:
        print("ERROR: " + str(e), file=sys.stderr)
        return 2
    except LedgerError as e:
        print("ERROR: " + str(e), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
