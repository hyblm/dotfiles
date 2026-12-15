import { basename } from "node:path";
import { CustomEditor, getAgentDir, type ExtensionAPI, type ExtensionContext } from "@earendil-works/pi-coding-agent";
import { visibleWidth } from "@earendil-works/pi-tui";

type Window = { limit_window_seconds: number; used_percent: number; reset_at: number };
type Limit = { label: string; remaining: number; reset: Date };

async function readLimits(ctx: ExtensionContext, signal: AbortSignal): Promise<Limit[]> {
  const token = await ctx.modelRegistry.getApiKeyForProvider("openai-codex");
  if (!token) throw new Error("Not signed in");
  const response = await fetch("https://chatgpt.com/backend-api/wham/usage", {
    headers: { Authorization: `Bearer ${token}` },
    redirect: "error",
    signal,
  });
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const { rate_limit } = await response.json() as {
    rate_limit?: { primary_window?: Window; secondary_window?: Window };
  };
  const limits: Limit[] = [];
  for (const window of [rate_limit?.primary_window, rate_limit?.secondary_window]) {
    if (!window || !Number.isFinite(window.used_percent) || !Number.isFinite(window.reset_at)) continue;
    const hours = window.limit_window_seconds / 3600;
    if (!(hours > 0)) continue;
    limits.push({
      label: hours % 24 === 0 ? `${hours / 24}d` : `${hours}h`,
      remaining: Math.max(0, Math.round(100 - window.used_percent)),
      reset: new Date(window.reset_at * 1000),
    });
  }
  return limits;
}

export default function (pi: ExtensionAPI) {
  const profile = basename(getAgentDir());
  if (profile !== "work" && profile !== "agent") return;
  const work = profile === "work";
  const label = work ? "■ THERMO" : "● PERSONAL";
  const prefixWidth = visibleWidth(label) + 4;
  let limits: Limit[] = [];
  let pending: Promise<void> | undefined;
  let timer: ReturnType<typeof setInterval> | undefined;
  let redraw: (() => void) | undefined;
  const shutdown = new AbortController();

  function refresh(ctx: ExtensionContext) {
    return pending ??= readLimits(ctx, AbortSignal.any([shutdown.signal, AbortSignal.timeout(10000)]))
      .then(result => { limits = result; })
      .catch(() => { limits = []; })
      .finally(() => { pending = undefined; redraw?.(); });
  }

  if (!work) {
    pi.registerCommand("usage", {
      description: "Refresh personal Codex limits and show local reset times",
      handler: async (_args, ctx) => {
        await refresh(ctx);
        if (!limits.length) {
          ctx.ui.notify("Codex usage unavailable. Check /login or try again later.", "warning");
          return;
        }
        const details = limits.map(({ label, remaining, reset }) =>
          `${label}: ${remaining}% remaining · resets ${reset.toLocaleString(undefined, { dateStyle: "medium", timeStyle: "short" })}`);
        ctx.ui.notify(["Personal Codex usage (local time)", ...details].join("\n"), "info");
      },
    });
    pi.on("session_shutdown", () => {
      clearInterval(timer);
      redraw = undefined;
      shutdown.abort();
    });
  }

  pi.on("session_start", (_event, ctx) => {
    if (!ctx.hasUI) return;
    class ProfileEditor extends CustomEditor {
      protected override renderTopBorder(width: number, hiddenLineCount: number) {
        if (width < prefixWidth + 3) return super.renderTopBorder(width, hiddenLineCount);
        const { theme } = ctx.ui;
        const badge = theme.fg(work ? "error" : "success", theme.bold(label));
        const usage = limits.map(({ label, remaining }) => {
          const color = remaining < 20 ? "error" : remaining <= 50 ? "warning" : "success";
          return theme.fg(color, `${label} ${remaining}%`);
        }).join(theme.fg("dim", " · "));
        const available = width - prefixWidth;
        const suffix = usage && available >= visibleWidth(usage) + 24
          ? ` ${usage} ${this.borderColor("──")}` : "";
        return this.borderColor("── ") + badge + " " +
          super.renderTopBorder(available - visibleWidth(suffix), hiddenLineCount) + suffix;
      }
    }

    ctx.ui.setEditorComponent((tui, theme, keys) => {
      redraw = () => tui.requestRender();
      return new ProfileEditor(tui, theme, keys, { embedWorkingStatus: true });
    });
    if (!work) {
      void refresh(ctx);
      timer = setInterval(() => void refresh(ctx), 5 * 60_000);
      timer.unref();
    }
  });
}
