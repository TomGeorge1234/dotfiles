// New agent tab: Claude Code on top, a short shell below (about a quarter of
// the height), keyboard on the agent. Opened by mod.open (cmd-shift-t, or
// "New agent tab" in the palette); it does its work and closes itself.
// Works in any space, local or on another machine: the tab and its split live
// on the shown space's machine.
import { View, div } from "gpui-kit";
import { appHome, checking, closeOverlay, exec, notify, props, readTextFile } from "herdr";

const AGENT = ["claude"];
const SHELL_SHARE = 0.25; // of the tab's height
const CHROME = 54; // px above and below the tab area in this layout (tab bar, margin)

// `herdr-app do` prints what it made ({tab, terminal}, {pane, terminal}),
// which run() doesn't return.
async function act(command, args) {
  const r = await exec("herdr-app", ["do", command, JSON.stringify(args)], { timeout: 15000 });
  let out = null;
  try { out = JSON.parse(r.stdout); } catch {}
  if (r.code !== 0 || !out || out.error) throw new Error(out?.error ?? (r.stderr.trim() || `${command} failed`));
  return out;
}

// How far to move the divider from the even split: the window's saved height
// (window.json), less the layout's chrome, times (half - the shell's share).
async function shrinkBy() {
  try {
    const bounds = JSON.parse(await readTextFile(`${appHome()}/window.json`) ?? "{}").bounds;
    const area = bounds[3] - CHROME;
    if (area > 200) return Math.round(area * (0.5 - SHELL_SHARE));
  } catch {}
  return 200;
}

export default class AgentTab extends View {
  init(_props, cx) {
    if (checking()) return;
    cx.spawn(async () => {
      try {
        const agent = await act("tab.new", { argv: AGENT });
        const shell = await act("pane.split", { direction: "down" });
        await act("pane.resize", { direction: "down", pane: shell.pane, px: await shrinkBy() });
        await act("pane.focus", { terminal: agent.terminal });
      } catch (e) {
        notify({ title: "New agent tab failed", body: String(e?.message ?? e), level: "error" });
      }
      closeOverlay(props()?.overlay);
    });
  }

  render() {
    return div();
  }
}
