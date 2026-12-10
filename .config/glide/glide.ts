// Config docs:
//
//   https://glide-browser.app/config
//
// API reference:
//
//   https://glide-browser.app/api
//
// Default config files can be found here:
//
//   https://github.com/glide-browser/glide/tree/main/src/glide/browser/base/content/plugins
//
// Most default keymappings are defined here:
//
//   https://github.com/glide-browser/glide/blob/main/src/glide/browser/base/content/plugins/keymaps.mts
//
// Try typing `glide.` and see what you can do!

// :config_reload doesn't remove browser.* listeners, so old ones keep running
// on their old config's state. A listener added with `listen` removes itself
// once a newer config has loaded. Defined before any include, since
// glide.include evaluates files asynchronously.
const CONFIG_GENERATION_PREF = "dev.kejadlen.config_generation";
const configGeneration = `${Date.now()}-${Math.random()}`;
glide.prefs.set(CONFIG_GENERATION_PREF, configGeneration);

function listen<T extends (...args: any[]) => any, P extends unknown[]>(
  event: { addListener(callback: T, ...params: P): void; removeListener(callback: T): void },
  listener: T,
  ...params: P
): void {
  const guarded = ((...args: Parameters<T>) => {
    if (glide.prefs.get(CONFIG_GENERATION_PREF) !== configGeneration) {
      event.removeListener(guarded);
      return;
    }
    return listener(...args);
  }) as T;
  event.addListener(guarded, ...params);
}

// utils.glide.ts fills in the rest once it's included.
glide.g["dev.kejadlen"] = { listen } as DevKejadlen;

glide.include("hints.glide.ts");
glide.include("pihole.glide.ts");
glide.include("splits.glide.ts");
glide.include("styles.glide.ts");
glide.include("tridactyl.glide.ts");
glide.include("utils.glide.ts");
glide.fs.exists("local.glide.ts").then(exists => {
  if (exists) glide.include("local.glide.ts");
});

// Open new tabs immediately after the current one, rather than at the
// end of the tab strip. Native Gecko pref; must be set at top level.
glide.prefs.set("browser.tabs.insertAfterCurrent", true);

// Make smoothscroll take a bit longer - with the default values, when
// I hit <space>, it goes too fast for me to keep track of where I was
glide.prefs.set("general.smoothScroll.pages.durationMinMS", 200);
glide.prefs.set("general.smoothScroll.pages.durationMaxMS", 400);

glide.g.mapleader = "," // too used to using space for scrolling
glide.buf.keymaps.del("normal", "s"); // use `s` for searching

glide.keymaps.set("command", "<C-n>", "commandline_focus_next");
glide.keymaps.set("command", "<C-p>", "commandline_focus_back");

glide.search_engines.add({
  name: "Kagi",
  keyword: "kagi",
  search_url: "https://kagi.com/search?q={searchTerms}",
  is_default: true,
});

glide.search_engines.add({
  name: "Seattle Public Library",
  keyword: "spl",
  search_url: "https://www.spl.org/search?terms={searchTerms}",
});

// fix gmail keybindings
glide.autocmds.create("UrlEnter", { hostname: "mail.google.com" }, async () => {
  glide.buf.keymaps.del("normal", "gi");
  glide.buf.keymaps.del("normal", "e");
  glide.buf.keymaps.del("normal", "j");
  glide.buf.keymaps.del("normal", "k");
  glide.buf.keymaps.del("normal", "o");
  glide.buf.keymaps.del("normal", "x");
  glide.buf.keymaps.del("normal", "I");
  glide.buf.keymaps.del("normal", "[");
  glide.buf.keymaps.del("normal", "]");
  glide.buf.keymaps.set("normal", "*a", async () => {
    await glide.keys.send("*a", { skip_mappings: true });
  });
});

type ContainerName = "Social" | "Google";

const containerStoreIds = new Map<ContainerName, string>();

async function containerStoreId(name: ContainerName): Promise<string | null> {
  const cached = containerStoreIds.get(name);
  if (cached) return cached;

  const identity = (await browser.contextualIdentities.query({ name }))[0];
  const storeId = identity?.cookieStoreId ?? null;
  if (storeId) containerStoreIds.set(name, storeId);
  return storeId;
}

