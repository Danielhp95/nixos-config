{
  pkgs,
  lib,
  theme,
  config,
  host,
  inputs,
  ...
}:
let
  # Bare hex: in the slurp wrapper's flags a leading '#' would start a comment.
  c = theme;
  f = theme.fonts;

  # slurp in Ember for every caller (wl-ocr, the share picker's region button);
  # a caller's own flags still win.
  slurp = pkgs.symlinkJoin {
    name = "slurp-ember";
    paths = [ pkgs.slurp ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    meta.mainProgram = "slurp";
    postBuild = ''
      wrapProgram $out/bin/slurp --add-flags \
        "-b ${c.bgDeep}80 -c ${c.accent}ff -B ${c.accentDim}40"
    '';
  };

  # OCR a screen region and copy the text; the notification shows what was copied.
  ocrScript = pkgs.writeShellApplication {
    name = "wl-ocr";
    runtimeInputs = [
      slurp
      pkgs.grim
      pkgs.tesseract5
      pkgs.wl-clipboard
      pkgs.libnotify
    ];
    text = ''
      # slurp exits non-zero on Esc: leave the clipboard alone.
      region=$(slurp) || exit 0
      # $(...) drops tesseract's trailing newline.
      text=$(grim -g "$region" -t ppm - | tesseract - -)
      # Nothing recognised: keep the clipboard as it was.
      [[ $text == *[![:space:]]* ]] || exit 0
      printf '%s' "$text" | wl-copy
      notify-send -- "$text"
    '';
  };


  # Projector mirroring with Hyprland's native mirror, which letterboxes the
  # 16:10 panel on a 16:9 screen instead of stretching it. The rule goes in
  # through `hyprctl eval` and survives a reload via hyprland.lua's runtime-state
  # hooks. Fallback: `wl-mirror --fullscreen-output <output> -s fit eDP-1`.
  presentScript = pkgs.writeShellApplication {
    name = "present";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.hyprland # hyprctl
      pkgs.jq
      pkgs.libnotify
    ];
    text = ''
      builtin_panel="${host.panel.output}"

      say() { echo "$1"; notify-send -a present "Present" "$1"; }

      # A mirroring output is missing from the plain listing, so candidates are
      # the plain (live) outputs plus whatever `monitors all` shows mirroring.
      monitors=$(hyprctl monitors all -j) || { say "hyprctl unavailable"; exit 1; }
      live=$(hyprctl monitors -j) || { say "hyprctl unavailable"; exit 1; }

      # The one attached external display, or $2 when there are several:
      # mirroring the wrong one mid-talk is worse than refusing.
      target="''${2:-}"
      if [ -z "$target" ]; then
        candidates=$(jq -rn --arg b "$builtin_panel" \
          --argjson all "$monitors" --argjson live "$live" \
          '[$live[].name] + [$all[] | select(.mirrorOf != "none") | .name]
           | unique | .[] | select(. != $b)')
        count=$(printf '%s' "$candidates" | grep -c . || true)
        case "$count" in
          0) say "No external display connected"; exit 1 ;;
          1) target="$candidates" ;;
          *) say "Several external displays -- pick one: $(echo "$candidates" | tr '\n' ' ')"; exit 1 ;;
        esac
      fi

      mirror_of=$(printf '%s' "$monitors" | jq -r --arg t "$target" \
        '.[] | select(.name == $t) | .mirrorOf')
      [ -n "$mirror_of" ] || { say "No such display: $target"; exit 1; }

      # JSON mirrorOf is "none" or the source monitor's *id*, not its name, so
      # only the "none" test is meaningful.
      case "''${1:-toggle}" in
        on)     want=mirror ;;
        off)    want=extend ;;
        toggle) if [ "$mirror_of" = "none" ]; then want=mirror; else want=extend; fi ;;
        status)
          if [ "$mirror_of" = "none" ]; then
            echo "$target: extended"
          else
            src=$(printf '%s' "$monitors" | jq -r --arg m "$mirror_of" \
              '.[] | select((.id | tostring) == $m) | .name')
            echo "$target: mirroring ''${src:-monitor $mirror_of}"
          fi
          exit 0
          ;;
        *) echo "usage: present [toggle|on|off|status] [output]" >&2; exit 1 ;;
      esac

      if [ "$want" = mirror ]; then
        source="$builtin_panel"
      else
        source=""  # empty string is how setMirror() is told to unmirror
      fi

      # A name-keyed rule outranks hyprland.lua's "" wildcard, so it restates
      # mode/position/scale (left off, scale falls back to "auto").
      hyprctl eval "hl.monitor({ output = \"$target\", mode = \"preferred\", position = \"auto\", scale = \"1\", mirror = \"$source\" })" >/dev/null

      if [ "$want" = mirror ]; then
        say "Mirroring $builtin_panel to $target"
      else
        say "Mirror off -- $target extended"
      fi
    '';
  };
