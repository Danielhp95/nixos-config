{
  config,
  lib,
  pkgs,
  inputs,
  theme,
  ...
}:
# Sable (sable-next), a Matrix client. Like Element, it draws its own UI, so
# only its own theme system colours it: a `.sable.css` file per half of the
# palette, imported once by hand (docs/manual-steps.md). The desktop app
# re-reads an imported file whenever its mtime changes, so a switch recolours
# the running client. A store symlink would never change mtime (the store
# pins it to 1), hence a real file, copied on activation.

let
  dir = "${config.xdg.configHome}/sable";

  # One theme file. `s` is a half of the palette (slot -> '#hex'). Shades
  # between slots are CSS color-mix(), which Sable's Chromium resolves.
  themeFile =
    kind: s:
    let
      mix =
        a: b: pct:
        "color-mix(in oklab, ${a}, ${b} ${toString pct}%)";
      # The text on a filled accent-coloured control: the deepest background in
      # the dark half, the page background in the light half.
      onMain = if kind == "dark" then s.bgDeep else s.bg;
      # A role Sable draws filled (main) and tinted (container), from one colour.
      role = name: main: hover: ''
        --${name}-main: ${main};
        --${name}-main-hover: ${hover};
        --${name}-main-active: ${mix hover s.fg 12};
        --${name}-main-line: ${mix main s.bg 30};
        --${name}-on-main: ${onMain};
        --${name}-container: ${mix s.bg main 22};
        --${name}-container-hover: ${mix s.bg main 28};
        --${name}-container-active: ${mix s.bg main 34};
        --${name}-container-line: ${mix s.bg main 45};
        --${name}-on-container: ${s.fg};
      '';
    in
    pkgs.writeText "${theme.meta.slug}-${kind}.sable.css" ''
      /*
      @sable-theme
      name: ${theme.meta.name} (${kind})
      author: nix_config
      kind: ${kind}
      contrast: low
      tags: nix
      */

      /* Only injected while selected. :root three times outranks the
         built-in :root.dark / :root.light blocks; body covers Sable's own
         body.remote-theme hook. */
      :root:root:root,
      body.remote-theme {
        --bg-container: ${s.bg};
        --bg-container-hover: ${s.bgAlt};
        --bg-container-active: ${s.surface};
        --bg-container-line: ${s.border};
        --bg-on-container: ${s.fg};

        --surface-container: ${s.bgAlt};
        --surface-container-hover: ${s.surface};
        --surface-container-active: ${mix s.surface s.fg 8};
        --surface-container-line: ${s.border};
        --surface-on-container: ${s.fg};

        --surface-var-container: ${s.bgDeep};
        --surface-var-container-hover: ${s.bg};
        --surface-var-container-active: ${s.bgAlt};
        --surface-var-container-line: ${s.border};
        --surface-var-on-container: ${s.fgSoft};

        ${role "primary" s.accent s.accentBright}
        --sec-main: ${s.fgDim};
        --sec-main-hover: ${s.fgSoft};
        --sec-main-active: ${s.fg};
        --sec-main-line: ${s.divider};
        --sec-on-main: ${onMain};
        --sec-container: ${s.surface};
        --sec-container-hover: ${mix s.surface s.fg 6};
        --sec-container-active: ${mix s.surface s.fg 12};
        --sec-container-line: ${s.divider};
        --sec-on-container: ${s.fg};

        ${role "success" s.olive s.oliveBright}
        ${role "warn" s.gold s.goldBright}
        ${role "crit" s.error (mix s.error s.fg 15)}
        --focus-ring: ${mix s.accent "transparent" 50};
        --shadow-color: rgb(0 0 0 / 40%);
        --overlay: ${mix s.bgDeep "transparent" 15};

        color-scheme: ${kind};
      }
    '';

  files = {
    "dark.sable.css" = themeFile "dark" theme.hash;
    "light.sable.css" = themeFile "light" theme.light.hash;
  };
in
{
  home.packages = [ inputs.sable-next.packages.${pkgs.stdenv.hostPlatform.system}.sable-desktop ];

  # Copied only when the content differs, so the mtime moves (and Sable
  # reloads) on a palette change and on nothing else.
  home.activation.sableTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    ''
      run mkdir -p "${dir}"
    ''
    + lib.concatStrings (
      lib.mapAttrsToList (name: src: ''
        if ! ${pkgs.diffutils}/bin/cmp -s ${src} "${dir}/${name}"; then
          run install -m 644 ${src} "${dir}/${name}"
        fi
      '') files
    )
  );
}
