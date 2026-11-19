# yazi as the desktop's file dialog.
{ pkgs, ... }:
{
  # yazi as the file dialog of every app that asks the desktop portal for one
  # (the system side is xdg.portal in nixos/desktop.nix). The portal backend
  # runs file-chooser.nu, which opens yazi in a floating kitty: Enter on a file
  # picks it, q cancels. Choosing a folder, q inside it picks it (q writes
  # yazi's cwd file) and Q cancels. For a save, the suggested file is created
  # as a placeholder and hovered; move or rename it to save elsewhere, after which
  # Enter and q both save. Enter on any other file asks before the app
  # overwrites it.
  xdg.configFile."xdg-desktop-portal-termfilechooser/config".text = ''
    [filechooser]
    cmd=${pkgs.writers.writeNu "yazi-file-chooser" (builtins.readFile ./file-chooser.nu)}
    default_dir=$HOME
    ; A save starts in the folder of the last successful save, never where the
    ; app suggests (default_dir until there is one). Kept across restarts in
    ; $XDG_STATE_HOME/xdg-desktop-portal-termfilechooser/last_dir; opens and
    ; cancels leave it alone, and opens still start where the app suggests.
    save_mode=last
    ; Since 1.5.0 the backend appends TERMCMD to the script's six arguments.
    ; file-chooser.nu opens its own kitty and ignores them; empty appends
    ; nothing (unset means `kitty --title termfilechooser`).
    env=TERMCMD=
  '';

  # GTK apps draw their own file dialog unless told to ask the portal
  # (GTK_USE_PORTAL is GTK3's switch, GDK_DEBUG=portals GTK4's). It also sends
  # their "open this link" through the portal. Read at login. Qt apps are not
  # reached: they get GTK3's own dialog (QT_QPA_PLATFORMTHEME, in
  # ../hyprland/theming.nix), and only Qt's portal theme would ask instead.
  home.sessionVariables = {
    GTK_USE_PORTAL = "1";
    GDK_DEBUG = "portals";
  };
}