in
{
  imports = [
    ./theming.nix
    ./kanshi.nix
    ./wl-kbptr
    ./share-picker
    inputs.wl-find.homeManagerModules.default
  ];

  # Find text on the focused output and click it (Super+/; Super+Shift+/ for
  # every output; github:Danielhp95/wl-find).
  # The module keeps its find bar loaded as wl-find-bar.service. QML colours
  # take an alpha byte first: #AARRGGBB.
  programs.wl-find = {
    enable = true;
    package = inputs.wl-find.packages.${pkgs.stdenv.hostPlatform.system}.default.override {
      # The patched one from pkgs/overlay.nix, for its hint tags.
      inherit (pkgs) wl-kbptr;
      font = f.mono;
      colors = {
        # wl-kbptr's dim (mode_floating.unselectable_bg_color), so its hints
        # take over without a change of shade.
        dim = "#66${c.bgDeep}";
        bg = "#${c.bg}";
        border = "#${c.border}";
        accent = "#${c.accent}";
        accentDim = "#${c.accentDim}";
        fg = "#${c.fg}";
        fgDim = "#${c.fgDim}";
        error = "#${c.error}";
      };
    };
  };
  wayland.windowManager.hyprland = {
    enable = true;
    # Explicit: with home.stateVersion < 26.05 the default is hyprlang.
    configType = "lua";
    extraConfig = builtins.readFile ./hyprland.lua;
    # Each `_var` becomes a Lua local ahead of extraConfig:
    # `local palette = { accent = "rgb(e08060)", ... }`, `fonts`, `host`, `bin`.
    settings = {
      palette._var = lib.mapAttrs (_: hex: "rgb(${hex})") c.slots;
      fonts._var = { inherit (f) mono; };
      # What the file needs to know about this machine (hosts/<host>/facts.nix).
      host._var = host // {
        icc = "${config.xdg.dataHome}/icc/TPLCD_41BE_HDR.icm";
      };
      # The scripts its binds run, by store path: a name that no longer exists
      # fails the evaluation instead of leaving a dead bind.
      bin._var = {
        ocr = lib.getExe ocrScript;
        find = lib.getExe config.programs.wl-find.package;
        present = lib.getExe presentScript;
        volume = lib.getExe pkgs.volume-all-sinks;
        wiremix = lib.getExe pkgs.wiremix;
        # -nocpp: no cpp on PATH, and the file has no directives.
        xrdb = "${lib.getExe pkgs.xrdb} -nocpp -merge ${config.xresources.path}";
        yazi = lib.getExe config.programs.yazi.package;
      };
    };
    plugins = [ pkgs.hy3 ];
    # On start the module exports the environment and restarts
    # hyprland-session.target. Stopping it also stops graphical-session.target
    # (PropagatesStopTo), so session daemons need WantedBy=graphical-session.target
    # to come back; a PartOf= unit started by hand stays down.
    systemd = {
      variables = [ "--all" ];
      enableXdgAutostart = true;
    };
  };

  # X11 clients draw 1:1 under hyprland.lua's force_zero_scaling, so they are
  # told the panel's scale themselves. Xft.dpi reaches Qt, Electron, Java, Tk
  # and plain Xft; X11 GTK takes its scale from XSETTINGS. Not GDK_SCALE: X11 GTK
  # also reads Xft.dpi as its font DPI, and with GDK_SCALE set it ignores
  # Gdk/UnscaledDPI, so text would be doubled twice (gdk/x11/xsettings-client.c).
  # Wayland clients read neither. One value for every output: X11 apps are 2x on
  # a 1x external monitor too. hyprland.lua merges the file at start (bin.xrdb).
  xresources.properties."Xft.dpi" = 96 * host.panel.scale;
  services.xsettingsd = {
    enable = true;
    settings = {
      "Gdk/WindowScalingFactor" = host.panel.scale;
      "Gdk/UnscaledDPI" = 96 * 1024;
      "Xft/DPI" = 96 * host.panel.scale * 1024;
    };
  };

  # Polkit auth prompts; the module's unit is WantedBy=graphical-session.target.
  services.hyprpolkitagent.enable = true;

  home.packages = with pkgs; [
    libnotify

    wdisplays # manage display positioning
    wl-clipboard
    wl-mirror

    ocrScript
    presentScript

    slurp # the palette-coloured wrapper from the let block
    grim # xdg-desktop-portal-hyprland's screenshots look for it on PATH

    wlrctl # clicks in hyprland.lua's mouse-cursor submap
  ];

  # wl-present (wl-mirror) needs a dmenu for `set-scaling` and `custom`, and none
  # of the ones it probes is installed; it calls `$DMENU -p "<prompt>"`.
  home.sessionVariables.WL_PRESENT_DMENU = "vicinae dmenu";

  # Lenovo's ICC profile for the panel (BOE NE160QAM-N62, P3-class), used by
  # hyprland.lua's rule for the built-in panel; colord and other ICC-aware apps
  # look here too.
  xdg.dataFile."icc/TPLCD_41BE_HDR.icm".source = ./icc/TPLCD_41BE_HDR.icm;
}