// Prime the cache so the webRequest listeners below can branch synchronously.
void containerStoreId("Social");
void containerStoreId("Google");

type MoveResult = "moving" | "already" | "missing";

// A tab's container is fixed at creation, so "moving" it means reopening the
// URL in a new container tab and dropping the original. Concurrent moves on
// the same tab collapse — the listener can fire twice for one navigation.
const movesInProgress = new Set<number>();

const MOVE_TIMEOUT_MS = 10_000;

function reportMoveError(name: ContainerName, tabId: number, err: unknown) {
  console.error(`moving tab ${tabId} to "${name}"`, err);
  const message = err instanceof Error ? err.message : String(err);
  glide.g["dev.kejadlen"]!.notify(`moving to "${name}": ${message}`);
}

async function moveToContainer(
  name: ContainerName,
  tabId: number,
  url?: string,
): Promise<MoveResult> {
  if (movesInProgress.has(tabId)) return "already";
  movesInProgress.add(tabId);
  let moving = false;
  try {
    const storeId = await containerStoreId(name);
    if (!storeId) return "missing";

    const tab = await browser.tabs.get(tabId);
    if (tab.cookieStoreId === storeId) return "already";

    // Mutations outside the current window never settle, and a link opened
    // from another app lands while Glide isn't current. So don't await
    // tabs.create: drop the original once its replacement shows up.
    const finish = () => {
      clearTimeout(timeout);
      browser.tabs.onCreated.removeListener(onCreated);
      movesInProgress.delete(tabId);
    };
    const onCreated = (created: Browser.Tabs.Tab) => {
      if (created.cookieStoreId !== storeId || created.windowId !== tab.windowId) return;
      finish();
      void browser.tabs.remove(tabId);
    };
    const timeout = setTimeout(() => {
      finish();
      glide.g["dev.kejadlen"]!.notify(`moving to "${name}" timed out`);
    }, MOVE_TIMEOUT_MS);
    browser.tabs.onCreated.addListener(onCreated);
    moving = true;

    browser.tabs.create({
      url: url ?? tab.url,
      cookieStoreId: storeId,
      windowId: tab.windowId,
      index: tab.index,
      active: tab.active,
      pinned: tab.pinned,
    }).catch((err) => {
      finish();
      reportMoveError(name, tabId, err);
    });
    return "moving";
  } finally {
    if (!moving) movesInProgress.delete(tabId);
  }
}

// Load matching top-level navigations only in the named container, rewritten
// by `rewrite`. Intercept at the network level so nothing loads in the wrong
// container first.
function pinToContainer(
  name: ContainerName,
  urls: string[],
  rewrite: (url: URL) => void = () => {},
) {
  listen(
    browser.webRequest.onBeforeRequest,
    (details) => {
      const url = new URL(details.url);
      rewrite(url);
      const target = url.toString();
      const redirect = target === details.url ? undefined : { redirectUrl: target };

      const storeId = containerStoreIds.get(name);
      if (storeId && details.cookieStoreId === storeId) return redirect;

      const { notify } = glide.g["dev.kejadlen"]!;
      void moveToContainer(name, details.tabId, target).then(
        (result) => {
          if (result === "missing") notify(`no "${name}" container found`);
        },
        (err) => reportMoveError(name, details.tabId, err),
      );

      // Cancel only once the container is known to exist — a missing one
      // leaves the page readable instead of canceled. Until the cache warms,
      // still apply the rewrite.
      if (storeId) return { cancel: true };
      return redirect;
    },
    { urls, types: ["main_frame"] },
    ["blocking"]
  );
}

// new reddit is bad, but old.reddit.com doesn't serve /media paths or resolve
// /s/ share links, which redirect to a /comments/ path that gets rewritten.
const newRedditOnly = /^\/(?:media|(?:r|u|user)\/[^/]+\/s\/)/;
pinToContainer("Social", ["*://*.reddit.com/*"], (url) => {
  if (url.hostname !== "old.reddit.com" && !newRedditOnly.test(url.pathname)) {
    url.hostname = "old.reddit.com";
  }
});

pinToContainer("Google", ["*://*.youtube.com/*"]);

