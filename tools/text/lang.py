#!/usr/bin/env python3
"""The translations: collects every player-facing text and checks lang/<code>.po against it.

python3 tools/text/lang.py              writes lang/godseed.pot and brings every lang/*.po up to date (new texts come in
                                        empty, texts no longer used go out), then checks
python3 tools/text/lang.py --check      only the check; exit code 1 when a placeholder, plural or space is wrong
python3 tools/text/lang.py --todo de    the texts without a translation, as JSON lines
python3 tools/text/lang.py --merge de file.json   puts {"English": "translation"} in (several files may follow)

Texts come from tools/text/strings.py (its scan of the scripts), every Lang.t / Lang.f / Lang.k call, and the words in
tools/text/words.txt that the code builds or reads from ids (resources, classes). A text that is the same in every language (names) is
listed there after "=".
Placeholders: %s %d %.1f %% in the same order, or numbered (%2$s); {name} and {0%} as they are; [one|more] plurals may
differ in number from the English, since languages do.
Names in sentences: a translation may ask for a form of a name, "%s:dat" or "{site:acc}" (FORMS), and pick by its gender,
"[1$m:...|f:...|n:...]". The forms and genders are entries with msgctxt (the form, or "gender") in each lang/<code>.po,
kept at the end of the file; scripts/ui/lang.gd puts them in.
"""
import json, os, re, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LANGS = ["de", "fr", "es", "it", "pt_BR", "pl"]
LIT = r'"((?:[^"\\]|\\.)*)"'
FORMS = ["nom", "gen", "dat", "acc", "ins", "loc", "art"]
FORM_RX = r"(?::(?:" + "|".join(FORMS) + r"))?"


def unescape(t):
    t = re.sub(r"\\u([0-9A-Fa-f]{4})", lambda m: chr(int(m.group(1), 16)), t)
    return t.replace("\\n", "\n").replace("\\t", "\t").replace('\\"', '"').replace("\\'", "'").replace("\\\\", "\\")


def collect():
    """{English: where}"""
    src = open(os.path.join(ROOT, "tools/text/strings.py"), encoding="utf-8").read()
    ns = {"__file__": os.path.join(ROOT, "tools/text/strings.py"), "__name__": "strings"}
    argv, out = sys.argv, sys.stdout
    sys.argv, sys.stdout = ["strings.py", "--check"], open(os.devnull, "w")
    exec(compile(src, "strings.py", "exec"), ns)
    sys.argv, sys.stdout = argv, out
    texts, same, drop, own = {}, set(), set(), set()
    for line in open(os.path.join(ROOT, "tools/text/words.txt"), encoding="utf-8"):
        line = line.rstrip("\n")
        if line.startswith("="): same.add(line[1:])
        elif line.startswith("-"): drop.add(unescape(line[1:]))
        elif line and line[0] != "#": texts[unescape(line)] = "words.txt"; own.add(unescape(line))
    for rel, n, t, marks, _ in ns["rows"]:
        t = unescape(t)
        if "voiced" in marks: t = re.sub(r"\[[^\]]*\]\s*", "", t).strip()
        texts.setdefault(t, "%s:%d%s" % (rel, n, " voiced" if "voiced" in marks else ""))
    for d, _, fs in os.walk(os.path.join(ROOT, "scripts")):
        for f in sorted(fs):
            rel = os.path.relpath(os.path.join(d, f), ROOT)
            if not f.endswith(".gd") or f == "lang.gd": continue
            s = open(os.path.join(ROOT, rel), encoding="utf-8").read()
            for m in re.finditer(r"Lang\.[tfk]\(", s):
                # the first argument: every literal in it (a text, or texts chosen by a condition)
                i, dep, q, arg = m.end(), 0, False, ""
                while i < len(s):
                    c = s[i]
                    if q:
                        if c == "\\": arg += c; i += 1; c = s[i]
                        elif c == '"': q = False
                    elif c == '"': q = True
                    elif c in "([{": dep += 1
                    elif c in ")]}":
                        dep -= 1
                        if dep < 0: break
                    elif c == "," and dep == 0: break
                    arg += c; i += 1
                arg = re.sub(r'"\s*(\\\s*)?\+\s*(\\\s*)?"', "", arg)
                arg = re.sub(r'(\.get\(|==|!=|\bin|\[)\s*\[?' + LIT, " ", arg) if not arg.startswith("[") else arg
                for k in re.findall(LIT, arg):
                    k = unescape(k)
                    if re.search(r"[A-Za-z]{2}", re.sub(r"%[-+0-9.]*[dsf]|\{[^}]*\}", "", k)) or " " in k:
                        texts.setdefault(k, "%s:%d" % (rel, s.count("\n", 0, m.start()) + 1))
    one = open(os.path.join(ROOT, "scripts/ui/lang.gd"), encoding="utf-8").read()
    for a, b in re.findall(r'"([^"]+)": "([^"]+)"', one[one.index("const ONE"):one.index("static var code")]):
        texts.setdefault(a, "one"); texts.setdefault(b, "one")
    texts = {k: v for k, v in texts.items() if k not in same and k not in drop and (k in own or re.search("[A-Za-z]", re.sub(r"%[-+0-9.]*[dsf]", "", k)))}
    return texts, same


