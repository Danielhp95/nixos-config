# wiremix, the TUI mixer Super+Shift+A opens (hyprland.lua).
{ theme, pkgs, ... }:
let
  p = theme.hash;

  # wiremix's own default theme names ANSI colours (LightCyan, LightBlue,
  # LightGreen, Red), so it would follow the terminal, but its hues are its
  # own: a cyan selector, and an overload in red, which is the accent here.
  # This theme picks slots instead. Unlisted styles stay the default theme's
  # `{ }` (the terminal's fg on its bg). Theme keys are checked: a misspelt
  # one stops wiremix at start ("unknown field"), so re-check them against
  # the upstream wiremix.toml after a bump.
  palette = {
    # The selection, as in btop and zathura: the accent, filled where the
    # whole row is the choice (a dropdown), drawn where it is a marker.
    selector.fg = p.accent;
    tab.fg = p.fgDim;
    tab_selected = {
      fg = p.accent;
      add_modifier = "BOLD";
    };
    tab_marker.fg = p.accent;
    dropdown_selected = {
      fg = p.bg;
      bg = p.accent;
    };

    # The ◇ marking the default device (Output/Input Devices) and the default
    # endpoint (Playback/Recording); secondary text dims.
    default_device.fg = p.gold;
    default_stream.fg = p.gold;
    node_target.fg = p.fgDim;
    config_profile.fg = p.fgDim;
    dropdown_icon.fg = p.fgDim;

    # Volume is the slider the user sets: the accent, as noctalia's volume
    # OSD and bar slider (material primary). Peaks blend cell by cell from
    # steel at the quiet end to goldBright at 0 dB (meter_active_end comes
    # from ./meter-gradient.patch; the blend follows the level, so quiet
    # sound stays steel), then error past 0 dB (never the accent, so a clip
    # stands apart from the volume bar beside it). Slots, not hues: Ember's
    # steel is magma, so there the meter is a growing flame; other palettes
    # get whatever their steel and goldBright are.
    volume_filled.fg = p.accent;
    volume_empty.fg = p.divider;
    meter_active.fg = p.steel;
    meter_active_end.fg = p.goldBright;
    meter_center_active.fg = p.steel;
    meter_overload.fg = p.error;
    meter_inactive.fg = p.border;
    meter_center_inactive.fg = p.border;

    # Frames and "more items" hints.
    dropdown_border.fg = p.divider;
    help_border.fg = p.divider;
    list_more.fg = p.muted;
    dropdown_more.fg = p.muted;
    help_more.fg = p.muted;
  };
in
{
  programs.wiremix = {
    enable = true;

    # The meter gradient (meter_active_end), not upstream.
    package = pkgs.wiremix.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./meter-gradient.patch ];
    });

    settings = {
      theme = theme.meta.slug;
      themes.${theme.meta.slug} = palette;

      # The default order, with Recording moved to the end.
      tabs = [
        "playback"
        "output"
        "input"
        "configuration"
        "recording"
      ];

      # The default tries the card's nick first, which names the speakers and
      # the headphone jack both "Built-in Audio".
      names.endpoint = [ "{node:node.description}" ];

      # wiremix appends these to its built-in filters (which hide its own and
      # pavucontrol's capture streams). This one matches pavucontrol's
      # "Applications" view on Playback and Recording: the EQ and mic filter
      # chains (hosts/lenovo/audio-eq) and the BlueZ loopback each own a
      # virtual stream, and those hide here. Spotify and other app streams
      # carry no node.virtual. The EQ sinks are Audio/Sink, not streams, so
      # they stay listed on Output Devices as playback targets.
      filters = [
        {
          matches = [
            {
              "media.class" = "~^Stream/";
              "node.virtual" = "true";
            }
          ];
        }
      ];
    };
  };
}
