/**
 * Apple News — Glide config
 *
 * Hands the current page to Hammerspoon (.hammerspoon/apple-news.fnl),
 * which opens it through News's share extension.
 *
 * Excmds:
 *   :open-in-news — open the current page in Apple News
 *
 * Keymaps:
 *   ,n (normal) — open-in-news
 */

const openInNewsCmd = glide.excmds.create(
  { name: "open-in-news", description: "Open the current page in Apple News" },
  async () => {
    const url = encodeURIComponent(glide.ctx.url.toString());
    try {
      await glide.process.execute("/usr/bin/open", ["-g", `hammerspoon://open-in-news?url=${url}`]);
    } catch (err) {
      glide.g["dev.kejadlen"]!.notify(`Open in News: ${err instanceof Error ? err.message : String(err)}`);
    }
  },
);

declare global {
  interface ExcmdRegistry {
    "open-in-news": typeof openInNewsCmd;
  }
}

glide.keymaps.set("normal", ",n", () => glide.excmds.execute("open-in-news"), {
  description: "Open the current page in Apple News",
});
