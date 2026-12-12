#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Replaces the bundled Vega, Vega-Lite and expression interpreter with exact npm versions and regenerates the licences.
# Policy: adopt an upstream version only after it has been public for at least two weeks.
#   Scripts/update-upstream.sh <vega> <vega-lite> <vega-interpreter>   pin new versions, update lockfile, bundle and licences
#   Scripts/update-upstream.sh --notices                                regenerate the licences from the committed lockfile
# The npm lockfile in Scripts/upstream pins every package by registry integrity; `npm ci` verifies them.
# vega.min.js bundles Vega's dependencies (d3 and others) at the versions Vega's build resolved, within the ranges
# its packages declare; the licence inventory lists the same packages at the versions of this lockfile.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM="$ROOT/Scripts/upstream"
DEST="$ROOT/Sources/VegaLite/Resources/vega"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
NPM_FLAGS=(--ignore-scripts --no-audit --no-fund)
PACKAGES=(vega vega-lite vega-interpreter)

lock_version() {
  python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["packages"]["node_modules/" + sys.argv[2]]["version"])' "$WORK/package-lock.json" "$1"
}

if [[ "${1:-}" == "--notices" ]]; then
  cp "$UPSTREAM/package.json" "$UPSTREAM/package-lock.json" "$WORK/"
