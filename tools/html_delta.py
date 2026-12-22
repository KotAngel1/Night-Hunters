"""Read a Night Hunters HTML build as text and compare it with the original 0.7.
Usage: python tools/html_delta.py path/to/next.html
No browser, JavaScript execution, network or third-party packages are used.
"""
from __future__ import annotations

import argparse
from hashlib import sha256
from html.parser import HTMLParser
import json
from pathlib import Path
import re

MANIFEST = Path(__file__).with_name("baseline_07.json")
AREAS = {
    "nhe.js": "scripts/land.gd, scripts/view.gd",
    "land.js": "scripts/land.gd, assets/forest.json, assets/land/",
    "models.js": "assets/models/, scripts/scenery.gd",
    "kit.js": "assets/models/, assets/icons/, scripts/inventory.gd",
    "grotto.js": "scripts/land.gd, assets/world.json, scripts/scenery.gd",
    "hunt.js": "scripts/wildlife.gd, scripts/view.gd",
    "gear.js": "scripts/inventory.gd, assets/balance.json, assets/models/",
    "daynight.js": "scripts/wildlife.gd, shaders/, assets/balance.json",
    "sky.js": "shaders/skyline.gdshaderinc, assets/ridge.png",
    "lighting.js": "shaders/world.gdshader, scripts/scenery.gd",
    "canis.js": "scripts/view.gd, assets/models/",
    "wolves.js": "scripts/wildlife.gd, assets/balance.json",
    "survive.js": "scripts/survival.gd, scripts/inventory.gd, assets/balance.json",
    "hud.js": "scripts/interface.gd, scripts/main.gd",
    "bag.js": "scripts/inventory.gd, scripts/interface.gd",
    "acoustics.js": "scripts/sound.gd, assets/audio/",
    "gallery.js": "scripts/main.gd, scripts/interface.gd",
    "loot.js": "scripts/inventory.gd, scripts/wildlife.gd, assets/balance.json",
    "lair.js": "scripts/wildlife.gd, assets/world.json, assets/balance.json",
    "webgl.js": "scripts/view.gd, scripts/scenery.gd, shaders/",
    "game.js": "scripts/main.gd, scripts/interface.gd, project.godot",
}

class Modules(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=False)
        self.scripts = {}
        self.body = None

    def handle_starttag(self, tag, attrs):
        if tag != "script":
            return
        attrs = dict(attrs)
        if attrs.get("src"):
            raise ValueError("Найден внешний скрипт. Нужен также его исходный код.")
        if attrs.get("type","").lower() in ("", "text/javascript", "application/javascript", "module"):
            self.body = []

    def handle_data(self, data):
        if self.body is not None:
            self.body.append(data)

    def handle_endtag(self, tag):
        if tag != "script" or self.body is None:
            return
        data = "".join(self.body).strip()
        self.body = None
        name = re.match(r"//\s*([\w.-]+\.js)\b", data)
        key = name[1] if name else f"inline_{len(self.scripts)+1:02d}"
        if key in self.scripts:
            raise ValueError("Неоднозначное имя модуля " + key)
        self.scripts[key] = sha256(data.encode("utf-8")).hexdigest()

def inspect_file(path):
    raw = Path(path).read_bytes()
    source = raw.decode("utf-8-sig").replace("\r\n","\n").replace("\r","\n")
    parser = Modules()
    parser.feed(source)
    parser.close()
    if not parser.scripts or parser.body is not None:
        raise ValueError("Не найдены полные блоки script в этой сборке.")
    other = re.sub(r"<script\b[^>]*>.*?</script\s*>\s*","",source,flags=re.I|re.S)
    return dict(sha256=sha256(raw).hexdigest(), layout=sha256(other.encode()).hexdigest(),
                scripts=parser.scripts)

def report(old, new):
    a, b = old["scripts"], new["scripts"]
    if old["sha256"] == new["sha256"]:
        return ["Сборка полностью совпадает с 0.7."]
    lines = []
    for key in sorted(set(a)|set(b)):
        if a.get(key) == b.get(key):
            continue
        change = "Добавлен" if key not in a else ("Убран" if key not in b else "Изменён")
        lines.append(f'{change}  {key}  →  {AREAS.get(key, "новый модуль, нужна ручная проверка")}')
    if [k for k in a if k in b] != [k for k in b if k in a]:
        lines.append("Поменялся порядок выполнения модулей.")
    if old["layout"] != new["layout"]:
        lines.append("Есть изменения вне блоков script. Сверить разметку и стили интерфейса.")
    if not lines:
        lines.append("Содержимое распознанных модулей совпало. Отличаются байты HTML или метаданные.")
    return lines

if __name__ == "__main__":
    cli = argparse.ArgumentParser(description="Сравнить HTML Night Hunters с версией 0.7")
    cli.add_argument("html", type=Path)
    args = cli.parse_args()
    try:
        base = json.loads(MANIFEST.read_text("utf-8"))
        candidate = inspect_file(args.html)
        print(*report(base, candidate), sep="\n")
    except (OSError, ValueError) as exc:
        cli.error(str(exc))

