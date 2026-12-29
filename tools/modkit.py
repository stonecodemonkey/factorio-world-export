"""modkit: checks, tests and packages a Factorio mod. Python standard library only.

    python tools/modkit.py doctor               is this computer ready?
    python tools/modkit.py new NAME [--in DIR] [--title T] [--author A]
    python tools/modkit.py api NAME             look up the installed game's API
    python tools/modkit.py data WORDS           look up items, recipes, buildings... (or TYPE/NAME)
    python tools/modkit.py check                find mistakes without playing
    python tools/modkit.py test                 unit tests and game tests, in a hidden game
    python tools/modkit.py look SCENE           open the visible game on a scene
    python tools/modkit.py package [--draft]    build the release zip and run the game tests on the zip
    python tools/modkit.py install [--yes]      put the tested zip into your own game
    python tools/modkit.py uninstall [--yes]
    python tools/modkit.py approve WHAT NOTE    record what the person said (brief, spec, played, reviewed)
    python tools/modkit.py status               what has passed, and what is out of date

Hidden games run in .modkit/ inside the project, with their own settings, mods and saves.
Only install and uninstall write to the player's own mods folder.
"""
import argparse
import hashlib
import json
import os
import pathlib
import re
import secrets
import shutil
import subprocess
import sys
import time
import zipfile
from concurrent.futures import ThreadPoolExecutor

VERSION = 1
TOOLS = pathlib.Path(__file__).resolve().parent
HOME = TOOLS.parent  # the project, or the kit itself before a mod exists
WORK = HOME / ".modkit"
OFFICIAL = ["base", "elevated-rails", "quality", "recycler", "space-age"]
NEEDS = (2, 1, 24)  # the first version with --test-scenario
SYNC_OFF = "enable-blueprint-storage-cloud-sync=false"
CONFIG = """; version=14
[path]
read-data=__PATH__system-read-data__
write-data={root}

[general]

[other]
check-updates=false
enable-crash-log-uploading=false
""" + SYNC_OFF + "\n"
HARMLESS = "Cloud player-data.json unavailable"  # what a game with no Steam connection logs
APPROVALS = {"brief": "docs/brief.md", "spec": "docs/spec.md", "identity": None, "played": None, "reviewed": None}


class Stop(Exception):
    """A problem to tell the person about, in plain words."""


# ---------------------------------------------------------------- files

def read(path):
    return path.read_text(encoding="utf-8-sig")


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def lua_string(text):
    """Any text as a Lua string: everything unusual written as a decimal escape."""
    return '"' + "".join(chr(b) if 32 <= b < 127 and b not in (34, 92) else f"\\{b:03d}" for b in text.encode("utf-8")) + '"'


def digest(paths, base):
    h = hashlib.sha256()
    for p in sorted(paths):
        h.update(p.relative_to(base).as_posix().encode() + b"\0" + hashlib.sha256(p.read_bytes()).digest())
    return h.hexdigest()


def files_in(folder):
    return [p for p in sorted(folder.rglob("*")) if p.is_file() and "__pycache__" not in p.parts] if folder.is_dir() else []


# ---------------------------------------------------------------- the installed game

