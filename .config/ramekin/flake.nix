# A starting point for the harness flake: the tools every ramekin session
# gets, layered over the project's own devShell. Copy it into
# ~/.config/ramekin/ (or symlink it there from dotfiles), lock it with
# `nix flake lock`, and edit freely. Bumping the tools is `nix flake
# update` there. See docs/ideas/nix-redesign.md.
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Placeholder. Ramekin overrides it with the workspace every session
    # (`--override-input project /workspace/<slug>`); a repo without a
    # flake keeps this empty one.
    project.url = "github:kejadlen/ramekin?dir=nix/empty-project";
  };

  outputs =
    {
      nixpkgs,
      project,
      ...
    }:
    let
      forLinux = nixpkgs.lib.genAttrs [
        "aarch64-linux"
        "x86_64-linux"
      ];
    in
    {
      devShells = forLinux (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "claude-code";
          };

          # ranger isn't in nixpkgs (nixpkgs' `ranger` is the file manager).
          # Its release's DotSlash file fetches the static binary on first
          # use, so sessions that never run ranger never download it. Bump
          # the tag and the hash together.
          ranger =
            let
              tag = "v2026-11-30+5c759c6";
              dotslashFile = pkgs.fetchurl {
                url = "https://github.com/kejadlen/ranger/releases/download/${nixpkgs.lib.escapeURL tag}/ranger";
                hash = "sha256-vQQwEP/GiYqko+4KHbZIA25KiyyuVLyR0DNt1z4HuMU=";
              };
            in
            pkgs.writeShellScriptBin "ranger" ''
              exec ${nixpkgs.lib.getExe pkgs.dotslash} ${dotslashFile} "$@"
            '';

          # Every shell's tools, for each agent.
          tools = with pkgs; [
            # Version control.
            git
            jujutsu

            # Search, diff, and the rest of the old image.
            bc
            curl
            difftastic
            dotslash
            fd
            jq
            just
            nodejs
            ranger
            renovate # Includes renovate-config-validator.
            ripgrep
            rumdl
            zizmor
          ];

          # The project's devShell, or a bare one when the repo has no flake
          # or no linux devShell. mkShell's stdenv brings a C compiler,
          # make, and coreutils, as build-essential did in the image.
          projectShell = project.devShells.${system}.default or (pkgs.mkShell { });

          # The repo's shell stays as the repo wrote it: its env vars and
          # shellHook are untouched, and the harness packages go after its
          # own, so the repo's pinned node or git stays first on PATH.
          #
          # One shell per agent, named like ramekin's agent, so a session
          # gets only the agent it runs. Ramekin enters the shell named
          # after the session's agent, and `default` (tools only) for an
          # agent with no shell here.
          shellWith =
            agentPackages:
            projectShell.overrideAttrs (old: {
              nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ agentPackages ++ tools;
            });
        in
        {
          default = shellWith [ ];
          pi = shellWith [ pkgs.pi-coding-agent ];
          claude = shellWith [ pkgs.claude-code ];
        }
      );
    };
}
