#!/usr/bin/env bash
#
# Build the Herdr desktop app's my-herdr layout and its my-sheet-tabs mod from
# the shipped `main` layout and `sheet-tabs` mod, so they follow every Herdr
# upgrade. Sourced by provision.sh --mac and run nightly by autoupdate.sh.
# Output is machine-local (never in the repo): a nightly rewrite of tracked
# files would dirty the tree and make autoupdate skip its pull.
#
# The only changes from stock:
#   my-sheet-tabs  label(): a tab nobody named shows "folder › agent title".
#                  sidebar.js is inlined, because a mod can't import a file
#                  outside its folder or through a symlink.
#   my-herdr       uses my-sheet-tabs instead of sheet-tabs.
#
# If upstream moves an anchor the patch needs, it stops without touching the
# current copies and exits nonzero (autoupdate logs a WARN).
#

PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
# The shipped files appear in ~/.config/herdr-app once the app has started.
if ! command -v herdr-app >/dev/null || [ ! -f "$HOME/.config/herdr-app/mods/sheet-tabs/main.js" ]; then
  echo "herdr-app not installed or never started, skipping my-herdr build"
  return 0 2>/dev/null || exit 0
fi

python3 - "$HOME/.config/herdr-app" "$(herdr-app --version | awk '{print $2}')" <<'EOF'
import json, os, re, shutil, subprocess, sys, tempfile

home, version = sys.argv[1], sys.argv[2]
ship, out = f"{home}/mods/sheet-tabs", f"{home}/mods/my-sheet-tabs"

def die(msg):
    sys.exit(f"herdr-layout: {msg}; my-herdr left as it was")

def once(text, pattern, what):
    found = re.findall(pattern, text, re.M)
    if len(found) != 1: die(f"expected one {what} in shipped sheet-tabs, found {len(found)}")
    return found[0]

# --- mod ---
js = open(f"{ship}/main.js").read()
side = open(f"{ship}/sidebar.js").read()

side_imports = re.findall(r'^import .*$', side, re.M)
if len(side_imports) != 1 or 'from "herdr"' not in side_imports[0]: die("sidebar.js imports changed")
if re.search(r'^export default', side, re.M): die("sidebar.js has a default export")
side_names = re.search(r'\{([^}]*)\}', side_imports[0]).group(1)
side_body = re.sub(r'^export ', '', side.replace(side_imports[0], '', 1), flags=re.M).strip()

herdr_import = once(js, r'^import \{[^}]*\} from "herdr";$', 'herdr import')
names = [n.strip() for n in re.search(r'\{([^}]*)\}', herdr_import).group(1).split(",")]
names += [n.strip() for n in side_names.split(",") if n.strip() not in names]
js = js.replace(herdr_import, f'import {{ {", ".join(names)} }} from "herdr";')

sidebar_import = once(js, r'^import \{[^}]*\} from "\./sidebar\.js";$', 'sidebar.js import')
js = js.replace(sidebar_import, "// Inlined from sheet-tabs/sidebar.js (a mod can't import outside its folder).\n" + side_body)

once(js, r'^function label\(tab, lead\) \{$', 'label() function')
js = js.replace("function label(tab, lead) {", "function nativeLabel(tab, lead) {")
js += '''
// my-sheet-tabs: the only change from sheet-tabs. A tab nobody named leads with
// its folder: "folder › agent title", or just the folder when the title says nothing.
function label(tab, lead) {
  const name = nativeLabel(tab, lead);
  const prog = lead?.program?.name;
  if (!lead?.cwd || (tab.named && tab.name !== prog)) return name;
  const folder = lead.cwd.replace(/\\/+$/, "").split("/").pop() || "/";
  return name === (tab.named ? tab.name : prog ?? "Terminal") ? folder : `${folder} › ${name}`;
}
'''
mod = json.dumps({"place": "none", "title": "My sheet tabs", "cloned_from": {"name": "sheet-tabs", "version": version}}) + "\n"

# --- layout ---
layout = json.load(open(f"{home}/layouts/main.json"))
hits = {"tabs": 0}
def walk(node):
    if node.get("content", {}).get("mod") == "sheet-tabs":
        node["content"]["mod"] = "my-sheet-tabs"; hits["tabs"] += 1
    for child in node.get("children", []): walk(child)
walk(layout)
if hits != {"tabs": 1}: die(f"main.json anchors changed ({hits})")
layout = {"id": layout.pop("id"), "cloned_from": {"name": "main", "version": version}, **layout}
layout_text = json.dumps(layout, indent=2, ensure_ascii=False) + "\n"

# --- check the mod before replacing anything ---
stage = tempfile.mkdtemp(prefix=".my-sheet-tabs-", dir=f"{home}/mods")
try:
    open(f"{stage}/main.js", "w").write(js)
    open(f"{stage}/mod.json", "w").write(mod)
    check = subprocess.run(["herdr-app", "check", stage], capture_output=True, text=True)
    if check.returncode: die("check failed:\n" + check.stdout + check.stderr)
finally:
    shutil.rmtree(stage)

def write(path, text):
    if os.path.islink(path): os.remove(path)  # old repo symlinks
    if os.path.exists(path) and open(path).read() == text: return
    open(path, "w").write(text)
    print(f"herdr-layout: wrote {path}")

os.makedirs(out, exist_ok=True)
write(f"{out}/main.js", js)
write(f"{out}/mod.json", mod)
write(f"{home}/layouts/my-herdr.json", layout_text)
EOF
