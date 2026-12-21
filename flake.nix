{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # Its own nixpkgs, since a different tree-sitter breaks its vendored-deps hash.
    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";
  };

  outputs =
    { nixpkgs, neovim-nightly-overlay, ... }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
    in
    {
      # Tools with a DotSlash file in bin/ stay there.
      packages = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfreePredicate =
              pkg:
              builtins.elem (nixpkgs.lib.getName pkg) [
                "claude-code"
                "discord"
                "slack"
                "whatsapp-for-mac"
                "zoom"
              ];
          };
        in
        {
          profile = pkgs.buildEnv {
            name = "profile";
            paths =
              with pkgs;
              [
                # nix-direnv needs bash 4 or later.
                bash
                claude-code
                dotslash
                entr
                eza
                git
                neovim-nightly-overlay.packages.${system}.default
                nix-direnv
                pi-coding-agent
                sqlite
                tmux
                zsh
              ]
              ++ lib.optionals stdenv.hostPlatform.isDarwin [
                discord
                omniwm
                slack
                zoom-us
              ];
          };
        }
        # Personal Macs install this on top of the shared profile.
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          personal = pkgs.buildEnv {
            name = "personal";
            paths = with pkgs; [
              signal-desktop
              telegram-desktop
              whatsapp-for-mac
            ];
          };
        }
      );

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (pkgs.stdenv.hostPlatform) isLinux;

          # Rex ships a glibc binary, so run DotSlash's copy through nix's loader.
          rex = pkgs.writeShellScriptBin "rex" ''
            exec ${pkgs.stdenv.cc.bintools.dynamicLinker} \
              "$(${pkgs.dotslash}/bin/dotslash -- fetch ${./.ramekin/bin/rex})" "$@"
          '';
        in
        {
          # The Linux extras are for ramekin sessions; the Mac has its own copies.
          default = pkgs.mkShellNoCC (
            {
              packages = [
                pkgs.ruby_4_0
              ]
              ++ pkgs.lib.optionals isLinux [
                pkgs.lua5_4
                pkgs.lua54Packages.fennel
                pkgs.mergiraf
                pkgs.shellcheck
                rex
              ];
            }
            // pkgs.lib.optionalAttrs isLinux {
              # Stands in for the ~/.luarocks fennel.lua that the Fennel configs load.
              LUA_PATH = "${pkgs.lua54Packages.fennel}/share/lua/5.4/?.lua;;";
            }
          );
        }
      );
    };
}
