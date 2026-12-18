{
  lib,
  pkgs,
  inputs,
  theme,
  config,
  ...
}:
# Handy, offline speech-to-text, routed into Claude Code sessions by
# handy-router (~/Projects/handy_router), with claude-sessions
# (~/Projects/claude_sessions), the session switcher it is built on. Both are
# flake inputs with home-manager modules; what each key does, the popup, the
# nvim editor and the cleanup hook are described in handy-router's module
# (nix/module.nix) and READMEs. Handy's own settings (model, toggle mode, no
# built-in shortcuts, the External Script paste method) are app state:
# docs/manual-steps.md.
#
# Keys (home/hyprland/hyprland.lua):
#   Ctrl+Shift+Space   handy-router chord: dictate (Space: focused window;
#                      1..9: a pinned session; p: the session picker; a: pin)
#   Ctrl+Shift+A       claude-sessions switch: jump to a session
#
# Dev mode: uncomment a devCheckout and switch once; from then on edits in
# that checkout are live (restart handy-router-popup / claude-sessions-picker
# for QML). `handy-router --version` / `claude-sessions --version` say which
# code runs.
let
  colours = {
    inherit (theme.hash)
      bg
      bgAlt
      border
      fg
      fgDim
      accent
      gold
      sage
      error
      ;
    font = theme.fonts.ui;
  };
in
{
  imports = [
    inputs.handy-router.homeManagerModules.default
    inputs.handy.homeManagerModules.default
  ];

  programs.handy-router = {
    enable = true;
    # Patched by the module (the live text, for the popup).
    handyPackage = inputs.handy.packages.${pkgs.stdenv.hostPlatform.system}.handy;
    theme = colours;
    # devCheckout = "/home/dani/Projects/handy_router";
  };

  programs.claude-sessions = {
    theme = colours;
    # devCheckout = "/home/dani/Projects/claude_sessions";
  };

  # handy.service, with the graphical session: back after a crash, not after
  # Quit in its tray menu (Restart=on-failure, and that exits 0).
  services.handy = {
    enable = true;
    package = config.programs.handy-router.finalHandyPackage;
  };
  # The module passes no flag, and Handy's own start_hidden setting counts only
  # while its tray icon is on.
  systemd.user.services.handy.Service = {
    ExecStart = lib.mkForce "${config.services.handy.package}/bin/handy --start-hidden";
    # Handy's windows (WebKit) draw with Mesa on the iGPU. Left to itself,
    # libglvnd tries NVIDIA's EGL first, and when that driver hung (2026-12-15,
    # after a hibernate that was rolled back) the windows hung with it. The
    # transcription worker's Vulkan doesn't go by this: it still uses the dGPU.
    Environment = [
      "__EGL_VENDOR_LIBRARY_FILENAMES=/run/opengl-driver/share/glvnd/egl_vendor.d/50_mesa.json"
    ];
    # A process stuck in the driver outlives SIGKILL: don't wait 90 s for it.
    TimeoutStopSec = 10;
  };
}
