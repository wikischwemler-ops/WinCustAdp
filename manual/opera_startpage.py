"""Clean Opera start page: no ads, only your own tiles.

- removes promoted (partner) Speed Dial tiles such as Booking, Temu, TUI,
  OTTO, AliExpress and keeps them from coming back
- turns off the campaign banner ("Holiday Shopping"), Speed Dial
  suggestions, "Continue shopping" deals and Opera's "acceptable ads"
- adds the tiles from config/opera-speeddial.json (order as listed); tiles
  you added yourself stay, after them

Opera keeps its bookmarks twice: "Bookmarks" (plain) and
"EncryptedBookmarks2" (AES-GCM, key from "Local State", protected by
Windows for the current user). Both are written with the same content.
Backups: *.wincustadp.bak next to each file.

Run only while Opera is closed. Called by Opera-Startseite.cmd.
"""
import base64
import ctypes
import ctypes.wintypes as wt
import json
import os
import shutil
import sys
import time
import uuid
from urllib.parse import urlsplit

try:
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
except ImportError:
    print("Python-Paket 'cryptography' fehlt: py -m pip install --user cryptography")
    sys.exit(1)

ROOT = os.path.join(os.environ["APPDATA"], "Opera Software", "Opera Stable")
PROFILE = os.path.join(ROOT, "Default")
PREFS = os.path.join(PROFILE, "Preferences")
BOOKMARKS = os.path.join(PROFILE, "Bookmarks")
ENCRYPTED = os.path.join(PROFILE, "EncryptedBookmarks2")
CONFIG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                      "config", "opera-speeddial.json")

PREF_SETTINGS = {
    ("startpage", "show_campaigns"): False,
    ("browser", "promotions_enabled"): False,
    # Banner campaigns ("Holiday Shopping") come from Opera's campaign
    # server; pointing it at a closed local port means none can load.
    ("startpage", "campaigns", "custom_server"): "http://127.0.0.1:9/",
    ("speeddial", "show_suggestions"): False,
    ("speeddial", "hide_suggestions"): True,
    ("continue_on_mixed", "special_deals_enabled"): False,
    ("continue_on_mixed", "visibility_state"):
        '{"state":"hidden","timestamp":null,"actionTimestamp":0}',
    ("continue_shopping", "amazon_visibility_state"):
        '{"state":"hidden","timestamp":null,"actionTimestamp":0}',
    ("adblocker", "acceptable_ads", "enabled"): False,
    # Address bar: no Google search suggestions while typing ("SUGGESTIONS"),
    # no promoted/sponsored entries.
    ("search", "suggest_enabled"): False,
    ("dropdown", "promotedSuggestions", "enabled"): False,
}


class _Blob(ctypes.Structure):
    _fields_ = [("cb", wt.DWORD), ("pb", ctypes.POINTER(ctypes.c_char))]


def _unprotect(data: bytes) -> bytes:
    src = _Blob(len(data), ctypes.create_string_buffer(data, len(data)))
    out = _Blob()
    if not ctypes.windll.crypt32.CryptUnprotectData(
            ctypes.byref(src), None, None, None, None, 0, ctypes.byref(out)):
        raise OSError("CryptUnprotectData fehlgeschlagen")
    try:
        return ctypes.string_at(out.pb, out.cb)
    finally:
        ctypes.windll.kernel32.LocalFree(out.pb)


def _key() -> bytes:
    with open(os.path.join(ROOT, "Local State"), encoding="utf-8") as f:
        enc = base64.b64decode(json.load(f)["os_crypt"]["encrypted_key"])
    if enc[:5] != b"DPAPI":
        raise ValueError("unbekanntes Schlüsselformat in Local State")
    return _unprotect(enc[5:])


def _chrome_time() -> str:
    # Microseconds since 1601-01-01.
    return str(int((time.time() + 11644473600) * 1_000_000))


def _host(url: str) -> str:
    h = (urlsplit(url).hostname or "").lower()
    return h[4:] if h.startswith("www.") else h


def _walk_ids(node, ids):
    if isinstance(node, list):
        for item in node:
            _walk_ids(item, ids)
    elif isinstance(node, dict):
        if str(node.get("id", "")).isdigit():
            ids.append(int(node["id"]))
        for key, value in node.items():
            if key != "meta_info":
                _walk_ids(value, ids)


