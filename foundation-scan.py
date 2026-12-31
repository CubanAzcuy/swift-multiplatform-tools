#!/usr/bin/env python3
# Does anything in an app, other than the libraries that can do without it, import Foundation on this platform?
# Asks the compiler (swiftc -emit-imported-modules) for every Swift target the app's product reaches, so `#if` is
# evaluated as in the build. Prints "0" or "1 <who>". compose-common.sh calls it for Android, Linux and the web;
# `foundation-scan.py --help`.
import argparse, hashlib, json, os, subprocess, sys

FULL = {"Foundation", "FoundationNetworking", "FoundationInternationalization"}   # not FoundationEssentials
# A package with this file in its folder has its own replacement and follows COMPOSE_FOUNDATION: its imports don't count.
MARKER = "compose-foundation-fallback"

def run(command, cwd=None, env=None):
    p = subprocess.run(command, cwd=cwd, env=env, capture_output=True, text=True)
    if p.returncode:
        sys.exit("foundation-scan: " + " ".join(command[:6]) + "\n" + (p.stderr or p.stdout)[-2000:])
    return p.stdout

def parsed(text):   # SwiftPM may say something before the JSON
    return json.loads(text[text.index("{"):])

def stamp(path):
    try:
        s = os.stat(path)
        return [s.st_mtime_ns, s.st_size]
    except OSError:
        return None

