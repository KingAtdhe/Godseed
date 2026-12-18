#!/usr/bin/env python3
"""Lists every player-facing string of the game and where it is, for the translators.

python3 tools/text/strings.py            writes tools/text/strings.md
python3 tools/text/strings.py --check    only the counts

A string is player-facing when it reads like language (words with spaces, or one word in a UI call or a name/title/
text field). Ids, paths, node names and prints are left out. Each is marked when it will break in another language:
  plural  a count in front of a noun (or a glued -s / -es): needs plural forms
  name    a %s or {x} is filled with a name, resource or place: gender, case and article depend on it
  glue    part of a sentence: put together with + , a condition, or text that starts or ends mid-sentence
  voiced  recorded: the English is fixed, the translation is a subtitle
  order   two or more placeholders without names: the order can't change in a translation
"""
import os, re, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SKIP = ("scripts/test/", "scripts/ui/lang.gd", "scripts/units/", "scripts/fx/", "scripts/city/villager.gd", "scripts/world/map_props.gd")
UI = re.compile(r"(_text|_title|_button|_line|_page|_modal\w*|_refuse|_show_toast|_banner_note|label|button|toggle|_switch|"
                r"send_mail|show_line|header|add_item|modal|open|_lost)\(|\.text\s*[=+]|\b(return|append|lines|parts|notes)\b|"
                r"\"(name|title|text|sub|skill_name|one|good|bad|stats|lines)\":|const [A-Z_]+")
NOT = re.compile(r"print\(|push_(error|warning)\(|preload\(|point_at_button\(|BUTTON_ICONS")
CALL = re.compile(r"(find_children|find_child|get_node|load|has_state|loop|play|tmat|_model|add_theme\w*|set_shader_parameter|has_theme\w*|"
                  r"get_meta|set_meta|has_meta|tex|scene|plate|panel|res|get|has|begins_with|bonus|tech|level|connect|has_aspect|"
                  r"has_effect|av|pv|av_or|lead_talent|note|_book|is_phase|call|god|play_at|picture|quicksave|replace|split|join)\(\s*$")
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')


def statements(path):
    """(first line, code) per logical line, comments cut."""
    buf, first, depth = "", 0, 0
    for n, raw in enumerate(open(path, encoding="utf-8"), 1):
        line, q, i = "", False, 0
        while i < len(raw):
            c = raw[i]
            if c == "\\" and q:
                line += raw[i:i + 2]; i += 2; continue
            if c == '"': q = not q
            if c == "#" and not q: break
            line += c; i += 1
        if not buf: first = n
        buf += "\x01%d\x02" % n + line.rstrip()
        bare = LIT.sub('""', line)
        depth += sum(bare.count(x) for x in "([{") - sum(bare.count(x) for x in ")]}")
        if depth <= 0 or bare.rstrip().endswith(("():", "):")) or re.search(r"[\],}\s]$", line) and depth < 3 and "const" in buf[:12]:
            if not bare.rstrip().endswith("\\"):
                yield first, buf
                buf = ""
                if not bare.startswith("\t"): depth = max(depth, 0)
                depth = 0 if depth < 0 else (depth if "const" in bare[:6] else 0)
    if buf: yield first, buf


def wordy(t):
    plain = re.sub(r"%[-+0-9.]*[dsf%]|\{[^}]*\}|\\[nu][0-9A-Fa-f]{0,4}", " ", t)
    return re.search(r"[A-Za-z]{2,}", plain) is not None, plain


def marks(t, before, after, stmt):
    m = []
    ph = re.findall(r"%[-+0-9.]*[dsf]|\{[^}]*\}", t)
    if re.search(r"(%d|\{[^}]*\}) (\w+ )?[a-z]+s\b", t) and not re.search(r"(%d|\{\w+\}) (s|is|as|less|hours)\b", t) or t in ("s", "es"):
        m.append("plural")
    if re.search(r"%s", t) and wordy(t)[0]: m.append("name")
    s = t.strip()
    if t != s and wordy(t)[0] or before.rstrip().endswith("+") or after.lstrip().startswith("+") or \
            re.match(r"\s*(if|else)\b", after) and re.match(r"[a-z,(]", s) or re.search(r"\belse\s*$", before) and re.match(r"[a-z,(]", s):
        m.append("glue")
    if len(ph) > 1 and any(p[0] == "%" for p in ph): m.append("order")
    return m


