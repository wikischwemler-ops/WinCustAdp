"""Opera sync through the repo: export (reference PC -> config/) and import (config/ -> Opera).

  py -3 opera_sync.py export             read Opera, write config/opera-*.json (Opera may stay open)
  py -3 opera_sync.py import             merge config/opera-*.json into Opera (Opera must be closed)
  py -3 opera_sync.py import --replace   same, but Speed Dial gets exactly the tiles of the config
                                         (order as listed, own extra tiles behind them)

What is carried over (nothing else, never passwords, cookies, logins, history, tokens):
  config/opera-speeddial.json   Speed Dial tiles (name, address)
  config/opera-bookmarks.json   bookmarks bar (name, address, folders)
  config/opera-prefs.json       a few start page / address bar settings (whitelist below)

Import only ADDS what is missing (compared by address) and never deletes or
changes existing tiles/bookmarks, unless --replace is given for the tiles.
Both Opera files are written together: "Bookmarks" and "EncryptedBookmarks2"
(otherwise Opera keeps reading the encrypted copy). Backups: *.wincustadp.bak.

Test against a copy of a profile: set OPERA_SYNC_ROOT to a folder laid out like
%APPDATA%\\Opera Software\\Opera Stable (Local State + Default\\...).
"""
import json
import os
import shutil
import subprocess
import sys
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import opera_startpage as sp  # noqa: E402  (reuses the Bookmarks/DPAPI helpers)

override = os.environ.get("OPERA_SYNC_ROOT")
if override:
    sp.ROOT = override
    sp.PROFILE = os.path.join(override, "Default")
    sp.PREFS = os.path.join(sp.PROFILE, "Preferences")
    sp.BOOKMARKS = os.path.join(sp.PROFILE, "Bookmarks")
    sp.ENCRYPTED = os.path.join(sp.PROFILE, "EncryptedBookmarks2")

CONFIG_DIR = os.path.abspath(os.path.join(HERE, "..", "config"))
F_TILES = os.path.join(CONFIG_DIR, "opera-speeddial.json")
F_MARKS = os.path.join(CONFIG_DIR, "opera-bookmarks.json")
F_PREFS = os.path.join(CONFIG_DIR, "opera-prefs.json")
STARTSEITE = os.path.abspath(os.path.join(HERE, "..", "opera-startseite")).replace("\\", "/")

# Whitelist of preference paths that are exported/imported.
PREF_PATHS = [
    ("startpage", "show_campaigns"),
    ("speeddial", "show_suggestions"),
    ("speeddial", "hide_suggestions"),
    ("search", "suggest_enabled"),
    ("dropdown", "promotedSuggestions", "enabled"),
    ("adblocker", "acceptable_ads", "enabled"),
    ("bookmark_bar", "show_on_all_tabs"),
    ("bookmark_bar", "auto_visibility"),
]


def opera_running() -> bool:
    out = subprocess.run(["tasklist", "/fi", "imagename eq opera.exe"],
                         capture_output=True, text=True).stdout
    return "opera.exe" in out.lower()


def load_bookmarks() -> dict:
    """Plain Bookmarks; the encrypted copy wins if it differs (same rule as opera_startpage)."""
    with open(sp.BOOKMARKS, encoding="utf-8") as f:
        bm = json.load(f)
    if os.path.exists(sp.ENCRYPTED):
        raw = open(sp.ENCRYPTED, "rb").read()
        if raw[:3] == b"v10":
            enc = json.loads(sp.AESGCM(sp._key()).decrypt(raw[3:15], raw[15:], None))
            if enc.get("roots") != bm.get("roots"):
                bm = enc
    return bm


def sd_folder(bm: dict) -> dict:
    """Speed Dial tile folder. Its name is the computer name, so never match by name."""
    root = bm["roots"]["custom_root"]["speedDial"]
    return root["children"][0] if root.get("children") else root


def norm(url: str) -> str:
    return url.rstrip("/").lower()


def pretty(path: str, data) -> None:
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")


# ---------------------------------------------------------------- export
def export_marks(node: dict) -> list:
    out = []
    for c in node.get("children", []):
        if c.get("type") == "folder":
            out.append({"name": c["name"], "children": export_marks(c)})
        elif c.get("type") == "url":
            out.append({"name": c["name"], "url": c["url"]})
    return out


def do_export() -> int:
    bm = load_bookmarks()
    with open(sp.PREFS, encoding="utf-8") as f:
        prefs = json.load(f)

    tiles = []
    for c in sd_folder(bm).get("children", []):
        if c.get("type") != "url" or "partner_id" in (c.get("meta_info") or {}):
            continue
        url = c["url"]
        if url.lower().startswith("file:///" + STARTSEITE.lower()):
            url = "{startseite}" + url[len("file:///" + STARTSEITE):]
        tiles.append({"name": c["name"], "url": url})
    old = {}
    if os.path.exists(F_TILES):
        old = json.load(open(F_TILES, encoding="utf-8"))
    lines = ",\n".join("    " + json.dumps(t, ensure_ascii=False) for t in tiles)
    comment = json.dumps(old.get("_comment", "Speed Dial tiles."), ensure_ascii=False)
    with open(F_TILES, "w", encoding="utf-8", newline="\n") as f:
        f.write('{\n  "_comment": ' + comment + ',\n  "tiles": [\n' + lines + "\n  ]\n}\n")

    marks = export_marks(bm["roots"]["bookmark_bar"])
    pretty(F_MARKS, {"_comment": "Bookmarks bar (name, address, folders). Written by manual/Opera-Export.cmd, "
                                 "read by manual/Opera-Sync-Import.cmd.", "bookmark_bar": marks})

    values = {}
    for path in PREF_PATHS:
        node = prefs
        for k in path:
            node = node.get(k) if isinstance(node, dict) else None
            if node is None:
                break
        if node is not None:
            values[".".join(path)] = node
    pretty(F_PREFS, {"_comment": "Whitelisted Opera settings; nothing personal.", "prefs": values})
    print(f"Export: {len(tiles)} Kacheln, {count(marks)} Lesezeichen, {len(values)} Einstellungen -> config\\")
    return 0


