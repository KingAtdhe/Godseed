#!/usr/bin/env python3
"""What weighs what inside an APK, an app bundle (.aab), a .zip or a .pck exported as .zip.
tools/apk_report.py build/godseed.apk [--top 30] [--warn-above MB]"""
import argparse, collections, os, re, zipfile

ap = argparse.ArgumentParser()
ap.add_argument("file")
ap.add_argument("--top", type=int, default=0)
ap.add_argument("--warn-above", type=float, default=0)
a = ap.parse_args()
z = zipfile.ZipFile(a.file)
files = [(re.sub(r"^((base|assetPackInstallTime)/)?(assets/)?", "", i.filename), i) for i in z.infolist()]
# imported file -> the art it came from, read from the .import files inside the package
source = {}
for name, i in files:
    if name.endswith(".import"):
        for m in re.findall(r'"res://(\.godot/imported/[^"]+)"', z.read(i).decode("utf8", "replace")):
            source[m] = name[:-7]


def group(name):
    src = source.get(name, name)
    part = src.split("/")
    if part[0] == "lib":
        return "engine library"
    if part[0] == "art" and len(part) > 2:
        kind = "textures" if "ctex" in name else "models" if name.endswith(".scn") else "other"
        return "art/%s %s" % (part[1], kind)
    if part[0] in ("audio", "addons"):
        return "/".join(part[:2])
    return "other"


rows = collections.defaultdict(lambda: [0, 0, 0])
for name, i in files:
    r = rows[group(name)]
    r[0] += i.compress_size
    r[1] += i.file_size
    r[2] += 1
print("%9s %9s %6s" % ("download", "unpacked", "files"))
for k, r in sorted(rows.items(), key=lambda x: -x[1][0]):
    print("%9.2f %9.2f %6d  %s" % (r[0] / 1e6, r[1] / 1e6, r[2], k))
size = os.path.getsize(a.file) / 1e6
print("%9.2f MB  %s" % (size, a.file))
if a.top:
    for name, i in sorted(files, key=lambda x: -x[1].compress_size)[:a.top]:
        print("%9.2f  %s" % (i.compress_size / 1e6, source.get(name, name)))
if a.warn_above and size > a.warn_above:
    print("::warning::the download is %.0f MB, the goal is %.0f MB" % (size, a.warn_above))