def scan(rel):
    out = []
    for _, st in statements(os.path.join(ROOT, rel)):
        code = re.sub(r"\x01\d+\x02", "", st)
        if NOT.search(code): continue
        merged = []      # literals split over lines with + are one string
        for m in LIT.finditer(st):
            before, after, t = st[:m.start()], st[m.end():], m.group(1)
            b = re.sub(r"\x01\d+\x02", "", before).rstrip(" \t\\"); a = re.sub(r"\x01\d+\x02", "", after)
            line = int(re.findall(r"\x01(\d+)\x02", before)[-1]) if "\x01" in before else 0
            if re.match(r"\s*:(?!=)", a) and re.search(r"[{,]\s*$", b) or re.search(r"(==|!=|\bin|\bhas|\bmatch)\s*\[?$", b) or \
                    re.match(r"\s*\]?\s*(==|!=)", a) or re.search(r"\w\[$", b) or CALL.search(b) or t.startswith("res://") or "/" in t and " " not in t:
                merged.append(None); continue
            if re.search(r'"(scene|gdd|seed|sapling|elite|icon|model)":$', b): merged.append(None); continue
            ok, plain = wordy(t)
            many = re.search(r"[A-Za-z,.:%'] +[A-Za-z0-9(%]|[A-Za-z] *[:.!?]$", t.strip()) is not None
            if not ok or not many and (not UI.search(code) or not re.match(r"^\s*[+(]?\W*[A-Z][a-z]+(-[a-z]+)*\W*$", t) and t.strip() not in ("home", "away")):
                merged.append(None); continue
            if b.endswith("+") and merged and merged[-1] and merged[-1]["end"].strip() in ("+", "+\\"):
                merged[-1]["t"] += t
                merged[-1]["a"] = a
            else:
                merged.append({"t": t, "line": line, "b": b, "a": a})
            for k in merged:
                if k: k["end"] = ""
            merged[-1]["end"] = a[:a.find('"')] if '"' in a else a
        for k in merged:
            if k: out.append((rel, k["line"], k["t"], marks(k["t"], k["b"], k["a"], code), code))
    return out


rows = []
for d, _, fs in os.walk(os.path.join(ROOT, "scripts")):
    for f in sorted(fs):
        rel = os.path.relpath(os.path.join(d, f), ROOT)
        if f.endswith(".gd") and not rel.startswith(SKIP): rows += scan(rel)
# recorded: a translation is a subtitle, and the English must stay as it was spoken
for rel in {r[0] for r in rows}:
    on = False
    for n, l in enumerate(open(os.path.join(ROOT, rel), encoding="utf-8"), 1):
        on = on and l[0] != "}" or re.match(r"const (GOD_VOICE|STAGE_LINES|VOICE)\b", l) is not None
        for r in rows:
            if on and r[0] == rel and r[1] == n: r[3].append("voiced")
rows.sort(key=lambda r: (r[0], r[1]))
count = {k: sum(k in r[3] for r in rows) for k in ("plural", "name", "glue", "order", "voiced")}
print("%d strings in %d files, %d words; %s" % (len(rows), len({r[0] for r in rows}),
      sum(len(re.findall(r"[A-Za-z']+", r[2])) for r in rows), ", ".join("%s %d" % x for x in count.items())))
if "--check" not in sys.argv:
    head = open(os.path.join(ROOT, "tools/text/notes.md"), encoding="utf-8").read()
    with open(os.path.join(ROOT, "tools/text/strings.md"), "w", encoding="utf-8") as o:
        o.write(head.rstrip() + "\n\n## Every string\n\nMade by `tools/text/strings.py` (run it again after changing texts): %d strings. Marks: see the script's head.\n" % len(rows))
        last = ""
        for rel, n, t, m, _ in rows:
            if rel != last:
                o.write("\n### %s\n\n| Line | String | Marks |\n|---|---|---|\n" % rel); last = rel
            o.write("| %d | `%s` | %s |\n" % (n, t.replace("|", "\\|").replace("`", "'"), ", ".join(m)))
