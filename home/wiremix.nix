# wiremix, the TUI mixer Super+Shift+A opens (hyprland.lua).
{
  programs.wiremix = {
    enable = true;
    # wiremix appends these to its built-in filters (which hide its own and
    # pavucontrol's capture streams). This one matches pavucontrol's
    # "Applications" view on Playback and Recording: the EQ and mic filter
    # chains (hosts/lenovo/audio-eq) and the BlueZ loopback each own a virtual
    # stream, and those hide here. Spotify and other app streams carry no
    # node.virtual. The EQ sinks are Audio/Sink, not streams, so they stay
    # listed on Output Devices as playback targets.
    settings.filters = [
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
}
