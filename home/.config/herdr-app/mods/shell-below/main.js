// New shell, like VS Code's ctrl-shift-`, and it takes the keyboard:
// - focus on a shell in an agent's tab: a shell beside it (split right);
// - else, in a tab with an agent: a shell under the agent (the focused one,
//   else the tab's first);
// - a tab with no agent: a new shell tab.
// Opened by mod.open (ctrl-shift-`, or "New shell" in the palette); it does
// its work and closes itself.
import { View, div } from "gpui-kit";
import { checking, closeOverlay, exec, focused, notify, panes, props } from "herdr";

// `herdr-app do` prints what it made ({pane, terminal}), which run() doesn't return.
async function act(command, args) {
  const r = await exec("herdr-app", ["do", command, JSON.stringify(args)], { timeout: 15000 });
  let out = null;
  try { out = JSON.parse(r.stdout); } catch {}
  if (r.code !== 0 || !out || out.error) throw new Error(out?.error ?? (r.stderr.trim() || `${command} failed`));
  return out;
}

export default class ShellBelow extends View {
  init(_props, cx) {
    if (checking()) return;
    cx.spawn(async () => {
      try {
        const tab = focused()?.tab;
        const inTab = panes().filter((p) => p.tab === tab && p.terminal);
        const here = inTab.find((p) => p.focused);
        const agent = here?.program?.agent ? here : inTab.find((p) => p.program?.agent);
        let shell = null;
        if (!agent) await act("tab.new", {});
        else if (here && !here.program?.agent) shell = await act("pane.split", { direction: "right", pane: here.pane });
        else shell = await act("pane.split", { direction: "down", pane: agent.pane });
        if (shell) await act("pane.focus", { terminal: shell.terminal });
      } catch (e) {
        notify({ title: "New shell failed", body: String(e?.message ?? e), level: "error" });
      }
      closeOverlay(props()?.overlay);
    });
  }

  render() {
    return div();
  }
}
