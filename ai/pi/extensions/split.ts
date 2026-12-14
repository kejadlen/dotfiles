/**
 * Split - Fork the current session into a new Rex tab or pane.
 *
 * Usage:
 *   /split                        New tab
 *   /split right|left|above|below Pane beside this one
 *   /split float                  Floating layer over this window
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const DIRECTIONS = ["right", "left", "above", "below"] as const;
const PLACEMENTS = [...DIRECTIONS, "float"] as const;
type Placement = (typeof PLACEMENTS)[number];

function isPlacement(s: string): s is Placement {
	return (PLACEMENTS as readonly string[]).includes(s);
}

export default function (pi: ExtensionAPI) {
	pi.registerCommand("split", {
		description: "Fork session into a new Rex tab, a pane (right, left, above, or below), or a float",
		getArgumentCompletions: (prefix) =>
			PLACEMENTS.filter((d) => d.startsWith(prefix)).map((d) => ({ value: d, label: d })),
		handler: async (args, ctx) => {
			const block = process.env.REX_BLOCK;
			if (!block) {
				ctx.ui.notify("Not inside a Rex pane: REX_BLOCK is unset", "error");
				return;
			}

			const placement = args.trim();
			if (placement && !isPlacement(placement)) {
				ctx.ui.notify(`Unknown placement "${placement}": use ${PLACEMENTS.join(", ")}, or nothing for a new tab`, "error");
				return;
			}

			const session = process.env.REX_SESSION;
			if (placement === "float" && !session) {
				ctx.ui.notify("Not inside a Rex session: REX_SESSION is unset", "error");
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

			// `pi --fork` copies the file in the new process, so this session keeps its own file.
			const command = ["pi", "--fork", sessionFile];
			const rexArgs =
				placement === "float"
					? ["api", "call", "-s", session!, "session.new_layer", JSON.stringify({
						bounds: [0.1, 0.1, 0.8, 0.8],
						focus: true,
						layout: {
							block: {
								flavor: "com.superlogical.terminal.shell",
								label: "shell",
								options: { cwd: ctx.cwd, command },
							},
						},
					})]
					: [
						"run",
						...(placement ? ["-b", block, "--split", placement] : ["-s", block]),
						"-c", ctx.cwd,
						"--label", "shell",
						"--", ...command,
					];
			const result = await pi.exec("rex", rexArgs);
			if (result.code !== 0) {
				ctx.ui.notify(`rex ${rexArgs[0]} failed (exit ${result.code}): ${result.stderr || result.stdout || "(no output)"}`, "error");
				return;
			}

			const where = placement === "float" ? "a float" : placement ? `a new pane (${placement})` : "a new tab";
			ctx.ui.notify(`Forked into ${where}`, "success");
		},
	});
}
