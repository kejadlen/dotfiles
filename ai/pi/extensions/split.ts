/**
 * Split - Fork the current session into a new Rex tab or pane.
 *
 * Usage:
 *   /split                        New tab
 *   /split right|left|above|below Pane beside this one
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const DIRECTIONS = ["right", "left", "above", "below"] as const;
type Direction = (typeof DIRECTIONS)[number];

function isDirection(s: string): s is Direction {
	return (DIRECTIONS as readonly string[]).includes(s);
}

export default function (pi: ExtensionAPI) {
	pi.registerCommand("split", {
		description: "Fork session into a new Rex tab, or a pane (right, left, above, or below)",
		getArgumentCompletions: (prefix) =>
			DIRECTIONS.filter((d) => d.startsWith(prefix)).map((d) => ({ value: d, label: d })),
		handler: async (args, ctx) => {
			const block = process.env.REX_BLOCK;
			if (!block) {
				ctx.ui.notify("Not inside a Rex pane: REX_BLOCK is unset", "error");
				return;
			}

			const direction = args.trim();
			if (direction && !isDirection(direction)) {
				ctx.ui.notify(`Unknown direction "${direction}": use ${DIRECTIONS.join(", ")}, or nothing for a new tab`, "error");
				return;
			}

			const sessionFile = ctx.sessionManager.getSessionFile();
			if (!sessionFile) {
				ctx.ui.notify("Can't fork an ephemeral session", "error");
				return;
			}
			if (!ctx.sessionManager.getLeafId()) {
				ctx.ui.notify("Nothing to fork yet: the session is empty", "error");
				return;
			}

			const placement = direction ? ["-b", block, "--split", direction] : ["-s", block];
			// `pi --fork` copies the file in the new process, so this session keeps its own file.
			const result = await pi.exec("rex", [
				"run",
				...placement,
				"-c", ctx.cwd,
				"--label", "shell",
				"--", "pi", "--fork", sessionFile,
			]);
			if (result.code !== 0) {
				ctx.ui.notify(`rex run failed (exit ${result.code}): ${result.stderr || result.stdout || "(no output)"}`, "error");
				return;
			}

			ctx.ui.notify(direction ? `Forked into a new pane (${direction})` : "Forked into a new tab", "success");
		},
	});
}
