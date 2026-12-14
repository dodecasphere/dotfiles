// Opened as an overlay (palette "Equalize panes", or mod.open:equalize):
// sets every split weight in the focused tab to 1, then closes itself.
// Edits herdr-core's undocumented "herdr-app" layout doc; may break on app updates.

import { View, div } from "gpui-kit";
import { exec, focused, props, closeOverlay, notify, checking } from "herdr";

const q = (s) => "'" + s.replace(/'/g, "'\\''") + "'";

// Remote cores install hc in ~/.local/bin, which a non-login sh lacks on PATH.
async function rpc(method, params, on) {
  const req = JSON.stringify({ jsonrpc: "2.0", id: 1, method, params });
  const r = await exec("sh", ["-c", `PATH="$HOME/.local/bin:$PATH"; printf '%s\\n' ${q(req)} | hc connect`], { on });
  const reply = JSON.parse(r.stdout.split("\n")[0] || "{}");
  if (r.code !== 0 || reply.error || !reply.result) throw new Error(`${method}: ${JSON.stringify(reply.error) || r.stderr || "no reply"}`);
  return reply.result;
}

function equalize(node) {
  for (const c of node.children ?? []) {
    c.size = { weight: 1.0 };
    equalize(c);
  }
}

async function run() {
  const f = focused();
  if (!f) throw new Error("no focused tab");
  // Remote tabs are "<machine>/<tab id>"; their layout lives in that machine's core.
  const i = f.tab.indexOf("/");
  const on = i < 0 ? null : f.tab.slice(0, i);
  const tabId = i < 0 ? f.tab : f.tab.slice(i + 1);
  const doc = await rpc("doc.get", { name: "herdr-app" }, on);
  const tab = doc.value.spaces.flatMap((s) => s.tabs).find((t) => t.id === tabId);
  if (!tab) throw new Error(`tab ${tabId} not in layout doc`);
  equalize(tab.root);
  await rpc("doc.set", { name: "herdr-app", value: doc.value, version: doc.version }, on);
}

export default class Equalize extends View {
  init() {
    if (checking()) return;
    run()
      .catch((e) => notify({ title: "Equalize panes failed", body: String(e.message ?? e), level: "error" }))
      .finally(() => closeOverlay(props().overlay));
  }
  render() {
    return div();
  }
}