def update_bookmarks(bm: dict, tiles: list) -> list:
    """Return the removed partner tiles."""
    sd_root = bm["roots"]["custom_root"]["speedDial"]
    folder = sd_root["children"][0] if sd_root.get("children") else sd_root
    ids = []
    _walk_ids(bm["roots"], ids)
    next_id = max(ids) + 1

    removed, kept = [], []
    for c in folder.get("children", []):
        if "partner_id" in (c.get("meta_info") or {}):
            removed.append(c)
        else:
            kept.append(c)

    by_url = {c.get("url", "").rstrip("/"): c for c in kept}
    by_name = {c.get("name"): c for c in kept if c.get("type") == "url"}
    ordered = []
    for t in tiles:
        c = by_url.pop(t["url"].rstrip("/"), None)
        if c is None and t["name"] in by_name:
            # Same tile, new address: update it instead of adding a second one.
            c = by_name[t["name"]]
            by_url.pop(c.get("url", "").rstrip("/"), None)
            print(f"  ~ {t['name']}: {c.get('url')} -> {t['url']}")
            c["url"] = t["url"]
            for key in ("imageData", "imageDataType", "imageID", "imageType",
                        "original_image_id_for_custom_sd", "favicon_url"):
                (c.get("meta_info") or {}).pop(key, None)
        if c is None:
            c = {"date_added": _chrome_time(), "date_last_used": "0",
                 "guid": str(uuid.uuid4()), "id": str(next_id),
                 "meta_info": {"origin": "CUSTOM"}, "type": "url",
                 "url": t["url"]}
            next_id += 1
            print(f"  + {t['name']}")
        c["name"] = t["name"]
        ordered.append(c)
    rest = [c for c in kept if c.get("url", "").rstrip("/") in by_url
            or c.get("type") != "url"]
    folder["children"] = ordered + rest
    # Opera re-adds partner tiles on every start unless they sit in its Bin
    # (that is what removing a tile by hand does), so move them there.
    trash = bm["roots"]["custom_root"].get("trash")
    if trash is not None:
        in_bin = {(t.get("meta_info") or {}).get("partner_id")
                  for t in trash.get("children", [])}
        for c in removed:
            if c["meta_info"]["partner_id"] not in in_bin:
                trash.setdefault("children", []).append(c)
    for c in removed:
        print(f"  - {c['name']} (Werbung, in den Papierkorb)")
    bm.pop("checksum", None)  # Opera recomputes it
    return removed


def update_prefs(prefs: dict, removed: list) -> None:
    for path, value in PREF_SETTINGS.items():
        node = prefs
        for key in path[:-1]:
            node = node.setdefault(key, {})
        node[path[-1]] = value
    sd = prefs.setdefault("speeddial", {})
    gone = sd.setdefault("suggestions", {}).setdefault("removedFromSD", {})
    rem = sd["suggestions"].setdefault("removed", [])
    black = sd.setdefault("partners", {}).setdefault("blacklist", [])
    for c in removed:
        host = _host(c["url"])
        gone[host] = time.time()
        if host not in rem:
            rem.append(host)
        pid = c["meta_info"]["partner_id"]
        if pid not in black:
            black.append(pid)


def main() -> int:
    for p in (PREFS, BOOKMARKS):
        if not os.path.exists(p):
            print(f"Opera-Profil nicht gefunden: {p}")
            return 1
    with open(CONFIG, encoding="utf-8") as f:
        tiles = json.load(f)["tiles"]
    startseite = "file:///" + os.path.abspath(os.path.join(
        os.path.dirname(CONFIG), "..", "opera-startseite")).replace("\\", "/")
    for t in tiles:
        t["url"] = t["url"].replace("{startseite}", startseite)
    with open(BOOKMARKS, encoding="utf-8") as f:
        bm = json.load(f)
    with open(PREFS, encoding="utf-8") as f:
        prefs = json.load(f)

    key = _key()
    if os.path.exists(ENCRYPTED):
        raw = open(ENCRYPTED, "rb").read()
        if raw[:3] != b"v10":
            print("EncryptedBookmarks2 hat ein unbekanntes Format, Abbruch.")
            return 1
        enc = json.loads(AESGCM(key).decrypt(raw[3:15], raw[15:], None))
        if enc.get("roots") != bm.get("roots"):
            print("Hinweis: verschlüsselte Lesezeichen weichen ab, "
                  "nehme die verschlüsselte Fassung.")
            bm = enc

    print("Kacheln:")
    removed = update_bookmarks(bm, tiles)
    update_prefs(prefs, removed)

    for p in (PREFS, BOOKMARKS, ENCRYPTED):
        if os.path.exists(p):
            shutil.copy2(p, p + ".wincustadp.bak")
    text = json.dumps(bm, ensure_ascii=False, indent=3)
    with open(BOOKMARKS, "w", encoding="utf-8") as f:
        f.write(text)
    nonce = os.urandom(12)
    with open(ENCRYPTED, "wb") as f:
        f.write(b"v10" + nonce + AESGCM(key).encrypt(
            nonce, text.encode("utf-8"), None))
    with open(PREFS, "w", encoding="utf-8") as f:
        json.dump(prefs, f, ensure_ascii=False, separators=(",", ":"))
    print("Werbebanner, Vorschläge, Shopping-Deals und 'akzeptable Werbung' aus.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