// strip tracking params (rewrites the request before it fires, no reload)
// forEach avoids Symbol.iterator, which Xray vision denies on cross-compartment values.
const trackingParams = ["utm_*", "uta_*", "fbclid", "gclid"];
listen(
  browser.webRequest.onBeforeRequest,
  (details) => {
    const url = new URL(details.url);
    const toDelete: string[] = [];
    url.searchParams.forEach((_value, key) => {
      if (trackingParams.some((pattern) =>
        pattern.endsWith("*") ? key.startsWith(pattern.slice(0, -1)) : key === pattern
      )) {
        toDelete.push(key);
      }
    });
    if (toDelete.length === 0) return;
    for (const key of toDelete) url.searchParams.delete(key);
    return { redirectUrl: url.toString() };
  },
  { urls: ["<all_urls>"], types: ["main_frame"] },
  ["blocking"]
);

// doi -> sci-hub — intercept at network level before the redirect fires
listen(
  browser.webRequest.onBeforeRequest,
  (details) => {
    return { redirectUrl: `https://sci-hub.st/${details.url}` };
  },
  { urls: ["*://doi.org/*"], types: ["main_frame"] },
  ["blocking"]
);

glide.keymaps.set("normal", "yy", async () => {
  const url = glide.ctx.url;
  await navigator.clipboard.writeText(url.toString());
  glide.g["dev.kejadlen"]!.notify(`Yanked: ${url}`);
});

async function getStashesFolder() {
  const bookmarkTree = await browser.bookmarks.getTree();
  const toolbarFolder = bookmarkTree[0]?.children?.find(
    (child) => child.id === "toolbar_____" || child.title === "Bookmarks Toolbar"
  );
  if (!toolbarFolder) return null;

  let stashesFolder = toolbarFolder.children?.find((child) => child.title === "stashes");
  if (!stashesFolder) {
    stashesFolder = await browser.bookmarks.create({
      parentId: toolbarFolder.id,
      title: "stashes",
    });
  }
  return stashesFolder;
}

async function stashTabs() {
  const tabs = await browser.tabs.query({});
  const stashesFolder = await getStashesFolder();
  if (!stashesFolder) return;

  const timestamp = new Date().toISOString().slice(0, 19).replace("T", " ");
  const stashFolder = await browser.bookmarks.create({
    parentId: stashesFolder.id,
    title: timestamp,
  });

  const groupFolders = new Map<number, string>();

  for (const tab of tabs) {
    if (tab.url && !tab.url.startsWith("about:") && !tab.pinned) {
      let parentId = stashFolder.id;

      if (tab.groupId && tab.groupId !== -1) {
        if (!groupFolders.has(tab.groupId)) {
          const group = await browser.tabGroups.get(tab.groupId);
          const groupFolder = await browser.bookmarks.create({
            parentId: stashFolder.id,
            title: group.title || `Group ${tab.groupId}`,
          });
          groupFolders.set(tab.groupId, groupFolder.id);
        }
        parentId = groupFolders.get(tab.groupId)!;
      }

      await browser.bookmarks.create({
        parentId,
        title: tab.title || tab.url,
        url: tab.url,
      });
    }
  }
}

async function unstashTabs(stashId: string) {
  const children = await browser.bookmarks.getChildren(stashId);

  for (const child of children) {
    if (child.url) {
      // Top-level bookmark (ungrouped tab). With browser.tabs.insertAfterCurrent
      // enabled, a tab created while a grouped tab is active is added to that
      // group, so ungroup it to keep loose tabs loose.
      const tab = await browser.tabs.create({ url: child.url });
      if (tab.id) await browser.tabs.ungroup(tab.id);
    } else {
      // Folder = tab group
      const groupBookmarks = await browser.bookmarks.getChildren(child.id);
      const tabIds: number[] = [];

      for (const bookmark of groupBookmarks) {
        if (bookmark.url) {
          const tab = await browser.tabs.create({ url: bookmark.url });
          if (tab.id) tabIds.push(tab.id);
        }
      }

      if (tabIds.length > 0) {
        const groupId = await browser.tabs.group({ tabIds });
        await browser.tabGroups.update(groupId, { title: child.title });
      }
    }
  }
}

