# Which plugins run, their settings, and what they need on PATH.
{
  config,
  pkgs,
  host,
  ...
}:
{
  home.packages = [
    # logcli, for `dart logs` (the dart plugin's Logs button).
    pkgs.grafana-loki
    # `xdg-user-dir`, which rylos/tailnet asks for its Taildrop directory,
    # comes with xdg.userDirs (../default-applications.nix).
  ];

  # The local DART plugin, linked out of the live checkout so edits to
  # ./dart-plugin hot-reload in the running shell without a rebuild.
  xdg.dataFile."noctalia/plugins/dart".source =
    config.lib.file.mkOutOfStoreSymlink "${host.checkout}/home/noctalia/dart-plugin";

  programs.noctalia.settings = {
    # No git fetch of the plugin sources at every login (it stalled offline);
    # update from the plugin manager instead.
    plugins.auto_update = "none";
    # Opt-in per id. settings.toml can shadow this whole list, and community
    # plugins must not be updated with a bare `git fetch`:
    # docs/manual-steps.md ("After a switch").
    plugins.enabled = [
      "dani/dart"

      # Keybinds read from the running compositor via hyprctl; plugins that
      # parse hyprland.conf can't read the lua config.
      "kenn/keybind-cheatsheet"

      # Tailscale state, peers (copy IP/name), exit nodes; also a `tn`
      # launcher prefix. Needs tailscale and ssh from the system profile.
      "rylos/tailnet"

      # gpu-screen-recorder front end, no bar widget: Super+Shift+R
      # (hyprland.lua) and the control-center tile drive it.
      "noctalia/screen_recorder"

      # Live Claude Code sessions (working / waiting on you) and plan limits;
      # a click jumps to the session's tmux pane. Reads ~/.claude/sessions
      # every 2 s and only the transcript tail, unlike the dropped
      # jrohland/claudecode's 31-day scan. Plan limits: api.anthropic.com
      # with Claude Code's own OAuth token, at most every 5 min.
      "lfdominguez/claude-sessions"

      # Drives through udisks2 (nixos/desktop.nix): a bar glyph while one is
      # plugged in, right click unmounts, locks and powers off every drive.
      "rylos/usb-manager"
    ];

    # The recording lands on the clipboard as a file:// URI, which pastes as
    # the file into apps (not into terminals).
    plugin_settings."noctalia/screen_recorder".copy_to_clipboard = true;
  };
}