class Game:
    def __init__(self, path):
        self.path = path
        self.exe = path / "bin" / "x64" / "factorio.exe"
        self.data = path / "data"
        self.version = json.loads(read(self.data / "base" / "info.json"))["version"]
        self.steam = path.parent.name == "common" and (path.parent.parent / "appmanifest_427520.acf").is_file()

    @staticmethod
    def is_game(path):
        return (path / "data" / "base" / "info.json").is_file() and (path / "bin" / "x64" / "factorio.exe").is_file()

    @classmethod
    def find(cls):
        if sys.platform != "win32":
            raise Stop("This version of the kit supports Windows only. macOS and Linux haven't been tested, so it stops here.")
        chosen = os.environ.get("FACTORIO_PATH")
        candidates = [pathlib.Path(chosen)] if chosen else []
        remembered = HOME / ".modkit" / "factorio-path.txt"
        if remembered.is_file():
            candidates.append(pathlib.Path(read(remembered).strip()))
        steam = [pathlib.Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Steam"]
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
                steam.insert(0, pathlib.Path(winreg.QueryValueEx(key, "SteamPath")[0]))
        except OSError:
            pass
        for root in list(steam):
            libraries = root / "steamapps" / "libraryfolders.vdf"
            if libraries.is_file():
                steam += [pathlib.Path(m.replace("\\\\", "\\")) for m in re.findall(r'"path"\s+"([^"]+)"', read(libraries))]
        candidates += [s / "steamapps" / "common" / "Factorio" for s in steam]
        candidates.append(pathlib.Path(os.environ.get("ProgramFiles", r"C:\Program Files")) / "Factorio")
        for c in candidates:
            if cls.is_game(c):
                return cls(c.resolve())
        raise Stop("Factorio wasn't found. Run: python tools/modkit.py doctor --factorio \"C:\\path\\to\\Factorio\"\n"
                   "(the folder that holds the bin and data folders)")

    def require_version(self):
        if tuple(map(int, self.version.split("."))) < NEEDS:
            raise Stop(f"Factorio {self.version} is too old: the tests need {'.'.join(map(str, NEEDS))} or newer.")

    def user_data(self):
        """Where the player's own mods and saves are, worked out as the game does."""
        system, config = True, "__PATH__system-write-data__/config"
        cfg = self.path / "config-path.cfg"
        for line in read(cfg).splitlines() if cfg.is_file() else []:
            key, _, value = line.partition("=")
            if key.strip() == "use-system-read-write-data-directories":
                system = value.strip().lower() != "false"
            elif key.strip() == "config-path":
                config = value.strip()
        base = pathlib.Path(os.environ["APPDATA"]) / "Factorio" if system else self.path

        def expand(text):
            return pathlib.Path(text.replace("__PATH__system-write-data__", str(base))
                                .replace("__PATH__system-read-data__", str(self.data))
                                .replace("__PATH__executable__", str(self.exe.parent))).resolve()
        ini = expand(config) / "config.ini"
        found = re.search(r"^write-data=(.+)$", read(ini), re.M) if ini.is_file() else None
        return expand(found.group(1).strip()) if found else base

    def env(self):
        # Without these, a Steam copy restarts itself through Steam and loses the command line.
        return dict(os.environ, SteamAppId="427520", SteamGameId="427520") if self.steam else dict(os.environ)


def game_open():
    r = subprocess.run(["tasklist", "/FI", "IMAGENAME eq factorio.exe", "/NH"], capture_output=True, text=True)
    if r.returncode != 0:
        raise Stop("Couldn't tell whether Factorio is open, so nothing was changed.")
    return "factorio.exe" in r.stdout.lower()


# ---------------------------------------------------------------- the hidden game

def new_root(name):
    """An empty game folder of our own. Only folders we made (they hold our marker) are ever cleared."""
    root = WORK / "game" / name
    if root.exists():
        if not (root / "made-by-modkit").is_file():
            raise Stop(f"{root} exists and wasn't made by modkit. Move it away first.")
        shutil.rmtree(root)
    write(root / "made-by-modkit", "")
    write(root / "config" / "config.ini", CONFIG.format(root=root.as_posix()))
    (root / "mods").mkdir()
    return root


def helper_mod(root, name, files):
    write(root / "mods" / name / "info.json", json.dumps({
        "name": name, "version": "0.0.1", "title": name, "author": "modkit", "factorio_version": "2.1",
        "dependencies": ["base >= 2.1"]}))
    for file, text in files.items():
        write(root / "mods" / name / file, text)


def enable(root, names):
    listed = OFFICIAL + [n for n in names if n not in OFFICIAL]
    write(root / "mods" / "mod-list.json", json.dumps({"mods": [{"name": n, "enabled": n in names} for n in listed]}))


def start_hidden(game, root, args, limit):
    """Starts the hidden game and waits. Stops only the process it started."""
    config = root / "config" / "config.ini"
    if SYNC_OFF not in read(config).splitlines():
        raise Stop("Blueprint cloud sync isn't switched off for the hidden game, so it wasn't started.")
    cmd = [str(game.exe), "--config", str(config), "--mod-directory", str(root / "mods"), *args]
    with open(root / "stdout.txt", "wb") as out:
        p = subprocess.Popen(cmd, cwd=game.exe.parent, env=game.env(), stdin=subprocess.DEVNULL, stdout=out,
                             stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            p.wait(limit)
        except subprocess.TimeoutExpired:
            p.kill()
            p.wait()
            return None, ""
    log = root / "factorio-current.log"
    text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
    cloud = [x for x in text.splitlines()
             if ("cloud" in x.lower() or "Initializing Steam" in x) and not x.endswith(HARMLESS) and "Loading mod" not in x]
    if cloud:
        raise Stop("The hidden game talked to Steam, which it should never do. Stop using the kit and report this:\n" + "\n".join(cloud[:5]))
    return p.returncode, text


def log_errors(text):
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if re.search(r"\bError\b", line):
            return "\n".join(lines[i:i + 8])
    return "\n".join(lines[-5:])


def run_scenario(game, root, scenario, mods, files, limit=120, extra=()):
    """Runs one test scenario. A pass needs exit code 0 and a result file holding this run's token."""
    token = secrets.token_hex(8)
    folder = root / "scenarios" / "modkit"
    write(folder / "control.lua", read(TOOLS / "test-helper" / scenario))
    write(folder / "token.lua", f'return "{token}"\n')
    for file, text in files.items():
        write(folder / file, text)
    enable(root, mods)
    code, log = start_hidden(game, root, ["--test-scenario", "modkit", *extra], limit)
    if code is None:
        return [{"name": "finishes in time", "ok": False,
                 "detail": f"timed out: stopped after {limit} seconds. Look for a loop that never ends."}]
    result = root / "script-output" / "modkit" / "result.json"
    try:
        body = json.loads(read(result))
    except (OSError, ValueError):
        body = {}
    if body.get("token") != token:
        return [{"name": "runs to the end", "ok": False, "detail": "the game stopped before the tests reported:\n" + log_errors(log)}]
    tests = body.get("tests") or []
    if (code == 0) != all(t["ok"] for t in tests) or not tests:
        tests.append({"name": "result agrees with the game", "ok": False, "detail": f"exit code {code}, {len(tests)} tests"})
    times = root / "script-output" / "modkit" / "times.txt"
    if tests and times.is_file():
        tests[-1]["times"] = read(times).splitlines()
    return tests


# ---------------------------------------------------------------- the project

class Project:
    def __init__(self):
        path = HOME / "modkit.json"
        if not path.is_file():
            raise Stop("No mod here yet. Start one with: python tools/modkit.py new my-mod")
        self.config = json.loads(read(path))
        self.name = self.config["mod"]
        self.mod = HOME / self.name
        if not (self.mod / "info.json").is_file():
            raise Stop(f"{self.name}/info.json is missing.")
        try:
            self.info = json.loads(read(self.mod / "info.json"))
        except ValueError as e:
            raise Stop(f"{self.name}/info.json isn't valid JSON: {e}")
        self.tests = HOME / "tests"

    def fingerprint(self, game):
        """What a result was true for: the mod, its tests, the settings, the kit and the game version."""
        files = files_in(self.mod) + files_in(self.tests) + [HOME / "modkit.json"]
        return hashlib.sha256(f"{VERSION} {game.version} {digest(files, HOME)}".encode()).hexdigest()

    def lua(self, folder):
        return sorted((self.tests / folder).glob("*.lua")) if (self.tests / folder).is_dir() else []

    def other_mods(self):
        """Mods this one needs beside the official ones: their zips go in tests/mods."""
        zips = sorted((self.tests / "mods").glob("*.zip")) if (self.tests / "mods").is_dir() else []
        have = {z.stem.rsplit("_", 1)[0] for z in zips}
        for d in self.info.get("dependencies", []):
            m = re.match(r"^\s*(~\s*)?([\w -]+?)\s*(?:[<>=]=?\s*[\d.]+)?\s*$", d)
            if m and m.group(2) not in OFFICIAL and m.group(2) not in have:
                raise Stop(f"This mod needs {m.group(2)}. Put its zip in tests/mods so the tests can use it.")
        return zips, sorted(have)


def evidence():
    path = WORK / "evidence.json"
    return json.loads(read(path)) if path.is_file() else {}


def record(key, value):
    all_ = evidence()
    all_[key] = dict(value, when=time.strftime("%Y-%m-%d %H:%M"))
    write(WORK / "evidence.json", json.dumps(all_, indent=1))


def show(results, heading):
    bad = [r for r in results if not r["ok"]]
    print(f"{heading}: {len(results) - len(bad)} passed, {len(bad)} failed")
    for r in bad:
        print(f"  FAILED  {r['name']}\n          " + str(r.get("detail") or "").replace("\n", "\n          "))
    for r in results:
        for note in r.get("notes") or []:
            print(f"  note    {r['name']}: {note}")
        for t in r.get("times") or []:
            print(f"  time    {t}")
    return not bad


# ---------------------------------------------------------------- check

TOKEN = re.compile(r"--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[.*?\]\2\]|\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'|[A-Za-z_]\w*|\d[\w.]*|\.\.\.|\s+|.", re.S)


def lua_tokens(text):
    """(line, token) for a Lua file, without comments and spaces."""
    line = 1
    for m in TOKEN.finditer(text):
        t = m.group(0)
        if not t.isspace() and not t.startswith("--"):
            yield line, t
        line += t.count("\n")


def gui_reserved(game):
    api = json.loads(read(game.path / "doc-html" / "runtime-api.json"))
    c = next(c for c in api["classes"] if c["name"] == "LuaGuiElement")
    return {m["name"] for m in c["methods"] + c["attributes"]}


def check_lua(rel, text, reserved, problems):
    tokens = list(lua_tokens(text))
    blocks = []
    for i, (line, t) in enumerate(tokens):
        after = [x for _, x in tokens[i + 1:i + 3]]
        before = tokens[i - 1][1] if i else ""
        if t in ("function", "if", "do", "repeat"):
            blocks.append(t)
        elif t in ("end", "until") and blocks:
            blocks.pop()
        elif t == "require" and before not in (".", ":") and "function" in blocks and after[:1] and after[0][0] in "(\"'":
            problems.append(f"{rel}:{line}: require inside a function. Factorio refuses it in events and commands: move it to the top of the file.")
        elif t == "add" and before == "." and "{" in after:
            depth = 0
            for j in range(i + 1, len(tokens) - 2):
                x = tokens[j][1]
                depth += x in "({" and len(x) == 1
                depth -= x in ")}" and len(x) == 1
                if depth <= 0:
                    break
                top = 1 if after[0] == "{" else 2
                if depth == top and x == "name" and tokens[j + 1][1] == "=" and tokens[j + 2][1][1:-1] in reserved and tokens[j + 2][1][0] in "\"'":
                    problems.append(f"{rel}:{tokens[j][0]}: a window element can't be named {tokens[j + 2][1]}: the game uses that word itself.")


def check_info(p, problems):
    i = p.info
    where = f"{p.name}/info.json"
    for field in ("name", "version", "title", "author", "factorio_version"):
        if not i.get(field):
            problems.append(f"{where}: {field} is missing.")
    if i.get("name") != p.name:
        problems.append(f"{where}: name is {i.get('name')}, but the folder and modkit.json say {p.name}.")
    if not re.fullmatch(r"[\w-]{4,49}", str(i.get("name", "")), re.A):
        problems.append(f"{where}: the mod portal takes names of 4 to 49 letters, digits, dashes and underscores.")
    if not re.fullmatch(r"\d+\.\d+\.\d+", str(i.get("version", ""))):
        problems.append(f"{where}: version must look like 0.1.0.")
    if not re.fullmatch(r"\d+\.\d+", str(i.get("factorio_version", ""))):
        problems.append(f"{where}: factorio_version must look like 2.1.")


def check_changelog(p, problems):
    path = p.mod / "changelog.txt"
    where = f"{p.name}/changelog.txt"
    if not path.is_file():
        problems.append(f"{where} is missing.")
        return
    lines, versions, category = read(path).splitlines(), [], False
    for n, line in enumerate(lines, 1):
        if "\t" in line or line != line.rstrip():
            problems.append(f"{where}:{n}: no tabs or spaces at the end of a line.")
        if not line:
            continue
        if line.startswith("---"):
            if line != "-" * 99:
                problems.append(f"{where}:{n}: the dividing line must be exactly 99 dashes.")
            if n >= len(lines) or not lines[n].startswith("Version: "):
                problems.append(f"{where}:{n}: the line after the dashes must be the version.")
        elif line.startswith("Version: "):
            versions.append(line[9:])
            category = False
            if n < 2 or not lines[n - 2].startswith("---"):
                problems.append(f"{where}:{n}: a version needs the line of 99 dashes above it.")
        elif line.startswith("    - ") or line.startswith("      "):
            if not category:
                problems.append(f"{where}:{n}: an entry needs a category line above it, such as \"  Features:\".")
        elif re.fullmatch(r"  \S.*:", line):
            category = True
        elif not line.startswith("Date: "):
            problems.append(f"{where}:{n}: the game can't read this line.")
    if not versions or versions[0] != p.info.get("version"):
        problems.append(f"{where}: the newest entry is {versions[0] if versions else 'missing'}, but info.json says {p.info.get('version')}.")
    if len(set(versions)) != len(versions):
        problems.append(f"{where}: the same version appears twice.")


def check_locale(p, sources, problems):
    keys = {}
    for cfg in sorted((p.mod / "locale").glob("*/*.cfg")):
        section, language = "", cfg.parent.name
        for n, line in enumerate(read(cfg).splitlines(), 1):
            if not line.strip() or line.lstrip().startswith((";", "#")):
                continue
            if m := re.fullmatch(r"\s*\[(.+)\]\s*", line):
                section = m.group(1)
                continue
            key, eq, value = line.partition("=")
            where = f"{cfg.relative_to(HOME).as_posix()}:{n}"
            if not eq:
                problems.append(f"{where}: this line has no \"=\".")
                continue
            if not value.strip():
                problems.append(f"{where}: {key} is empty. The game drops it and shows \"Unknown key\".")
            full = f"{section}.{key.strip()}"
            if full in keys.setdefault(language, set()):
                problems.append(f"{where}: {full} appears twice.")
            keys[language].add(full)
    english = keys.get("en", set())
    own = {k.split(".")[0] for k in english} - {"item-name", "entity-name", "recipe-name", "fluid-name", "technology-name"}
    for rel, text in sources.items():
        tokens = list(lua_tokens(text))
        for (_, a), (line, b), (_, c) in zip(tokens, tokens[1:], tokens[2:]):
            if a == "{" and c in ",}" and b[0] in "\"'" and "." in b:
                key = b[1:-1]
                if key.split(".")[0] in own and key not in english:
                    problems.append(f"{rel}:{line}: the text {key} is missing from the English locale.")


def cmd_check(args):
    game, p = Game.find(), Project()
    game.require_version()
    problems = []
    check_info(p, problems)
    check_changelog(p, problems)
    sources = {f.relative_to(HOME).as_posix(): read(f) for f in files_in(p.mod) if f.suffix == ".lua"}
    reserved = gui_reserved(game)
    for rel, text in sources.items():
        check_lua(rel, text, reserved, problems)
    check_locale(p, sources, problems)
    mark = p.fingerprint(game)
    results = [{"name": x, "ok": False} for x in problems] or [{"name": "files", "ok": True}]
    results += run_lua(game, p, "check", [])
    ok = show(results, "check")
    record("check", {"ok": ok, "for": mark, "note": f"{len(results)} checks"})
    return ok


def run_lua(game, p, root_name, units):
    """Lua syntax of every file and, when asked, the unit tests, in one throwaway mod."""
    root = new_root(root_name)
    lua = [f for f in files_in(p.mod) + files_in(p.tests) if f.suffix == ".lua"]
    texts = ",\n".join(f"{{ name = {lua_string(f.relative_to(HOME).as_posix())}, text = {lua_string(read(f))} }}" for f in lua)
    files = {"control.lua": read(TOOLS / "test-helper" / "lua_check.lua"), "sources.lua": f"return {{\n{texts}\n}}\n",
             "unit_index.lua": "return { " + ", ".join(lua_string(f"tests/unit/{u.stem}") for u in units) + " }\n"}
    if units:
        stages = {"control.lua"} | {f"{s}{x}.lua" for s in ("data", "settings") for x in ("", "-updates", "-final-fixes")}
        for f in files_in(p.mod):
            rel = f.relative_to(p.mod).as_posix()
            if f.suffix == ".lua" and rel not in stages:
                if rel in files:
                    raise Stop(f"Please rename {rel}: the test tools use that name.")
                files[rel] = read(f)
        files.update({f"tests/unit/{u.name}": read(u) for u in units})
    helper_mod(root, "modkit-lua", files)
    return run_scenario(game, root, "lua_scenario.lua", OFFICIAL + ["modkit-lua"], {}, 60)


# ---------------------------------------------------------------- test

def index(files, prefix):
    rows = "\n".join(f'  {{ file = "{f.stem}", tests = require("{prefix}{f.stem}") }},' for f in files)
    return f"return {{\n{rows}\n}}\n"


def run_game(game, p, source, official, label, plain=False):
    """The game tests, and the inside tests, against a mod folder or a zip."""
    root = new_root(label)
    zips, others = p.other_mods()
    for z in zips:
        shutil.copy2(z, root / "mods")
    if source.is_dir():
        shutil.copytree(source, root / "mods" / p.name)
    else:
        shutil.copy2(source, root / "mods")
    mods = [*official, *others, p.name]
    if plain:
        return run_scenario(game, root, "load_scenario.lua", mods, {"target.lua": f'return "{p.name}"\n'}, 60)
    tests, inside, extra = p.lua("game"), p.lua("inside"), ()
    files = {"tests_index.lua": index(tests, "tests.")}
    files.update({f"tests/{f.name}": read(f) for f in tests})
    if inside:
        if not (p.mod / "control.lua").is_file():
            raise Stop("tests/inside needs a control.lua in the mod. Without one there is no inside: use tests/game.")
        helper = {"instrument-control.lua": read(TOOLS / "test-helper" / "inside.lua").replace("@TARGET@", p.name),
                  "inside_index.lua": index(inside, "__modkit-helper__.inside.")}
        helper.update({f"inside/{f.name}": read(f) for f in inside})
        helper_mod(root, "modkit-helper", helper)
        mods.append("modkit-helper")
        extra = ("--instrument-mod", "modkit-helper")
    return run_scenario(game, root, "scenario.lua", mods, files, p.config.get("time_limit", 120), extra)


def all_tests(game, p, source, label):
    jobs = {}
    # Unit tests may need modules a release leaves out, so they run on the source only. package accepts
    # only the exact source they passed on, and the zip's own files are proved by the game tests.
    if (units := p.lua("unit")) and source.is_dir():
        jobs["unit"] = lambda: run_lua(game, p, f"{label}-unit", units)
    if p.lua("game") or p.lua("inside"):
        for n, official in enumerate(p.config.get("official_mods") or [OFFICIAL]):
            title = "base game only" if official == ["base"] else "with " + ", ".join(m for m in official if m != "base")
            jobs[title] = lambda n=n, official=official: run_game(game, p, source, official, f"{label}-game-{n + 1}")
    else:
        raise Stop("There are no game tests yet. Add one in tests/game: a mod with no tests can't pass.")
    # Each run has its own folder, so they don't depend on each other.
    with ThreadPoolExecutor(3) as pool:
        waiting = {title: pool.submit(job) for title, job in jobs.items()}
        return {title: w.result() for title, w in waiting.items()}


def cmd_test(args):
    game, p = Game.find(), Project()
    game.require_version()
    mark = p.fingerprint(game)
    groups = all_tests(game, p, p.mod, "test")
    ok = all([show(results, title) for title, results in groups.items()])
    record("test", {"ok": ok, "for": mark, "note": f"{sum(map(len, groups.values()))} tests on Factorio {game.version}"})
    return ok


# ---------------------------------------------------------------- look

def cmd_look(args):
    game, p = Game.find(), Project()
    scene = p.tests / "scenes" / f"{args.scene}.lua"
    if not scene.is_file():
        raise Stop(f"No scene {args.scene}. There are: " + ", ".join(f.stem for f in p.lua("scenes")))
    if game_open():
        raise Stop("Factorio is open. Save and close it first, then run this again.")
    # The visible game uses the player's normal settings: a separate settings folder could replace their
    # settings in Steam Cloud. Only the mods folder is ours, and the scene travels in a helper mod.
    root = new_root("look")
    zips, others = p.other_mods()
    for z in zips:
        shutil.copy2(z, root / "mods")
    shutil.copytree(p.mod, root / "mods" / p.name)
    helper_mod(root, "modkit-look", {"scenarios/look/control.lua": read(TOOLS / "test-helper" / "look.lua"),
                                     "scenarios/look/scene.lua": read(scene)})
    enable(root, [*(p.config.get("official_mods") or [OFFICIAL])[0], *others, p.name, "modkit-look"])
    subprocess.Popen([str(game.exe), "--mod-directory", str(root / "mods"), "--load-scenario", "modkit-look/look"],
                     cwd=game.exe.parent, env=game.env())
    print("Factorio is opening on the scene. Autosave is off there. Close the game when you've seen enough.")
    return True


# ---------------------------------------------------------------- package, install

def current(p, game, key):
    e = evidence().get(key)
    if not e:
        return "not run"
    if e.get("for") != p.fingerprint(game):
        return "out of date"
    return "passed" if e["ok"] else "failed"


def build_zip(p, draft):
    leave_out, stub = set(p.config.get("leave_out", [])), set(p.config.get("stub", []))
    files = {}
    for f in files_in(p.mod):
        rel = f.relative_to(p.mod).as_posix()
        if rel not in leave_out:
            files[rel] = b"-- Left out of the release.\nreturn {}\n" if rel in stub else f.read_bytes()
    if "thumbnail.png" not in files and not draft:
        raise Stop("thumbnail.png is missing: a 144 x 144 picture shown on the mod portal. --draft builds without it.")
    for rel, data in files.items():
        for m in re.findall(r"""require\s*\(?\s*["']([^"']+)["']""", data.decode("utf-8")) if rel.endswith(".lua") else []:
            wanted = m.replace(".", "/") + ".lua"
            if wanted in leave_out:
                raise Stop(f"{rel} needs {wanted}, which is left out of the release.")
    folder = f"{p.name}_{p.info['version']}"
    out = HOME / "dist" / f"{folder}.zip"
    out.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for rel, data in files.items():
            z.writestr(f"{folder}/{rel}", data)
    return out, len(files)


def cmd_package(args):
    game, p = Game.find(), Project()
    for gate in ("check", "test"):
        state = current(p, game, gate)
        if state != "passed":
            raise Stop(f"{gate} is {state}. Run: python tools/modkit.py {gate}")
    if not args.draft and signatures() and approval(p, game, "identity") != "yes":
        raise Stop("The person hasn't said yet that these names may become public. If the project is ever published, "
                   "its Git history shows them to everyone:\n  " + "\n  ".join(signatures()) + "\n"
                   'If they agree: python tools/modkit.py approve identity "..."\n'
                   "If not, docs/kit/troubleshooting.md says how to change them. --draft builds a zip to try without this.")
    mark = p.fingerprint(game)
    out, count = build_zip(p, args.draft)
    groups = all_tests(game, p, out, "zip")
    official = (p.config.get("official_mods") or [OFFICIAL])[-1]
    groups["the zip by itself"] = run_game(game, p, out, official, "zip-plain", plain=True)
    ok = all([show(results, title) for title, results in groups.items()])
    record("package", {"ok": ok, "for": mark, "draft": args.draft, "zip": out.name,
                       "sha256": hashlib.sha256(out.read_bytes()).hexdigest(), "note": out.name + (" (draft)" if args.draft else "")})
    print(f"{'Built' if ok else 'NOT READY'}: dist/{out.name}, {count} files, {out.stat().st_size // 1024 + 1} KB")
    return ok


def cmd_install(args):
    game, p = Game.find(), Project()
    if (state := current(p, game, "package")) != "passed":
        raise Stop(f"package is {state}. Run: python tools/modkit.py package")
    made = evidence()["package"]
    source = HOME / "dist" / made["zip"]
    if not source.is_file() or hashlib.sha256(source.read_bytes()).hexdigest() != made["sha256"]:
        raise Stop("The zip in dist isn't the one that was tested. Run package again.")
    folder = game.user_data() / "mods"
    ours = evidence().get("installed", {}).get("file")
    there = [f for f in folder.iterdir() if re.fullmatch(re.escape(p.name) + r"(_\d+\.\d+\.\d+)?(\.zip)?", f.name)]
    if strangers := [f.name for f in there if f.name != ours]:
        raise Stop(f"Your mods folder already has {', '.join(strangers)}, which modkit didn't put there. Nothing was changed.")
    print(f"This copies {source.name} to {folder}" + (f" and removes {ours}" if ours and ours != source.name else "") + ".")
    print("Try it on a COPY of your save. If you remove the mod later, its items and buildings disappear from that save.")
    if not args.yes:
        print("Nothing was changed. To go ahead: python tools/modkit.py install --yes")
        return True
    if game_open():
        raise Stop("Factorio is open. Save and close it first, then run this again.")
    shutil.copy2(source, folder / source.name)
    record("installed", {"ok": True, "file": source.name})
    for f in there:
        if f.name != source.name:
            f.unlink()
    print("Installed. Start Factorio to play with it.")
    return True


def cmd_uninstall(args):
    game = Game.find()
    ours = evidence().get("installed", {}).get("file")
    target = game.user_data() / "mods" / ours if ours else None
    if not target or not target.is_file():
        raise Stop("modkit has nothing installed in your game.")
    print(f"This removes {target}. Its items and buildings disappear from saves that used it.")
    if not args.yes:
        print("Nothing was changed. To go ahead: python tools/modkit.py uninstall --yes")
        return True
    if game_open():
        raise Stop("Factorio is open. Save and close it first, then run this again.")
    target.unlink()
    record("installed", {"ok": True, "file": None})
    print("Removed.")
    return True


# ---------------------------------------------------------------- status

def signatures():
    """Every name and address this project's commits show, and the one the next commit would."""
    def git(*args):
        r = subprocess.run(["git", *args], cwd=HOME, capture_output=True, text=True, encoding="utf-8", errors="replace")
        return r.stdout.strip() if r.returncode == 0 else ""
    if not (HOME / ".git").exists() or not shutil.which("git"):
        return []
    name, email = git("config", "--get", "user.name"), git("config", "--get", "user.email")
    found = set(git("log", "--all", "--format=%an <%ae>%n%cn <%ce>").splitlines())
    return sorted(found | ({f"{name} <{email}>"} if name or email else set()))


def approval_mark(what, p, game):
    """What the person said yes to. Any change to it needs their word again."""
    if what == "identity":
        return hashlib.sha256("\n".join(signatures()).encode()).hexdigest()
    if not (doc := APPROVALS[what]):
        return p.fingerprint(game)
    text = read(HOME / doc)
    if what == "spec":  # the game's answers and the progress are records, not part of the design
        text = re.sub(r"^## [\d. ]*(Unknowns|Progress)\b.*?(?=^## |\Z)", "", text, flags=re.M | re.S)
    return hashlib.sha256(text.encode()).hexdigest()


def approval(p, game, what):
    e = evidence().get("approved " + what)
    return "not yet" if not e else "yes" if e["for"] == approval_mark(what, p, game) else "changed since"


def cmd_approve(args):
    game, p = Game.find(), Project()
    record("approved " + args.what, {"ok": True, "for": approval_mark(args.what, p, game), "note": " ".join(args.note)})
    print(f"Recorded as the person's own words: {args.what}: {' '.join(args.note)}")
    return True


def cmd_status(args):
    game, p = Game.find(), Project()
    seen = evidence()
    print(f"{p.name} {p.info.get('version')}, Factorio {game.version}\n\nTested by the tools")
    for gate in ("check", "test", "package"):
        e = seen.get(gate, {})
        print(f"  {gate:<9} {current(p, game, gate):<12} {e.get('when', '')}  {e.get('note', '')}")
    print("\nSaid by the person")
    for what in APPROVALS:
        e = seen.get("approved " + what)
        print(f"  {what:<9} {approval(p, game, what):<12} {e['when'] if e else ''}  {e['note'] if e else ''}")
    if approval(p, game, "identity") != "yes" and (names := signatures()):
        print("\nIf the project is ever published, its Git history shows: " + ", ".join(names))
    return True


# ---------------------------------------------------------------- doctor, new

def cmd_doctor(args):
    ok = True
    if sys.version_info < (3, 9):
        print(f"PROBLEM  Python {sys.version.split()[0]} is too old. Install Python 3.9 or newer from python.org.")
        ok = False
    else:
        print(f"ok       Python {sys.version.split()[0]}")
    if args.factorio:
        chosen = pathlib.Path(args.factorio)
        if not Game.is_game(chosen):
            raise Stop(f"{chosen} doesn't hold Factorio (no bin\\x64\\factorio.exe and data\\base).")
        write(WORK / "factorio-path.txt", str(chosen))
    try:
        game = Game.find()
        print(f"ok       Factorio {game.version} at {game.path}")
        game.require_version()
        if not (game.path / "doc-html" / "runtime-api.json").is_file():
            print("PROBLEM  This Factorio has no doc-html folder, so api and check won't work.")
            ok = False
    except Stop as e:
        print(f"PROBLEM  {e}")
        ok = False
    if not shutil.which("git"):
        print("PROBLEM  Git isn't installed. Get it from git-scm.com, then open a new terminal.")
        return False
    for key in ("user.name", "user.email"):
        value = subprocess.run(["git", "config", "--get", key], capture_output=True, text=True, cwd=HOME).stdout.strip()
        if not value:
            print(f"PROBLEM  Git has no {key}. Set it with: git config --global {key} \"...\"")
            ok = False
        elif key == "user.email" and not value.endswith("noreply.github.com"):
            print("note     Your Git email becomes public if you publish. GitHub gives you a no-reply address: Settings, Emails.")
        else:
            print(f"ok       Git {key} is set")
    print("Ready." if ok else "Fix the problems above, then run doctor again.")
    return ok


def cmd_new(args):
    name = args.name
    if not re.fullmatch(r"[a-z][a-z0-9-]{3,48}", name):
        raise Stop("Use 4 to 49 small letters, digits and dashes, starting with a letter: for example steel-chest-labels.")
    template = HOME / "template"
    if not template.is_dir():
        raise Stop("Run this in the kit folder, not inside a mod.")
    target = (pathlib.Path(args.in_).resolve() if args.in_ else HOME.parent) / name
    if target.exists():
        raise Stop(f"{target} already exists. Nothing was changed.")
    words = {"@NAME@": name, "@TITLE@": args.title or name.replace("-", " ").capitalize(), "@AUTHOR@": args.author or "your name"}
    for f in files_in(template):
        rel = f.relative_to(template).as_posix()
        rel = ".gitignore" if rel == "gitignore" else re.sub(r"^mod/", name + "/", rel)
        text = read(f)
        for old, new in words.items():
            text = text.replace(old, json.dumps(new)[1:-1] if f.suffix == ".json" else new)
        write(target / rel, text)
    for item in ("tools", "docs", ".claude", ".github", ".agents", "AGENTS.md", "CLAUDE.md"):
        source = HOME / item
        if source.is_dir():
            shutil.copytree(source, target / ("docs/kit" if item == "docs" else item), dirs_exist_ok=True,
                            ignore=shutil.ignore_patterns("__pycache__"))
        elif source.is_file():
            shutil.copy2(source, target / item)
    if (HOME / "LICENSE").is_file():  # the kit's own; the author picks the mod's
        shutil.copy2(HOME / "LICENSE", target / "tools" / "LICENSE")
    if (WORK / "factorio-path.txt").is_file():
        write(target / ".modkit" / "factorio-path.txt", read(WORK / "factorio-path.txt"))
    git = shutil.which("git") and subprocess.run(["git", "init", "-q", "-b", "main"], cwd=target).returncode == 0
    print(f"Made {target}{'' if git else ' (without Git: run doctor)'}\nOpen that folder in your assistant and say what you want, for example:\n  I want a mod that ... Use the mod-idea skill.")
    return True


# ---------------------------------------------------------------- api, data

def type_text(t):
    if not isinstance(t, dict):
        return str(t)
    kind = t.get("complex_type")
    if kind == "union":
        return " or ".join(type_text(o) for o in t["options"])
    if kind == "array":
        return f"array of {type_text(t['value'])}"
    if kind in ("dictionary", "LuaCustomTable"):
        return f"table of {type_text(t['key'])} to {type_text(t['value'])}"
    if kind == "literal":
        return json.dumps(t["value"])
    if kind == "type":
        return type_text(t["value"])
    return kind or "?"


def member_text(m):
    head = m["name"]
    if "parameters" in m and "return_values" in m:
        head += "(" + ", ".join(x["name"] + ("?" if x.get("optional") else "") for x in sorted(m["parameters"], key=lambda x: x["order"])) + ")"
        if m["return_values"]:
            head += " -> " + ", ".join(type_text(r["type"]) for r in m["return_values"])
    elif "read_type" in m or "write_type" in m:
        access = "read/write" if m.get("read_type") and m.get("write_type") else "read" if m.get("read_type") else "write"
        head += f": {type_text(m.get('read_type') or m.get('write_type'))} [{access}]"
    elif "type" in m:
        head += f": {type_text(m['type'])}"
    return head + (" (optional)" if m.get("optional") else "")


def api_entries(game):
    docs = game.path / "doc-html"
    runtime, proto = (json.loads(read(docs / f"{s}-api.json")) for s in ("runtime", "prototype"))
    for c in runtime["classes"]:
        yield c["name"], "class", c, c["methods"] + c["attributes"]
    for e in runtime["events"]:
        yield e["name"], "event", e, e["data"]
    for c in runtime["concepts"]:
        yield c["name"], "concept", c, (c["type"] or {}).get("parameters", []) if isinstance(c["type"], dict) else []
    for d in runtime["defines"]:
        yield "defines." + d["name"], "define", d, d.get("values", [])
    for c in proto["prototypes"]:
        yield c["name"], "prototype " + (c.get("typename") or ""), c, c["properties"]
    for c in proto["types"]:
        yield c["name"], "prototype type", c, c.get("properties") or []


def cmd_api(args):
    game = Game.find()
    wanted = args.name.lower()
    entries = list(api_entries(game))
    byname = {name: (kind, e, members) for name, kind, e, members in entries}
    for name, kind, e, members in entries:
        if name.lower() == wanted:
            print(f"{name} ({kind.strip()}), Factorio {game.version}\n{e['description']}\n")
            while True:
                for m in sorted(members, key=lambda m: m["name"]):
                    print("  " + member_text(m))
                parent = e.get("parent")
                if not parent or parent not in byname:
                    return True
                print(f"  -- from {parent}:")
                _, e, members = byname[parent]
    hits = [(f"{name}.{m['name']}", name, m) for name, _, _, members in entries for m in members
            if wanted in f"{name}.{m['name']}".lower()]
    exact = [h for h in hits if h[0].lower() == wanted] or (hits if len(hits) == 1 else [])
    owner, _, member = wanted.rpartition(".")
    above = next((e.get("parent") for name, _, e, _ in entries if name.lower() == owner), None)
    while not exact and above in byname:  # a class also has everything its parents have
        _, e, members = byname[above]
        exact = [("", above, m) for m in members if m["name"].lower() == member]
        above = e.get("parent")
    for full, name, m in exact:
        print(f"{name}.{member_text(m)}, Factorio {game.version}\n{m.get('description', '')}")
        for x in sorted(m.get("parameters", []), key=lambda x: x["order"]):
            print(f"  {member_text(x)}  {x.get('description', '')}")
    if exact:
        return True
    names = [f"{name} ({kind.strip()})" for name, kind, _, _ in entries if wanted in name.lower()] + [h[0] for h in hits]
    if not names:
        raise Stop(f"Nothing called {args.name} in Factorio {game.version}'s API. Don't use it.")
    print("\n".join(names[:40]) + (f"\n... and {len(names) - 40} more" if len(names) > 40 else ""))
    return True


def dump(game):
    path = WORK / f"data-{game.version}.json"
    if not path.is_file():
        print("Reading the game's data once (a few seconds)...", file=sys.stderr)
        root = new_root("data")
        enable(root, [m for m in OFFICIAL if (game.data / m).is_dir()])
        code, log = start_hidden(game, root, ["--dump-data"], 180)
        made = root / "script-output" / "data-raw-dump.json"
        if code != 0 or not made.is_file():
            raise Stop("The game couldn't write its data:\n" + log_errors(log))
        shutil.copy2(made, path)
    return json.loads(read(path))


def cmd_data(args):
    game = Game.find()
    raw = dump(game)
    words = " ".join(args.words)
    kind, _, name = words.partition("/")
    if name and name in raw.get(kind, {}):
        print(json.dumps(raw[kind][name], indent=1, ensure_ascii=False))
        return True
    english = {}
    for mod in ["core", *OFFICIAL]:
        for cfg in sorted((game.data / mod / "locale" / "en").glob("*.cfg")):
            section = ""
            for line in read(cfg).splitlines():
                if line.startswith("["):
                    section = line.strip("[] ")
                elif "=" in line and section.endswith("-name"):
                    key, _, value = line.partition("=")
                    english.setdefault(key.strip(), value.strip())
    parts, hits = words.lower().split(), []
    for kind, all_ in raw.items():
        for name in all_:
            title = english.get(name, "")
            if all(w in name.lower() or w in title.lower() for w in parts):
                hits.append((len(name), f"{kind}/{name}" + (f"  ({title})" if title else "")))
    if not hits:
        raise Stop(f"Nothing matches {words}. Try fewer words, or the English name.")
    print("\n".join(h for _, h in sorted(hits)[:40]) + (f"\n... and {len(hits) - 40} more" if len(hits) > 40 else ""))
    return True


# ---------------------------------------------------------------- command line

def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(prog="modkit", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="command", required=True, metavar="COMMAND")

    def command(name, fn):
        s = sub.add_parser(name)
        s.set_defaults(fn=fn)
        return s
    command("doctor", cmd_doctor).add_argument("--factorio")
    s = command("new", cmd_new)
    s.add_argument("name")
    s.add_argument("--in", dest="in_")
    s.add_argument("--title")
    s.add_argument("--author")
    command("api", cmd_api).add_argument("name")
    command("data", cmd_data).add_argument("words", nargs="+")
    command("check", cmd_check)
    command("test", cmd_test)
    command("look", cmd_look).add_argument("scene")
    command("package", cmd_package).add_argument("--draft", action="store_true")
    command("install", cmd_install).add_argument("--yes", action="store_true")
    command("uninstall", cmd_uninstall).add_argument("--yes", action="store_true")
    s = command("approve", cmd_approve)
    s.add_argument("what", choices=list(APPROVALS))
    s.add_argument("note", nargs="+")
    command("status", cmd_status)
    args = ap.parse_args()
    try:
        return 0 if args.fn(args) else 1
    except Stop as e:
        print(e, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
