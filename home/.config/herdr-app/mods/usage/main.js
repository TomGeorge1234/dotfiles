// Plan quotas for Claude (claude.ai OAuth usage endpoint).
import { View, div } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { exec, readTextFile, home, theme, window, checking } from "herdr";

const POLL_MS = 5 * 60 * 1000;

// Claude Code keeps its login in the macOS Keychain; other platforms use ~/.claude/.credentials.json.
async function credentials() {
  const r = await exec("security", ["find-generic-password", "-s", "Claude Code-credentials", "-w"], { timeout: 10000 }).catch(() => null);
  if (r?.code === 0 && r.stdout.trim()) return r.stdout.trim();
  return await readTextFile(`${home()}/.claude/.credentials.json`).catch(() => null);
}

async function claude() {
  const creds = JSON.parse(await credentials() ?? "{}").claudeAiOauth;
  if (!creds?.accessToken) throw new Error("not logged in");
  if (creds.expiresAt && creds.expiresAt < Date.now()) throw new Error("token expired, open claude");
  const r = await fetch("https://api.anthropic.com/api/oauth/usage", {
    headers: { Authorization: `Bearer ${creds.accessToken}`, "anthropic-beta": "oauth-2025-04-20", "User-Agent": "claude-code" },
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const label = l => l.kind === "session" ? "5-hour" : l.kind === "weekly_all" ? "Weekly"
    : `${l.scope?.model?.display_name ?? l.scope_key ?? "Model"} wk`;
  return (await r.json()).limits.map(l => ({ label: label(l), used: l.percent_precise ?? l.percent, resets: l.resets_at }));
}

function until(iso) {
  if (!iso) return "";
  const m = Math.max(0, Math.round((Date.parse(iso) - Date.now()) / 60000));
  if (m < 60) return `${m}m`;
  if (m < 24 * 60) return `${Math.floor(m / 60)}h${String(m % 60).padStart(2, "0")}`;
  return `${Math.floor(m / 1440)}d${Math.floor((m % 1440) / 60)}h`;
}

export default class Usage extends View {
  init(_props, cx) {
    this.accounts = [{ name: "Claude", load: claude }];
    this.width = 268;
    if (checking()) return;
    this.refresh(cx);
    // A minute tick keeps the reset countdowns current; the endpoints are hit every POLL_MS.
    cx.timer.every(60000, cx => {
      if (window()?.visible === false) return;
      if (!this.loading && Date.now() - (this.at ?? 0) >= POLL_MS) this.refresh(cx);
      else cx.notify();
    });
  }

  refresh(cx) {
    this.loading = true;
    cx.notify();
    cx.spawn(async cx => {
      await Promise.all(this.accounts.map(async a => {
        try { a.rows = await a.load(); a.error = null; }
        catch (e) { a.error = String(e?.message ?? e); }
      }));
      this.at = Date.now();
      this.loading = false;
      cx.notify();
    });
  }

  color(t, used) {
    return used >= 90 ? t.blocked : used >= 70 ? t.working : t.done;
  }

  row(t, r, i) {
    return h_flex().id(`usage-row-${i}`).h(20).px(10).gap(8).items_center().text_size(11.5)
      .child(div().w(92).flex_none().truncate().text_color(t.muted).child(r.label))
      .child(div().flex_1().min_w(0).h(5).rounded(3).bg(t.raised)
        .child(div().h_full().rounded(3).bg(this.color(t, r.used)).w(`${Math.min(100, Math.max(0, r.used))}%`)))
      .child(div().w(32).flex_none().text_right().text_color(t.foreground).child(`${Math.round(r.used)}%`))
      .child(div().w(38).flex_none().text_right().text_size(10.5).text_color(t.dim).child(until(r.resets)));
  }

  render(cx) {
    const t = theme();
    const root = v_flex().id("usage-root").size_full().py(6).gap(2)
      .on_size_change((size, cx) => { this.width = size.width; cx.notify(); })
      .cursor_pointer().on_click((_e, cx) => this.loading || this.refresh(cx))
      .tooltip(this.at ? `Updated ${new Date(this.at).toLocaleTimeString()} · click to refresh` : "Loading");

    // Folded sidebar: just the worst limit per account.
    if (this.width < 120) {
      return root.items_center().justify_center().children(this.accounts.map(a => {
        const worst = Math.max(...(a.rows ?? []).map(r => r.used), 0);
        return div().text_size(10.5).text_color(a.error ? t.dim : this.color(t, worst)).child(`${a.name[0]}${Math.round(worst)}`);
      }));
    }

    const header = h_flex().h(22).px(10).items_center().justify_between().text_size(11.5).text_color(t.dim)
      .child("Usage")
      .child(div().text_size(10.5).child(this.loading ? "…" : this.at ? `${Math.round((Date.now() - this.at) / 60000)}m ago` : ""));

    let n = 0;
    return root.child(header).children(this.accounts.map(a => v_flex()
      .child(h_flex().h(18).px(10).items_center().gap(6).text_size(10.5).font_semibold().text_color(t.foreground)
        .child(a.name)
        .when(Boolean(a.error), el => el.child(div().min_w(0).truncate().font_normal().text_color(t.blocked).child(a.error))))
      .children((a.rows ?? []).map(r => this.row(t, r, n++)))));
  }
}
