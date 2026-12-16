{
  config,
  lib,
  pkgs,
  inputs,
  theme,
  ...
}:
# Sable (sable-next), a Matrix client. It draws its own UI, so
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
      # A slot name in this half.
      slot = n: s.${n};
      # Code blocks: arborium's highlight tags (Sable's src/lib/ui/code-highlight.ts,
      # meanings from arborium's highlights.toml) by the palette's roles:
      # structure mauve (its bright step: plain mauve reads as grey beside
      # the code text), definitions accent, metadata steel, emphasis gold,
      # values sage, strings olive. In light, accent, steel and gold fall under
      # 4.5:1 on the code background, so it takes their darker Bright steps.
      # Each tag needs its own variable: arborium never falls back to a parent.
      bright = n: if kind == "light" then "${n}Bright" else n;
      syntax = {
        mauveBright = [
          "k"
          "kc"
          "ko"
          "kd"
          "ke"
          "kf"
          "ki"
          "kp"
          "kr"
          "kt"
          "ky"
          "km"
          "dr"
          "in"
          "sc"
          "rp"
          "cn"
          "ex"
          "pp"
          "tg"
          "vp"
        ];
        ${bright "accent"} = [
          "f"
          "fm"
          "fc"
          "fd"
          "cr"
          "tt"
        ];
        ${bright "steel"} = [
          "fb"
          "vb"
          "cb"
          "at"
          "ns"
          "m"
          "tu"
          "tr"
        ];
        ${bright "gold"} = [
          "t"
          "tb"
          "tq"
          "tf"
          "l"
        ];
        sage = [
          "co"
          "n"
          "se"
          "cs"
          "ss"
          "rx"
          "sp"
        ];
        olive = [
          "s"
          "ch"
          "tl"
          "da"
        ];
        # Comments: muted on dark; on light muted is under 3.5:1, so fgDim.
        muted = lib.optional (kind == "dark") "c";
        fgDim = [
          "cd"
          "p"
          "pb"
          "pd"
          "ps"
          "o"
          "td"
        ]
        ++ lib.optional (kind == "light") "c";
        fgSoft = [ "v" ];
        fg = [
          "vm"
          "pr"
          "eb"
        ];
        error = [
          "dd"
          "er"
          "te"
        ];
      };
      syntaxCss =
        lib.concatStrings (
          lib.mapAttrsToList (
            n: tags: lib.concatMapStrings (t: "--arb-${t}-${kind}: ${slot n};\n") tags
          ) syntax
        )
        + ''
          --arb-c-${kind}-style: italic;
          --arb-vp-${kind}-style: italic;
        '';
      # Sender names: hash % 8 picks one (identity-color.ts). Unset, Sable falls
      # back to five roles, so one name in five came out in the error red.
      senders = [
        "accent"
        "gold"
        "sage"
        "mauveBright"
        "steel"
        "oliveBright"
        "sageBright"
        "fgSoft"
      ];
      senderCss = lib.concatImapStrings (i: n: "--mx-uc-${toString i}: ${slot n};\n") senders;

      # The text on a filled accent-coloured control: the deepest background in
      # the dark half, the page background in the light half.
      onMain = if kind == "dark" then s.bgDeep else s.bg;
      # A role Sable draws filled (main) and tinted (container), from one colour.
      # Container tints: how much of the hue goes into bg. On dark, 22% left
      # only grey-khaki (chroma ~0.03); 30% reads as the hue. Light was fine.
      tint =
        if kind == "dark" then
          [
            30
            36
            42
            55
          ]
        else
          [
            22
            28
            34
            45
          ];
      at = lib.elemAt tint;
      role = name: main: hover: ''
        --${name}-main: ${main};
        --${name}-main-hover: ${hover};
        --${name}-main-active: ${mix hover s.fg 12};
        --${name}-main-line: ${
          # A 1px edge: darker than the fill on light, as upstream draws it.
          if kind == "dark" then mix main s.bg 30 else mix main s.fg 25
        };
        --${name}-on-main: ${onMain};
        --${name}-container: ${mix s.bg main (at 0)};
        --${name}-container-hover: ${mix s.bg main (at 1)};
        --${name}-container-active: ${mix s.bg main (at 2)};
        --${name}-container-line: ${mix s.bg main (at 3)};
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
        ${syntaxCss}
        ${senderCss}
        --focus-ring: ${mix s.accent "transparent" 50};
        /* Links in steel, the palette's links/metadata slot, so they part
           from the accent-coloured names and buttons. */
        --tc-link: ${s.steel};
        /* Light: upstream's soft shadow, and a dark scrim behind dialogs
           instead of a parchment wash. */
        --shadow-color: rgb(0 0 0 / ${if kind == "dark" then "40" else "12"}%);
        --overlay: ${if kind == "dark" then mix s.bgDeep "transparent" 15 else mix s.fg "transparent" 60};

        /* fonts.nix: the UI face (emoji kept, so Sable's Twemoji setting
           still works), and the mono face at natural width. */
        --font-family-base: "${theme.fonts.ui}", var(--font-family-emoji), sans-serif;
        --font-family-mono-base: "${theme.fonts.monoWide}", monospace;

        color-scheme: ${kind};
      }

      /* A name colour someone picked (profile, room or role) beats the eight
         above: Sable marks the name .tinted and draws their hex. Draw those
         names in the accent instead. */
      :root:root:root :is(.sender-identity-name, .sender-identity-via, .sender-identity-pronouns).tinted {
        color: var(--primary-main);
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
