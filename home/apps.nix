# Desktop applications that need no configuration of their own here.
{ pkgs, ... }:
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
    tork # terminal torrent search and download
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
