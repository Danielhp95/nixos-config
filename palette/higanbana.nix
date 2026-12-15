# Higanbana: the red spider lily, the flower of the dead, as Silent Hill f
# paints it (wallpapers/silent_hill_f_dead_parents_hinato.jpg), with the rust
# of the older games' Otherworld brought back. Dried blood on rusted iron: a
# red-brown ground, rust in every frame, ash-pale text, and one fresh red.
#
# The accent is blood, not coral. At Ember's 6.3:1 the reddest colour a dark
# ground allows is a coral-scarlet, so the accent sits at 5.4:1, about as
# bright as a red gets before it turns salmon. Text and surfaces keep Ember's
# and Tokyo Night Violet's ratios.
#
# The shape is fixed by ./lib.nix, which rejects a missing, misspelt or
# malformed entry. Colours are bare lowercase hex.
let
  dark = {
    # Surfaces, darkest to lightest: dried blood turning to rust as it
    # lightens (hue 30 at bg, 42 at divider), so borders, dividers and
    # kitty's selection are the rusted frame.
    bgDeep = "0c0201";
    bg = "200c09";
    bgAlt = "2d1611";
    surface = "361b15";
    border = "48261b";
    divider = "683b29";

    # Text: ash, a grey with the warmth of old bone, fading to rust-grey.
    # Never pink: pink text reads as healthy skin.
    fg = "cec9c3";
    fgSoft = "b2a9a3";
    fgDim = "9a8b85";
    muted = "76615c";

    # The blood, freshest to oldest: fresh, blood, clotted, rust. The
    # starship path pill and the tmux trail walk down it. accentBright is a
    # lightness step, so colour-blind eyes keep it.
    accent = "fa4748";
    accentBright = "ff676c";
    accentDim = "da353c";
    ash = "9a4728"; # rust: ramp tails (tmux/starship); decorative only — 3:1 on bg

    # One semantic slot each (see ember.nix), cold or corroded against the
    # warm ground: olive moss, gold tallow, steel the navy of Hinako's
    # uniform, mauve a bruise, sage verdigris. error is the rot, the diseased
    # pink of the flower rot's flesh: 12.4 dE from the accent (Ember's coral
    # and red: 9.4), so a failure never reads as one more red accent.
    olive = "8c9c65";
    gold = "cda86d";
    steel = "7a98c2";
    mauve = "9572aa";
    sage = "75b0a4";
    error = "e159a2";

    # Bright ANSI companions.
    oliveBright = "a8bc7a";
    goldBright = "e5bf7d";
    steelBright = "8dadda";
    mauveBright = "b58ecd";
    sageBright = "8bcec0";
  };

  # Rust-stained paper, dried-blood ink and a blood-red seal: the same hue in
  # every role, darker. Used by noctalia, vicinae and GTK4's light mode; no
  # terminal uses it.
  light = {
    bgDeep = "eee0dc";
    bg = "f8efeb";
    bgAlt = "f0e5e0";
    surface = "e8d8d3";
    border = "d8c2bc";
    divider = "c5a9a3";

    fg = "36211e";
    fgSoft = "57403c";
    fgDim = "765f5a";
    muted = "937d76";

    accent = "c8212a";
    accentBright = "a8001d";
    accentDim = "e0796d";
    ash = "b05b39";

    olive = "57662c";
    gold = "896518";
    steel = "426496";
    mauve = "764c8e";
    sage = "2a6c61";
    error = "a22071";

    oliveBright = "435116";
    goldBright = "6f4f00";
    steelBright = "2f4f80";
    mauveBright = "5f3676";
    sageBright = "0c564c";
  };
in
{
  inherit dark light;

  # The 16 ANSI colours, where they are not ./lib.nix's ansiDefaults. Ember's
  # way: the terminal's red IS the accent, and the rot-pink error has no slot,
  # so a program that prints its errors in red prints them in blood.
  ansi = {
    red = "accent";
    brightRed = "accentBright";
  };

  # Colours outside the 25 slots, each with one or two consumers.
  extra = {
    # noctalia's error role (urgent workspaces, notification badges): the rot
    # pushed brighter, so an urgent pill stands out of a red bar.
    urgent = {
      dark = "ed73a9";
      light = "error";
    };
    # vicinae's orange accent and danvim's constants and numbers: rusted
    # copper, the one rust light enough to be text.
    orange = {
      dark = "d28257";
      light = "a8461a";
    };
    # danvim's types and specials: the Fox Mask's blue lantern, the one cold
    # light in the Dark Shrine.
    cyan = "80c6ee";
    # The start page's fog veil: a haze of rust and blood.
    fog = "cdb0aa";
    # The Claude statusline's high / xhigh / max effort pills, after
    # accentDim and accent: hot scarlet, pure red, deep crimson. All three
    # stay clear of the rot-pink error.
    heat = [
      "ff5441"
      "ff2831"
      "fa0042"
    ];
    # The start page's five-stop grade for the painting: blood-black, dried
    # blood, rust, rusted flesh, bone. The last stop stays darker than fg.
    artRamp = [
      "100403"
      "391411"
      "7a3623"
      "a7715e"
      "ceb5a7"
    ];
  };

  # Which name plays which part, stated once for both halves.
  roles = {
    # role -> ANSI colour name (IPython, prompt_toolkit, glamour): Ember's
    # table, since the ANSI slots are Ember's.
    ansi = {
      accent = "red";
      accentBright = "brightRed";
      definition = "red";
      failure = "brightRed"; # error has no slot; bright red is the nearest
      structure = "magenta";
      metadata = "blue";
      emphasis = "yellow";
      value = "cyan";
      string = "green";
    };

    # hue name -> slot name (vicinae accents; its orange is extra.orange).
    hues = {
      red = "accent";
      yellow = "gold";
      green = "olive";
      cyan = "sage";
      blue = "steel";
      purple = "mauve";
      magenta = "mauve";
    };

    # tmux copy mode. The current match is the brighter fill; not the accent,
    # which tmux's mark already uses.
    search = {
      match = "sage";
      current = "gold";
    };
  };

  # Everything that is not a colour.
  meta = {
    name = "Higanbana";
    description = "Dried blood on rusted iron, with one fresh red";
    light.description = "Rust-stained paper with dried-blood ink";
    gtk = {
      package = pkgs: pkgs.adw-gtk3;
      name = "adw-gtk3-dark";
      # See tokyo-night-violet.nix: libadwaita's own sheet must not be shadowed,
      # and every adw-gtk3 colour is a named-colour reference.
      gtk4Import = false;
      paletteCss = {
        gtk3 = true;
        gtk4 = true;
      };
    };
    # Only seen where ~/.config/gtk-4.0/gtk.css is not read.
    adwaitaAccent = "red";
    # Ember's pointer with the amber swapped for the blood red (./bibata.nix).
    cursor = rec {
      package =
        pkgs:
        pkgs.callPackage ./bibata.nix { } {
          inherit name;
          body = dark.accent;
          outline = "ffffff";
          watch = dark.bg;
        };
      name = "Bibata-Modern-Blood";
      size = 20;
    };
    icons = {
      # Folders in the nearest of papirus-folders' named colours to accent.
      package = pkgs: pkgs.papirus-icon-theme.override { color = "red"; };
      name = "Papirus";
    };
    # tokyonight is danvim's palette-driven base: every colour in the buffer
    # comes from the slots above (danvim's theme/tokyonight.lua).
    nvim.family = "tokyonight";
    # kitty's cursor trail: a smear of blood, drying to rust at the edge.
    trail = {
      fill = "accent";
      rim = "ash";
    };
  };
}
