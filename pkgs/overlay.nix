# Every package this flake adds to nixpkgs or changes in it: packages from
# flake inputs, overrides, and the pinned package sets.
{ inputs, theme }:
final: prev:
let
  system = prev.stdenv.hostPlatform.system;
  hyprland = inputs.hyprland.packages.${system}.hyprland;
in
{
  inherit (inputs.iris.packages.${system}) iris;
  # omnibin's own nix files, built from this package set. Its package lists no
  # SQLite, and cargoSetupHook (unstable and 26.11 alike) now forces rusqlite
  # onto the system library: keep the bundled copy, as upstream intends.
  omnibin =
    let
      src = inputs.omnibin;
      pkgs = final // {
        rustPlatform = final.rustPlatform // {
          buildRustPackage =
            args: final.rustPlatform.buildRustPackage (args // { dontCargoUseSystemLibs = true; });
        };
      };
    in
    import "${src}/nix/omnibin.nix" {
      inherit pkgs;
      inherit (import "${src}/nix/data.nix" { inherit pkgs system; }) database;
    };
  omnibin-shell = import "${inputs.omnibin}/nix/omnibin-shell.nix" {
    pkgs = final;
    inherit (final) omnibin;
  };
  # The GRUB theme (hosts/lenovo/hardware.nix) and the Firefox start page
  # (home/firefox/firefox-start-page-wanderer); also flake packages and checks.
  grub-theme = final.callPackage ./grub-theme/package.nix { };
  start-page-wanderer = final.callPackage ../home/firefox/firefox-start-page-wanderer/package.nix {
    inherit theme;
  };
  # ~/.face and the greeter's icon, on the palette's surface (./avatar).
  avatar = import ./avatar {
    pkgs = final;
    inherit theme;
  };
  # Steps every output sink at once: the bar's volume pill and hyprland.lua's
  # volume keys.
  volume-all-sinks = final.callPackage ./volume-all-sinks/package.nix { };
  # pdftotext is what the assistant reads a PDF attachment with, and DICPATH
  # is where the composer looks first for a spelling dictionary.
  penguin-mail = inputs.penguin-mail.packages.${system}.penguin-mail.overrideAttrs (old: {
    # cargoSetupHook now forces crates onto nixpkgs' system C libraries, and
    # there is no system AWS-LC for aws-lc-sys to find: build the vendored
    # copies, as upstream does.
    dontCargoUseSystemLibs = true;
    preFixup = (old.preFixup or "") + ''
      gappsWrapperArgs+=(
        --suffix PATH : ${final.lib.makeBinPath [ final.poppler-utils ]}
        --suffix DICPATH : ${final.hunspellDicts.en_US}/share/hunspell
      )
    '';
  });
  # The release AppImage in an FHS sandbox (./openwhispr: why not upstream's).
  openwhispr = final.callPackage ./openwhispr/package.nix { };
  # danvim with the selected palette injected (./danvim.nix).
  danvim = import ./danvim.nix { inherit inputs system theme; };
  # hy3 links against Hyprland's headers: build it against this Hyprland.
  inherit hyprland;
  # /voice records by running `sox`/`rec`, found through PATH. The package is a
  # prebuilt binary, so buildInputs would change nothing: put sox on the
  # wrapper's PATH instead.
  claude-code = prev.claude-code.overrideAttrs (old: {
    postFixup = (old.postFixup or "") + ''
      wrapProgram $out/bin/claude --prefix PATH : ${final.lib.makeBinPath [ final.sox ]}
    '';
  });
  # Patched (outfoxxed/hy3#343, unmerged): hy3.move_to_workspace(..., { follow
  # = true }) lets Hyprland move a floating or fullscreen window, then followed
  # with its own node for it. That node is null for a workspace's only window,
  # floating, and freed for a fullscreen one (both killed Hyprland); beside
  # tiled windows it is one of those, so the view stayed behind. The patch
  # follows the moved window instead. When the hy3 input ships the fix the
  # patch stops applying: delete it and this override.
  # Hyprland 6170b35 dropped hyprlang from its dependencies, but hy3 still
  # includes <hyprlang.hpp>: add it back until hy3 drops the include.
  # hy3 is already built against this Hyprland: its input follows ours.
  hy3 = inputs.hy3.packages.${system}.hy3.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ../home/hyprland/hy3-follow-without-node.patch ];
    buildInputs = (old.buildInputs or [ ]) ++ [ final.hyprlang ];
  });
  inherit (inputs.hyprland.packages.${system}) xdg-desktop-portal-hyprland;
  # Patched; each body sits beside the configuration that depends on it.
  wl-kbptr = final.callPackage ../home/hyprland/wl-kbptr/package.nix { inherit (prev) wl-kbptr; };
}
