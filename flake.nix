{
  description = "Personal system flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    stable.url = "github:nixos/nixpkgs/nixos-26.05";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";

    # Prebuilt database for programs.nix-index and comma (home/nix-tools.nix).
    nix-index-database.url = "github:nix-community/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";

    # On the release branch: unstable's cargoSetupHook (2026-11) links crates
    # against system C libraries, and omnibin's package lists no SQLite for its
    # rusqlite (`cannot find -lsqlite3`). Back to "nixpkgs" once upstream builds
    # there, at the latest when stable moves to 26.11.
    omnibin.url = "github:fzakaria/omnibin";
    omnibin.inputs.nixpkgs.follows = "stable";

    # Any nixpkgs release, date or commit on demand: (pkgs.multiverse.at "25.05").<name>
    # (pkgs/overlay.nix).
    multiverse.url = "github:fzakaria/nixpkgs-multiverse";

    # hy3 builds against Hyprland's headers: pin both revs and move them
    # together, to a Hyprland rev hy3 supports. Hyprland stays a git fetch: it
    # compiles the commit count (revCount) into its version, which a tarball
    # lacks.
    hyprland = {
      type = "git";
      url = "https://github.com/hyprwm/Hyprland";
      rev = "900c2a3ef54413576cf31da20dd566303319be80";
      submodules = true;
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hy3.url = "github:outfoxxed/hy3/4c0199b42967b3511e3520b75cfa1f6411fb7e87";
    hy3.inputs.hyprland.follows = "hyprland";
    # A git fetch: a GitHub tarball leaves out its hyprland-protocols submodule.
    hyprland-preview-share-picker = {
      type = "git";
      url = "https://github.com/WhySoBad/hyprland-preview-share-picker";
      submodules = true;
      inputs.nixpkgs.follows = "nixpkgs";
    };
    noctalia.url = "github:noctalia-dev/noctalia";
    noctalia.inputs.nixpkgs.follows = "nixpkgs";

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    spicetify-nix.url = "github:Gerg-L/spicetify-nix";
    spicetify-nix.inputs.nixpkgs.follows = "nixpkgs";
    claude-code.url = "github:sadjow/claude-code-nix";
    claude-code.inputs.nixpkgs.follows = "nixpkgs";
    # Pinned: upstream is beta and pins a vendorHash, so an update that changes
    # go.mod without bumping it fails to build. Re-pin the previous rev then.
    # iris.url = "github:versenilvis/IRIS/96597b495b2aba305b0687e9460b06fab0a44208";
    iris.url = "github:versenilvis/IRIS";
    iris.inputs.nixpkgs.follows = "nixpkgs";

    # Matrix client (home/sable.nix). The GitHub mirror of git.sable.moe, so it
    # is a tarball like the other inputs. Not following our nixpkgs: it builds
    # from source against its own unstable pin, and unstable's cargoSetupHook
    # (2026-11) fails Rust crates that link aws-lc and sqlite, as this one does.
    sable-next.url = "github:SableClient/sable-next";

    # Handy, offline dictation (home/handy.nix). Its own nixpkgs pin, for the
    # same cargoSetupHook reason as sable-next; nixpkgs' handy lags (0.9.8).
    handy.url = "github:cjpais/Handy";
    # Routes Handy's transcripts to Claude Code sessions, and the Claude Code
    # session switcher it is built on (home/handy.nix, Ctrl+Shift+A). Their
    # own repos (github:Danielhp95/handy-router, github:Danielhp95/claude-sessions);
    # a commit there reaches a rebuild only after `nix flake update
    # handy-router claude-sessions`. For edits that are live without that, set
    # devCheckout in home/handy.nix.
    claude-sessions = {
      url = "git+file:///home/dani/Projects/claude_sessions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    handy-router = {
      url = "git+file:///home/dani/Projects/handy_router";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.claude-sessions.follows = "claude-sessions";
    };

    penguin-mail.url = "github:c9dev/penguin-mail/v1.0.12";
    penguin-mail.inputs.nixpkgs.follows = "nixpkgs";
    # Terminal torrent search and download client.
    tork.url = "github:melqtx/tork";
    tork.inputs.nixpkgs.follows = "nixpkgs";
    caracole.url = "github:Danielhp95/caracole";
    # Super+/ (home/hyprland): the package and its Home Manager module.
    wl-find.url = "github:Danielhp95/wl-find";
    wl-find.inputs.nixpkgs.follows = "nixpkgs";
    # Separate repo, gitignored here. A commit there reaches a rebuild only
    # after `nix flake update danvim`.
    danvim.url = "path:/home/dani/nix_config/danvim";
    danvim.inputs.nixpkgs.follows = "nixpkgs";

    # Claude Code skill collections, as plain sources;
    # home/claude-code/default.nix picks which skills to expose.
    superpowers = {
      url = "github:obra/superpowers";
      flake = false;
    };
    mattpocock-skills = {
      url = "github:mattpocock/skills";
      flake = false;
    };
    socratic-skills = {
      url = "github:rodbv/socratic-skills";
      flake = false;
    };
    walkthrough-skill = {
      url = "github:alexanderop/walkthrough";
      flake = false;
    };
    codebase-to-course = {
      url = "github:zarazhangrui/codebase-to-course";
      flake = false;
    };
    # Paper writing: ML venues (NeurIPS/ICML/ICLR...) and general academic.
    ai-research-skills = {
      url = "github:Orchestra-Research/AI-Research-SKILLs";
      flake = false;
    };
    academic-research-skills = {
      url = "github:Imbad0202/academic-research-skills";
      flake = false;
    };
  };

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      system = "x86_64-linux";
      inherit (nixpkgs) lib;
      # The selected palette, the fonts and the colour helpers (./theme.nix).
      theme = import ./theme.nix { inherit lib; };
      # The host's package set, overlay included: no second nixpkgs evaluation.
      inherit (self.nixosConfigurations.lenovo) pkgs;

      # The Nix files and the lint configuration only, so a lint check is
      # rebuilt when Nix code changes and not when a wallpaper does.
      nixSrc = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions [
          (lib.fileset.fileFilter (f: f.hasExt "nix") ./.)
          ./statix.toml
        ];
      };
      lint =
        name: tools: cmd:
        pkgs.runCommand "lint-${name}" { nativeBuildInputs = tools; } ''
          cd ${nixSrc}
          ${cmd}
          touch $out
        '';
    in
    {
      # `nix fmt`: deadnix --edit, then nixfmt, over every tracked .nix file.
      formatter.${system} = pkgs.treefmt.withConfig {
        runtimeInputs = [
          pkgs.nixfmt
          pkgs.deadnix
        ];
        settings = {
          tree-root-file = "flake.nix";
          formatter.deadnix = {
            command = "deadnix";
            options = [ "--edit" ];
            includes = [ "*.nix" ];
            priority = 0;
          };
          formatter.nixfmt = {
            command = "nixfmt";
            includes = [ "*.nix" ];
            priority = 1;
          };
        };
      };

      # The derivations written in this repo that are worth building alone:
      # `nix build .#grub-theme`.
      packages.${system} = {
        inherit (pkgs) avatar danvim;
        grub-theme = pkgs.callPackage ./pkgs/grub-theme/package.nix { };
        start-page =
          (pkgs.callPackage ./home/firefox/firefox-start-page-wanderer/package.nix { inherit theme; }).page;
      };

      # `nix flake check`. Nothing runs these on its own: there is no CI.
      checks.${system} =
        # palettes (the GTK, cursor and icon themes each palette names exist)
        # and contrast.
        import ./palette/check.nix { inherit pkgs; }
        # references, fonts, and theme-<slug> for each palette not selected.
        // import ./lib/checks.nix {
          inherit pkgs lib theme;
          host = self.nixosConfigurations.lenovo;
        }
        // {
          nixfmt = lint "nixfmt" [ pkgs.nixfmt ] "find . -name '*.nix' -exec nixfmt --check {} +";
          # statix.toml switches off the one rule this repo does not follow.
          statix = lint "statix" [ pkgs.statix ] "statix check .";
          deadnix = lint "deadnix" [ pkgs.deadnix ] "deadnix --fail .";
        };

      overlays.default = import ./pkgs/overlay.nix { inherit inputs theme; };

      nixosConfigurations = nixpkgs.lib.genAttrs [ "lenovo" ] (
        hostName:
        nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs hostName theme;
            # What more than one module needs to know about this machine.
            host = import ./hosts/${hostName}/facts.nix;
          };
          modules = [ ./hosts/${hostName} ];
        }
      );
    };
}
