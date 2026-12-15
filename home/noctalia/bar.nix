# The bar and its widgets.
{ lib, pkgs, ... }:
let
  volume = lib.getExe pkgs.volume-all-sinks;
in
{
  home.packages = [ pkgs.volume-all-sinks ];

  programs.noctalia.settings = {
    # Floating pills: a transparent bar (its shadow scales with
    # background_opacity, so it has none) with every widget in its own
    # capsule. Must be named "default" to replace the built-in bar; any other
    # name adds a second one.
    bar.default = {
      position = "top";
      thickness = 36;
      background_opacity = 0.0;
      # No protocol blur behind the bar: the pills are opaque, and the gaps
      # between them stay clear. noctalia asks the compositor to blur the
      # whole bar rect (ext-background-effect-v1), which Hyprland's layer
      # rules can't switch off; this drops the request itself (5.2.1).
      # https://docs.noctalia.dev/noctalia/bar/ ("compositor_blur")
      compositor_blur = false;
      radius = 18;
      margin_ends = 8; # inset from each end of the bar
      # margin_edge: gap above; margin_opposite_edge: gap below, taken from
      # the reserved space. 6/0 sat a pixel low.
      margin_edge = 5;
      margin_opposite_edge = 1;
      padding = 12;
      widget_spacing = 8;
      shadow = true;
      capsule = true;
      capsule_fill = "surface_container";
      capsule_opacity = 1.0;
      # Glyphs in the accent, labels stay on_surface: the palette's one spark
      # on every pill, not only the focused workspace.
      icon_color = "primary";
      # Fraction of bar thickness (default 0.76); the pills are the whole bar.
      capsule_thickness = 0.88;

      # One pill per widget, except the capsule_groups below.
      start = [
        "group:clockweather"
      ];
      center = [
        "privacy"
        "workspaces"
        "dart"
      ];
      end = [
        "group:tray"
        "group:volbright"
        "group:sysmon"
      ];

      capsule_group = [
        {
          id = "clockweather";
          members = [
            "clock"
            "weather"
          ];
          fill = "surface_container";
        }
        {
          id = "tray";
          members = [
            "tray"
            "tailnet"
            "notifications"
          ];
          fill = "surface_container";
        }
        {
          id = "volbright";
          members = [
            "usb" # hides itself while no drive is plugged in
            "bluetooth"
            "volume"
            "brightness"
          ];
          fill = "surface_container";
        }
        {
          id = "sysmon";
          members = [
            "sysmon"
            "ram"
            "battery"
          ];
          fill = "surface_container";
        }
      ];
    };

    widget = {
      # Names (nerdfont glyphs, set in hyprland.lua) instead of numbers.
      workspaces = {
        label_source = "name";
        show_labels = true;
        # Other monitors' active workspaces fall back to occupied_color.
        focused_output_only = true;
        # `monitors` stays unset: each bar lists only its own monitor's
        # workspaces. No pill for a workspace with no windows.
        hide_when_empty = true;
      };

      # Never set `anchor` here (the settings GUI can save one): an anchored
      # widget splits off the clockweather pill.
      clock = {
        format = "{:%H:%M %a, %b %d}";
        tooltip_format = "{:%A, %B %d, %Y}";
      };

      weather = {
        show_temperature = true;
        show_condition = true;
      };

      # Scrolling steps every output (volume-all-sinks); the label and clicks
      # still follow the default sink.
      # Warning states in secondary (gold), the palette's warning colour; the
      # default "error" is for failures.
      volume = {
        mute_color = "secondary";
        actions.scroll_up = "exec ${volume} 5%+";
        actions.scroll_down = "exec ${volume} 5%-";
      };

      sysmon = {
        stat = "cpu_usage";
        highlight_color = "secondary";
      };

      ram = {
        type = "sysmon";
        stat = "ram_pct";
        highlight_color = "secondary";
      };

      battery.warning_color = "secondary";

      # No dGPU load/VRAM widgets: an NVML session is a live handle on the
      # card and keeps it out of D3cold (hyprland.lua's GPU selection), and
      # noctalia drops that session only when nothing displays GPU stats.

      bluetooth = {
        show_label = true;
        hide_when_no_connected_device = false;
      };

      tray = {
        hide_passive = true;
        drawer = true;
        pinned = [
          "Fcitx"
          "Slack_status_icon_1"
          "org.twosheds.iwgtk"
        ];
      };

      # Mic / camera / screencast indicator; the screen recorder and xdph
      # screencasts show no other sign.
      privacy = {
        hide_inactive = true;
      };

      # Aliases: a bare "dart" in the bar lanes resolves through these to the
      # plugin's widget entry.
      dart = {
        type = "dani/dart:widget";
      };

      tailnet = {
        type = "rylos/tailnet:bar";
      };

      claude_sessions = {
        type = "lfdominguez/claude-sessions:bar";
      };

      usb = {
        type = "rylos/usb-manager:bar";
      };
    };
  };
}