def esc(t): return t.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")


FORMS_OF = {}   # path -> {(form, English): text}: the names' forms and genders (msgctxt)


def read_po(path):
    out, key, val, mode, ctx, forms = {}, None, "", "", "", {}
    FORMS_OF[path] = forms
    if not os.path.exists(path): return out
    def put():
        if key is None: return
        if ctx: forms[(ctx, key)] = val
        else: out[key] = val
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        m = re.match(r'(msgctxt|msgid|msgstr)?\s*"(.*)"$', line)
        if not m: continue
        if m.group(1) == "msgctxt":
            put(); key, ctx, mode = None, unescape(m.group(2)), "ctx"
        elif m.group(1) == "msgid":
            if mode != "ctx": put(); ctx = ""
            key, val, mode = unescape(m.group(2)), "", "id"
        elif m.group(1) == "msgstr": val, mode = unescape(m.group(2)), "str"
        elif mode == "id": key += unescape(m.group(2))
        elif mode == "ctx": ctx += unescape(m.group(2))
        else: val += unescape(m.group(2))
    put()
    out.pop("", None)
    return out


def tied(t, code):
    """No line may start with "%" (de, fr, es) or a French ":" "!" "?" ";" "»": the space before it does not break."""
    if code in ("de", "fr", "es"): t = re.sub(r"(?<=[0-9d}]) (?=%(?![a-zA-Z(+.\d]))", "\u00a0", t)
    if code == "fr": t = re.sub(r"(?<=\S) (?=[:;!?»])", "\u00a0", t).replace("« ", "«\u00a0")
    return t


def write_po(path, texts, tr, code):
    with open(path, "w", encoding="utf-8") as f:
        f.write('# GODSEED, %s. Machine-made; no native speaker has read it yet.\n# Rules and glossary: lang/glossary.md. Check: python3 tools/text/lang.py --check\n'
                'msgid ""\nmsgstr ""\n"Language: %s\\n"\n"Content-Type: text/plain; charset=UTF-8\\n"\n' % (code or "template", code))
        for k, where in sorted(texts.items(), key=lambda x: (x[1].split(":")[0], int((re.findall(r":(\d+)", x[1]) or [0])[0]))):
            f.write('\n#: %s\nmsgid "%s"\nmsgstr "%s"\n' % (re.sub(r":\d+", "", where), esc(k), esc(tied(tr.get(k, ""), code))))
        forms = FORMS_OF.get(path, {})
        if forms:
            f.write('\n# Names in sentences: the forms a translation asks for ("%s:dat") and genders. docs/GODOT.md "Names in sentences".\n')
        for (c, k), v in sorted(forms.items(), key=lambda x: (x[0][1], x[0][0])):
            if k in texts: f.write('\nmsgctxt "%s"\nmsgid "%s"\nmsgstr "%s"\n' % (esc(c), esc(k), esc(v)))


def marks(t):
    """The placeholders with the argument each takes."""
    out, n = [], 0
    for m in re.finditer(r"%%|%(?:(\d+)\$)?([-+0-9.]*[dsf])" + FORM_RX + r"|\{[^}|]*\}", t):
        if m.group() == "%%": out.append("%%")
        elif m.group()[0] == "{": out.append(re.sub(r":\w+\}$", "}", m.group()))
        else:
            i = int(m.group(1)) if m.group(1) else (n := n + 1)
            out.append("%d%s" % (i, m.group(2)))
    return sorted(out)


