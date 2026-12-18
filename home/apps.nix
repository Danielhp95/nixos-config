# Desktop applications that need no configuration of their own here.
{ pkgs, theme, ... }:
let
  # tork hardcodes 256-colour greens (internal/tui/styles.go) with no theme
  # setting, so its source is rewritten to the palette: dark half for dark
  # terminals, light half for light ones (lipgloss.AdaptiveColor).
  d = theme.hash;
  l = theme.light.hash;
  adaptive = light: dark: ''lipgloss.AdaptiveColor{Light: "${light}", Dark: "${dark}"}'';
  named = {
    colBrand = "accent";
    colBrand2 = "accentDim";
    colFg = "fg";
    colText = "fgSoft";
    colMuted = "muted";
    colFaint = "fgDim";
    colBorder = "border";
    colSel = "surface";
    colGreen = "olive";
    colAmber = "gold";
    colRose = "error";
    colBlue = "steel";
    colViolet = "mauve";
  };
  # The wordmark gradient, top to bottom: tork's original [light, dark]
  # indices and the slot that replaces each.
  gradient = [
    [
      "22"
      "157"
      "accentBright"
    ]
    [
      "28"
      "151"
      "accent"
    ]
    [
      "29"
      "114"
      "accent"
    ]
    [
      "35"
      "108"
      "accentDim"
    ]
    [
      "64"
      "72"
      "accentDim"
    ]
    [
      "65"
      "65"
      "ash"
    ]
  ];
  torkPatch =
    builtins.concatStringsSep "\n" (
      builtins.attrValues (
        builtins.mapAttrs (
          n: s:
          "sed -i -E 's|^(\\t${n} +=) lipgloss\\.AdaptiveColor\\{[^}]*\\}|\\1 ${adaptive l.${s} d.${s}}|' internal/tui/styles.go"
        ) named
      )
    )
    + "\n"
    + builtins.concatStringsSep "\n" (
      map (
        g:
        let
          s = builtins.elemAt g 2;
        in
        "sed -i 's|Light: \"${builtins.elemAt g 0}\", Dark: \"${builtins.elemAt g 1}\"|Light: \"${l.${s}}\", Dark: \"${d.${s}}\"|' internal/tui/styles.go"
      ) gradient
    );
in
{
  home.sessionVariables = {
    BROWSER = "firefox";
    TERMINAL = "kitty";
  };

  # The same choice for whatever follows the xdg-terminal-exec convention:
  # vicinae, and GLib when a GTK app starts a Terminal=true entry. Without it
  # vicinae takes the first terminal entry it finds, and kitty-open.desktop
  # (`kitty +open`) is one.
  xdg.terminal-exec = {
    enable = true;
    settings.default = [ "kitty.desktop" ];
  };

  home.packages = with pkgs; [
    ### Communication
    slack

    telegram-desktop
    # Mail and calendar; the mailto: handler (./default-applications.nix).
    # penguin-mail

    # For the launcher entry; services.nextcloud-client below runs the client.
    nextcloud-client

    # From this nixpkgs, not an older one: an app on an older glibc than the
    # system's cannot load its Mesa, renders on the dGPU instead, and its NVIDIA
    # buffers abort Hyprland.
    discord

    ### Audio
    crosspipe # visual audio mixer
    pavucontrol
    # Meeting transcription and dictation. Captures the default sink's monitor
    # through PipeWire; auto-paste on Hyprland is wtype (bundled) or uinput
    # (nixos/desktop.nix).
    openwhispr

    gnome-weather
    # Its calendars live in evolution-data-server (nixos/desktop.nix).
    gnome-calendar
    # Where its accounts are added, in place of GNOME Settings.
    gnome-online-accounts-gtk
    adwaita-icon-theme # symbolic-icon fallback for GNOME apps (MoreWaita expects it)
    gparted
    # Its "Open in Terminal" entry comes from nixos/desktop.nix.
    nautilus
    (tork.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + torkPatch;
    })) # terminal torrent search and download
  ];

  # Started with the graphical session, in the tray.
  services.nextcloud-client = {
    enable = true;
    startInBackground = true;
  };
  # Masks the autostart entry the client writes for itself ("Launch on system
  # startup"): it starts a second client, which races the service at login.
  xdg.configFile."autostart/Nextcloud.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Nextcloud
    Hidden=true
  '';
}