glide.excmds.create(
  { name: "stash", description: "Stash all tabs as bookmarks (tab groups get their own folders)" },
  async () => { await stashTabs(); },
);

glide.excmds.create(
  { name: "unstash", description: "Restore tabs and tab groups from a stash" },
  async () => {
    const stashesFolder = await getStashesFolder();
    if (!stashesFolder) return;

    const stashes = await browser.bookmarks.getChildren(stashesFolder.id);
    if (stashes.length === 0) return;

    await glide.commandline.show({
      title: "unstash",
      options: stashes.toReversed().map((stash) => ({
        label: stash.title,
        async execute() {
          await unstashTabs(stash.id);
        },
      })),
    });
  },
);

// cmd+opt+t: open a new tab at the end of the tab strip (overrides insertAfterCurrent for this call)
glide.keymaps.set(["normal", "insert"], "<D-A-t>", async () => {
  const tabs = await browser.tabs.query({});
  const lastIndex = tabs.reduce((max, t) => (t.index > max ? t.index : max), -1);
  await browser.tabs.create({ active: true, index: lastIndex + 1 });
},
  { description: "Open a new tab at the end of the tab strip" });

// Tridactyl-style :tabmove — "+N"/"-N" relative, "N" 1-based absolute, "^"/"$" start/end.
// Targets are clamped to the tab's pinned/unpinned group, since tabs.move
// silently no-ops on a move across that boundary.
glide.excmds.create(
  { name: "tab_move", description: "Move the current tab: +N, -N, N, ^, or $ (default)" },
  async ({ tab_id, args_arr }) => {
    const arg = args_arr[0] ?? "$";
    const tab = await browser.tabs.get(tab_id);
    const tabs = await browser.tabs.query({ windowId: tab.windowId });
    const pinnedCount = tabs.reduce((n, t) => (t.pinned ? n + 1 : n), 0);
    const [first, last] = tab.pinned ? [0, pinnedCount - 1] : [pinnedCount, tabs.length - 1];

    let index: number;
    if (arg === "^") index = first;
    else if (arg === "$") index = last;
    else if (/^[+-]\d+$/.test(arg)) index = tab.index + Number(arg);
    else if (/^\d+$/.test(arg)) index = Number(arg) - 1;
    else {
      glide.g["dev.kejadlen"]!.notify(`tab_move: expected +N, -N, N, ^, or $, got "${arg}"`);
      return;
    }

    await browser.tabs.move(tab_id, { index: Math.min(Math.max(index, first), last) });
  },
);

// Forward to Firefox's built-in screenshot shortcut; the config sandbox can't
// invoke the Browser:Screenshot command directly.
glide.keymaps.set(["normal", "insert"], "<D-S-2>", async () => {
  await glide.keys.send("<D-S-s>", { skip_mappings: true });
},
  { description: "Take a screenshot" });

// mash+o (cmd+ctrl+alt+o): send the current tab to the "main" window — the
// normal window with the most tabs — and drop it at the end of that strip.
glide.keymaps.set(["normal", "insert"], "<C-A-D-o>", async ({ tab_id }) => {
  const windows = await browser.windows.getAll({
    populate: true,
    windowTypes: ["normal"],
  });
  const mainWindow = windows.reduce((best, win) =>
    (win.tabs?.length ?? 0) > (best.tabs?.length ?? 0) ? win : best
  );
  if (mainWindow.id == null) return;

  // Glide's cross-window mutation promises never settle, so we can't await
  // tabs.move. Fire it and wait for the tab to attach to the main window —
  // Glide brings that window to the front as it lands, making it the current
  // window, so activating the tab there (a same-window update) works.
  const onAttached = (attachedId: number, info: { newWindowId: number }) => {
    if (attachedId !== tab_id || info.newWindowId !== mainWindow.id) return;
    browser.tabs.onAttached.removeListener(onAttached);
    browser.tabs.update(tab_id, { active: true });
  };
  browser.tabs.onAttached.addListener(onAttached);
  browser.tabs.move(tab_id, { windowId: mainWindow.id, index: -1 });
});

glide.keymaps.set("normal", "ZZ", async () => {
  await stashTabs();
  await glide.excmds.execute("quit");
});