def check(texts, code, tr):
    bad = []
    forms = {"pl": 3}.get(code, 2)
    for k in texts:
        v = tr.get(k, "")
        if v == "": continue
        if marks(k) != marks(v) and not ("%%" in k and [x for x in marks(k) if x != "%%"] == [x for x in marks(v) if x != "%%"] and not re.search(r"%(?!%|\d+\$|[-+0-9.]*[dsf])", v)):
            bad.append("placeholders %s / %s: %r -> %r" % (marks(k), marks(v), k, v))
        for b in re.findall(r"\[([^\[\]]*\|[^\[\]]*)\]", v):
            if re.match(r"^\w+\$[mfnp]:", b):
                if not all(re.match(r"^(\w+\$)?[mfnp]:", o) for o in b.split("|")): bad.append("gender choice: %r" % v)
                continue
            if len(b.split("|")) != forms: bad.append("%d plural forms, not %d: %r" % (len(b.split("|")), forms, v))
        if v.count("[") != v.count("]"): bad.append("bracket: %r" % v)
        if k[:1].isspace() != v[:1].isspace() or k[-1:].isspace() != v[-1:].isspace(): bad.append("space at the end: %r -> %r" % (k, v))
        if k.count("\n") != v.count("\n"): bad.append("line breaks: %r -> %r" % (k, v))
    for (c, k), v in FORMS_OF.get(os.path.join(ROOT, "lang", code + ".po"), {}).items():
        if k not in texts: bad.append("a form of a name the game no longer has: %s %r" % (c, k))
        elif c == "gender":
            if v not in ("m", "f", "n", "p"): bad.append("gender %r of %r is not m, f, n or p" % (v, k))
        elif c not in FORMS: bad.append("unknown form %r of %r" % (c, k))
        elif v and marks(k) != marks(v): bad.append("placeholders of form %s: %r -> %r" % (c, k, v))
    # a translated word that is itself an English key would be translated twice
    for k, v in tr.items():
        if v in texts and v != k and tr.get(v, "") not in ("", v): bad.append("%r -> %r is itself a text -> %r" % (k, v, tr[v]))
    return bad


def main():
    texts, same = collect()
    if "--todo" in sys.argv:
        code = sys.argv[sys.argv.index("--todo") + 1]
        tr = read_po(os.path.join(ROOT, "lang", code + ".po"))
        for k in texts:
            if not tr.get(k): print(json.dumps(k, ensure_ascii=False))
        return 0
    merge = {}
    if "--merge" in sys.argv:
        i = sys.argv.index("--merge")
        for p in sys.argv[i + 2:]: merge.update(json.load(open(p, encoding="utf-8")))
    fail = 0
    if "--check" not in sys.argv: write_po(os.path.join(ROOT, "lang/godseed.pot"), texts, {}, "")
    for code in LANGS:
        path = os.path.join(ROOT, "lang", code + ".po")
        tr = read_po(path)
        if merge and sys.argv[sys.argv.index("--merge") + 1] == code:
            for k in merge:
                fm = re.match(r"^@(\w+) (.*)$", k, re.S)   # "@dat The Iron Covenant": a form of a name
                if fm: FORMS_OF[path][(fm.group(1), fm.group(2))] = merge[k]
                if (fm.group(2) if fm else k) not in texts: print("%s: not a text of the game: %r" % (code, k))
            tr.update({k: v for k, v in merge.items() if not k.startswith("@")})
        if "--check" not in sys.argv: write_po(path, texts, tr, code)
        done = sum(1 for k in texts if tr.get(k))
        bad = check(texts, code, tr)
        fail += len(bad)
        print("%s: %d of %d texts translated (%.1f%%), %d wrong" % (code, done, len(texts), 100.0 * done / len(texts), len(bad)))
        for b in bad: print("   ", b)
        if "--check" in sys.argv:
            for k in texts:
                if not tr.get(k): print("    untranslated: %r" % k)
    print("FAILED" if fail else "ok")
    return 1 if fail else 0


if __name__ == "__main__": sys.exit(main())