def count(items) -> int:
    return sum(count(i["children"]) if "children" in i else 1 for i in items)


# ---------------------------------------------------------------- import
class Ids:
    def __init__(self, bm):
        ids = []
        sp._walk_ids(bm["roots"], ids)
        self.n = max(ids) + 1

    def new(self) -> str:
        self.n += 1
        return str(self.n - 1)


def new_node(ids: Ids, **kw) -> dict:
    n = {"date_added": sp._chrome_time(), "date_last_used": "0", "guid": str(uuid.uuid4()),
         "id": ids.new()}
    n.update(kw)
    return n


def merge_marks(folder: dict, items: list, ids: Ids) -> int:
    added = 0
    kids = folder.setdefault("children", [])
    have = {norm(c.get("url", "")) for c in kids if c.get("type") == "url"}
    folders = {c["name"]: c for c in kids if c.get("type") == "folder"}
    for it in items:
        if "children" in it:
            sub = folders.get(it["name"])
            if sub is None:
                sub = new_node(ids, children=[], date_modified=sp._chrome_time(),
                               name=it["name"], type="folder")
                kids.append(sub)
                folders[it["name"]] = sub
            added += merge_marks(sub, it["children"], ids)
        elif norm(it["url"]) not in have:
            kids.append(new_node(ids, name=it["name"], type="url", url=it["url"]))
            have.add(norm(it["url"]))
            added += 1
            print(f"  + Lesezeichen: {it['name']}")
    return added


def do_import(replace: bool) -> int:
    if opera_running():
        print("Opera laeuft noch. Bitte erst schliessen (sonst ueberschreibt Opera die Aenderung).")
        return 2
    for p in (sp.PREFS, sp.BOOKMARKS):
        if not os.path.exists(p):
            print(f"Opera-Profil nicht gefunden: {p}")
            return 1

    bm = load_bookmarks()
    prefs = json.load(open(sp.PREFS, encoding="utf-8"))
    tiles = json.load(open(F_TILES, encoding="utf-8"))["tiles"]
    for t in tiles:
        t["url"] = t["url"].replace("{startseite}", "file:///" + STARTSEITE)

    ids = Ids(bm)
    print("Kacheln:")
    if replace:
        sp.update_bookmarks(bm, tiles)
    else:
        folder = sd_folder(bm)
        kids = folder.setdefault("children", [])
        have = {norm(c.get("url", "")) for c in kids if c.get("type") == "url"}
        names = {c.get("name") for c in kids if c.get("type") == "url"}
        for t in tiles:
            if norm(t["url"]) in have or t["name"] in names:
                continue  # already there (same address or same name): leave it as it is
            kids.append(new_node(ids, meta_info={"origin": "CUSTOM"}, name=t["name"],
                                 type="url", url=t["url"]))
            have.add(norm(t["url"]))
            print(f"  + {t['name']}")
    print("Lesezeichenleiste:")
    marks = json.load(open(F_MARKS, encoding="utf-8"))["bookmark_bar"]
    merge_marks(bm["roots"]["bookmark_bar"], marks, ids)
    bm.pop("checksum", None)  # Opera recomputes it

    wanted = json.load(open(F_PREFS, encoding="utf-8"))["prefs"]
    for dotted, value in wanted.items():
        if dotted.split(".") not in map(list, PREF_PATHS):
            continue
        node = prefs
        keys = dotted.split(".")
        for k in keys[:-1]:
            node = node.setdefault(k, {})
        node[keys[-1]] = value

    for p in (sp.PREFS, sp.BOOKMARKS, sp.ENCRYPTED):
        if os.path.exists(p):
            shutil.copy2(p, p + ".wincustadp.bak")
    text = json.dumps(bm, ensure_ascii=False, indent=3)
    with open(sp.BOOKMARKS, "w", encoding="utf-8") as f:
        f.write(text)
    nonce = os.urandom(12)
    with open(sp.ENCRYPTED, "wb") as f:
        f.write(b"v10" + nonce + sp.AESGCM(sp._key()).encrypt(nonce, text.encode("utf-8"), None))
    with open(sp.PREFS, "w", encoding="utf-8") as f:
        json.dump(prefs, f, ensure_ascii=False, separators=(",", ":"))
    print("Fertig. Sicherungen: *.wincustadp.bak im Opera-Profil.")
    return 0


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if mode == "export":
        sys.exit(do_export())
    if mode == "import":
        sys.exit(do_import("--replace" in sys.argv))
    print(__doc__)
    sys.exit(1)