else
  [[ $# -eq 3 ]] || { echo "usage: Scripts/update-upstream.sh <vega> <vega-lite> <vega-interpreter> | --notices" >&2; exit 1; }
  VERSIONS=("$@")
  for i in 0 1 2; do
    [[ "${VERSIONS[$i]}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Use exact stable versions (for example 6.4.0)" >&2; exit 1; }
    PUBLISHED="$(npm view "${PACKAGES[$i]}" time --json | python3 -I -c 'import json,sys; print(json.load(sys.stdin)[sys.argv[1]][:10])' "${VERSIONS[$i]}")"
    echo "${PACKAGES[$i]} ${VERSIONS[$i]} published $PUBLISHED"
  done
  printf '{\n  "name": "swift-vega-lite-upstream",\n  "private": true,\n  "dependencies": {\n    "vega": "%s",\n    "vega-interpreter": "%s",\n    "vega-lite": "%s"\n  }\n}\n' \
    "${VERSIONS[0]}" "${VERSIONS[2]}" "${VERSIONS[1]}" > "$WORK/package.json"
  (cd "$WORK" && npm install --package-lock-only --omit=dev "${NPM_FLAGS[@]}")
fi

for name in "${PACKAGES[@]}"; do
  version="$(lock_version "$name")"
  integrity="$(npm view "$name@$version" dist.integrity)"
  locked="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["packages"]["node_modules/" + sys.argv[2]]["integrity"])' "$WORK/package-lock.json" "$name")"
  [[ "$locked" == "$integrity" ]] || { echo "$name: lockfile integrity $locked != registry $integrity" >&2; exit 1; }
done
(cd "$WORK" && npm ci --omit=dev "${NPM_FLAGS[@]}")
MODULES="$WORK/node_modules"

# Licences of every package bundled in the three scripts, and the notices embedded in Vega's sources.
mkdir -p "$WORK/licenses"
python3 -I - "$WORK/package-lock.json" "$MODULES" "$WORK/licenses" <<'PY'
import json, pathlib, re, sys
lock = json.load(open(sys.argv[1]))["packages"]
modules, out = pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3])
# Packages that only provide command-line tools or type declarations; the browser bundles don't contain them.
NOT_BUNDLED = {"commander", "iconv-lite", "rw", "yargs", "vega-typings", "@types/estree", "@types/geojson"}
seen, queue = [], ["vega", "vega-lite", "vega-interpreter"]
while queue:
    name = queue.pop(0)
    if name in seen or name in NOT_BUNDLED:
        continue
    seen.append(name)
    manifest = json.load(open(modules / name / "package.json"))
    queue += sorted(manifest.get("dependencies", {}))
    queue += sorted(manifest.get("peerDependencies", {}))
rows = []
for name in sorted(seen):
    entry = lock[f"node_modules/{name}"]
    files = sorted(p for p in (modules / name).iterdir() if re.match(r"(?i)^licen[cs]e", p.name))
    if not files:
        sys.exit(f"{name}: no licence file")
    text = files[0].read_text(encoding="utf-8").replace("\r\n", "\n").strip()
    rows.append((name, entry["version"], entry.get("license", "see text"), text))
json.dump([r[:3] for r in rows], open(out / "inventory.json", "w"), indent=2)
with open(out / "texts.json", "w") as f:
    json.dump({r[0]: r[3] for r in rows}, f)
# Vega's minified build drops the licence comments of code it adapts (Esprima, science.js and others).
source = (modules / "vega/build/vega.js").read_text(encoding="utf-8")
blocks = []
for match in re.finditer(r"/\*[\s\S]*?\*/|(?://[^\n]*\n)+", source):
    block = match.group(0)
    if re.search(r"(?i)copyright|licen[cs]e", block) and block not in blocks:
        blocks.append(block)
(out / "embedded.txt").write_text("\n\n".join(b.strip() for b in blocks) + "\n", encoding="utf-8")
PY
python3 -I - "$WORK/licenses" > "$WORK/licenses/THIRD-PARTY.md" <<'PY'
import json, pathlib, sys
out = pathlib.Path(sys.argv[1])
rows = json.load(open(out / "inventory.json"))
texts = json.load(open(out / "texts.json"))
print("# Third-party notices for the bundled Vega and Vega-Lite\n")
print("<!-- Generated by Scripts/update-upstream.sh; do not edit. -->\n")
print("Swift-Vega-Lite bundles `vega.min.js`, `vega-lite.min.js` and `vega-interpreter.js` from npm.")
print("They contain the packages below. Vega's build resolves its dependencies within the ranges its packages")
print("declare, so a bundled patch version can differ from the version listed here; the licences are the same.")
print("Apps that distribute Swift-Vega-Lite must reproduce these notices.\n")
print("| Component | Version | Licence |\n| --- | --- | --- |")
for name, version, license in rows:
    print(f"| {name} | {version} | {license} |")
print("\n## Notices embedded in Vega's sources\n")
print("Vega adapts code from other projects and keeps their notices in its unminified build.")
print("The minified build that is bundled drops comments, so they are reproduced here.\n")
print("```text\n" + (out / "embedded.txt").read_text(encoding="utf-8").strip() + "\n```")
for name, version, _ in rows:
    print(f"\n## {name} {version}\n\n```text\n{texts[name]}\n```")
PY

if [[ "${1:-}" != "--notices" ]]; then
  mkdir -p "$WORK/vega"
  cp "$MODULES/vega/build/vega.min.js" "$MODULES/vega-lite/build/vega-lite.min.js" "$WORK/vega/"
  # The interpreter ships only as an ES module. Wrap it as a script that reads its three vega-util imports from
  # the vega global (vega re-exports vega-util) and publishes the interpreter as a global; nothing else changes.
  python3 -I - "$MODULES/vega-interpreter/build/vega-interpreter.js" "$WORK/vega/vega-interpreter.js" <<'PY'
import sys
source = open(sys.argv[1], encoding="utf-8").read()
imports = "import { ascending, isString, DisallowedObjectProperties } from 'vega-util';\n"
exports = "export { expression as expressionInterpreter };\n"
if not source.startswith(imports) or source.count(exports) != 1 or "import " in source[len(imports):].split("\n", 1)[0]:
    sys.exit("vega-interpreter.js changed shape; update the wrapper in Scripts/update-upstream.sh")
body = source[len(imports):].replace(exports, "")
wrapped = ("// Generated by Scripts/update-upstream.sh from vega-interpreter's ES module; do not edit.\n"
           "(function () {\n'use strict';\nconst { ascending, isString, DisallowedObjectProperties } = globalThis.vega;\n"
           + body + "globalThis.vegaInterpreter = { expressionInterpreter: expression };\n})();\n")
open(sys.argv[2], "w", encoding="utf-8").write(wrapped)
PY
  (cd "$WORK/vega" && python3 -I - "$WORK/package-lock.json" > "$WORK/Upstream.json" <<'PY'
import hashlib, json, os, sys
lock = json.load(open(sys.argv[1]))["packages"]
packages = {name: {"version": lock["node_modules/" + name]["version"], "npmIntegrity": lock["node_modules/" + name]["integrity"]}
            for name in ("vega", "vega-lite", "vega-interpreter")}
files = {n: hashlib.sha256(open(n, "rb").read()).hexdigest() for n in sorted(os.listdir("."))}
print(json.dumps({"packages": packages, "files": files}, indent=2))
PY
  )
  rm -rf "$DEST"
  mv "$WORK/vega" "$DEST"
  cp "$WORK/Upstream.json" "$ROOT/Upstream.json"
  mkdir -p "$UPSTREAM"
  cp "$WORK/package.json" "$WORK/package-lock.json" "$UPSTREAM/"
fi
mkdir -p "$ROOT/Licenses"
cp "$WORK/licenses/THIRD-PARTY.md" "$ROOT/Licenses/THIRD-PARTY.md"
cp "$WORK/licenses/inventory.json" "$ROOT/Licenses/inventory.json"
echo "Vega $(lock_version vega), Vega-Lite $(lock_version vega-lite), interpreter $(lock_version vega-interpreter): bundle, lockfile and licences are up to date."
echo "Now: set the versions in VegaLiteRenderer, bump ArtworkKey.currentRevision if output can change, add a CHANGELOG entry and run swift test."