def main():
    a = argparse.ArgumentParser(description="Prints 1 when the app needs Foundation anyway, else 0.")
    a.add_argument("--package", required=True, help="the app's package folder")
    a.add_argument("--product", required=True)
    a.add_argument("--platform", required=True, help="android, linux or web")
    a.add_argument("--triple", required=True)
    a.add_argument("--swiftc", required=True)
    a.add_argument("--swift", default="swift", help="the swift command, run in the package's folder")
    a.add_argument("--swiftly", help="swiftly, to run swift through, with --toolchain")
    a.add_argument("--toolchain", help="the toolchain swiftly takes, such as 6.4.4")
    a.add_argument("--sdk")
    a.add_argument("--resource-dir")
    a.add_argument("--cache", help="file that keeps the answer until a source or manifest changes")
    o = a.parse_args()
    root = os.path.realpath(o.package)

    asked = [o.platform, o.triple, o.product, o.swiftc, o.sdk or "", root, stamp(__file__),
             sorted((k, v) for k, v in os.environ.items() if k.startswith(("COMPOSE", "SWIFT_MULTIPLATFORM", "SKIA", "TILE")) and k != "COMPOSE_FOUNDATION")]
    asked = hashlib.sha256(json.dumps(asked).encode()).hexdigest()
    if o.cache and os.path.exists(o.cache):
        try:
            kept = json.load(open(o.cache))
            if kept["asked"] == asked and all(stamp(p) == s for p, s in kept["files"].items()):
                print(kept["answer"])
                return
        except (ValueError, KeyError):
            pass

    # The graph as it is without Foundation: the question is what else brings it.
    env = dict(os.environ, COMPOSE_FOUNDATION="0", COMPOSE_PLATFORM=o.platform)
    def swift(*arguments):
        if o.swiftly:
            return run([o.swiftly, "run", o.swift] + list(arguments) + ["+" + o.toolchain], cwd=root, env=env)
        return run([o.swift] + list(arguments), cwd=root, env=env)
    watched = {}
    def watch(path):
        watched[path] = stamp(path)

    packages = {}   # identity -> folder
    asked_traits = {}   # folder -> the package traits turned on for it, somewhere in the graph
    def collect(node):
        packages[node["identity"].lower()] = node["path"]
        asked_traits.setdefault(node["path"], set()).update(node.get("traits") or ["default"])
        for d in node["dependencies"]:
            collect(d)
    tree = parsed(swift("package", "show-dependencies", "--format", "json"))
    tree["path"] = root
    collect(tree)
    for name in ("Package.swift", "compose.properties"):     # not Package.resolved: asking here may rewrite it
        watch(os.path.join(root, name))

    manifests = {}
    def manifest(folder):
        if folder not in manifests:
            dump = parsed(swift("package", "--package-path", folder, "dump-package"))
            described = parsed(swift("package", "--package-path", folder, "describe", "--type", "json"))
            traits, more = set(), list(asked_traits.get(folder, {"default"}))
            enables = {t["name"]: t.get("enabledTraits", []) for t in dump.get("traits", [])}
            while more:
                t = more.pop()
                if t not in traits:
                    traits.add(t)
                    more.extend(enables.get(t, []))
            manifests[folder] = ({t["name"]: t for t in dump["targets"]}, {p["name"]: p["targets"] for p in dump["products"]},
                                 {t["name"]: t for t in described["targets"]}, traits - {"default"})
            watch(os.path.join(folder, "Package.swift"))
            watch(os.path.join(folder, MARKER))
        return manifests[folder]

    def applies(condition, traits):
        system = "wasi" if o.platform == "web" else o.platform      # SwiftPM's name for it
        names = (condition or {}).get("platformNames") or []
        wanted = (condition or {}).get("traits") or []
        return (not names or system in names) and (not wanted or bool(traits & set(wanted)))

    seen, todo = set(), []
    def product(name, package):
        folders = [packages[package.lower()]] if package and package.lower() in packages else list(packages.values())
        for folder in folders:
            products = manifest(folder)[1]
            if name in products:
                todo.extend((folder, t) for t in products[name])
                return True
        return False
    if not product(o.product, None) and o.product:
        sys.exit("foundation-scan: no product " + o.product)

    who = []
    while todo:
        folder, name = todo.pop()
        if (folder, name) in seen:
            continue
        seen.add((folder, name))
        targets, _, described, traits = manifest(folder)
        target = targets.get(name)
        if not target or target["type"] not in ("regular", "executable"):     # no macros, plugins, tests or C libraries
            continue
        for dependency in target["dependencies"]:
            kind, value = next(iter(dependency.items()))
            if not applies(value[-1] if isinstance(value[-1], dict) else None, traits):
                continue
            if kind == "product":
                product(value[0], value[1])
            elif value[0] in targets:
                todo.append((folder, value[0]))
            else:
                product(value[0], None)
        if os.path.exists(os.path.join(folder, MARKER)):
            continue
        d = described.get(name, {})
        base = os.path.join(folder, d.get("path", ""))
        files = [os.path.join(base, f) for f in d.get("sources", []) if f.endswith(".swift")]
        if not files:
            continue
        for f in files:
            watch(f)
            watch(os.path.dirname(f))     # a file added or removed changes its folder
        watch(base)
        command = [o.swiftc, "-emit-imported-modules", "-target", o.triple, "-o", "-"]
        for t in sorted(traits):     # an enabled trait is a compile condition of its package
            command += ["-D", t]
        if o.sdk:
            command += ["-sdk", o.sdk]
        if o.resource_dir:
            command += ["-resource-dir", o.resource_dir]
        for s in target.get("settings", []):
            define = s.get("kind", {}).get("define")
            if define and s.get("tool") == "swift" and applies(s.get("condition"), traits):
                command += ["-D", define["_0"].split("=")[0]]
        found = sorted(FULL & set(run(command + files).split()))
        if found:
            who.append("%s (%s) imports %s" % (name, os.path.basename(folder), ", ".join(found)))

    answer = "1 " + "; ".join(sorted(who)) if who else "0"
    if o.cache:
        os.makedirs(os.path.dirname(os.path.abspath(o.cache)), exist_ok=True)
        with open(o.cache + ".new", "w") as f:
            json.dump({"asked": asked, "answer": answer, "files": watched}, f)
        os.replace(o.cache + ".new", o.cache)
    print(answer)

main()
