# Players and viewers, and what feeds or controls them.
{
  pkgs,
  lib,
  theme,
  ...
}:
let
  # Bare hex (no leading '#'), the palette's native form.
  pal = theme;
  inherit (theme.colour) argb;

  # Geeqie's Plugins > Make GIF: the selected pictures, in Geeqie's order, as
  # one animated GIF beside the first of them. Asks for the frame delay, the
  # longest side and whether to loop.
  makeGif = pkgs.writers.writeNu "geeqie-make-gif" ''
    def notify [body: string] {
      ^${lib.getExe pkgs.libnotify} --app-name Geeqie --icon geeqie "Make GIF" $body
    }

    def main [...files: string] {
      if ($files | length) < 2 {
        notify "Select two or more pictures first."
        return
      }
      let form = (^${lib.getExe pkgs.yad} --form --title "Make GIF" --window-icon geeqie
        --text $"($files | length) frames"
        --field "Frame delay (ms):NUM" "500!20..10000!10"
        --field "Longest side (px):NUM" "1080!64..4096!16"
        --field "Loop forever:CHK" "TRUE" | complete)
      if $form.exit_code != 0 { return }
      let v = ($form.stdout | str trim | split row "|")
      let centis = ($v.0 | str replace "," "." | into float | $in / 10 | math round)
      let side = ($v.1 | str replace "," "." | into float | math round)
      let loops = (if $v.2 == "TRUE" { 0 } else { 1 })

      let first = ($files | first | path parse)
      let stamp = (date now | format date "%Y%m%d-%H%M%S")
      let out = ($first | update stem $"($first.stem)-($stamp)" | update extension "gif" | path join)

      # Every frame fits inside the first one's size, centred on black, so a
      # portrait frame among landscape ones is letterboxed, not cropped.
      let magick = "${lib.getExe' pkgs.imagemagick "magick"}"
      let fit = $"($side)x($side)>"
      let box = (^$magick ($files | first) -auto-orient -resize $fit -format "%wx%h" info: | str trim)
      let r = (^$magick -delay $centis -loop $loops ...$files -auto-orient -resize $fit
        -resize $"($box)>" -gravity center -background black -extent $box
        -layers Optimize $out | complete)
      if $r.exit_code == 0 {
        notify $"Saved ($out | path basename)"
      } else {
        notify $"Failed: ($r.stderr | str trim | lines | last)"
      }
    }
  '';
in
{
  programs.mpv = {
    enable = true;
    config = {
      # OSD only: subtitles are content and keep their own colours, and the
      # bars around the video stay mpv's default black.
      # Colours are AARRGGBB (colour.argb).
      osd-color = argb "FF" pal.fg;
      osd-outline-color = argb "FF" pal.bgDeep;
      osd-back-color = argb "AF" pal.bg;
      ytdl-format = "bestvideo+bestaudio";
      keep-open = true; # Don't close mpv when video is done
      # VA-API on the iGPU (iHD). Not auto-safe: that tries Vulkan video decode
      # first, which the iGPU's Mesa driver doesn't offer, and ffmpeg logs
      # "Device does not support the VK_KHR_video_decode_queue extension!" as
      # two red errors per file before mpv falls back to VA-API anyway.
      hwdec = "vaapi";
      # libplacebo defaults to the dGPU, but Hyprland composites on the iGPU
      # (AQ_DRM_DEVICES in hyprland.lua), so render there instead of copying
      # every frame across PCIe. The name is Mesa's for this iGPU.
      vulkan-device = "Intel(R) Graphics (ARL)";
    };
  };

  # A flat background instead of imv's default checkerboard, and an Ember
  # status line. imv takes bare hex, the palette's native form.
  programs.imv = {
    enable = true;
    settings.options = {
      background = pal.bgDeep;
      overlay_text_color = pal.fg;
      overlay_background_color = pal.bg;
      overlay_background_alpha = "e0";
    };
  };

  # Plugins Geeqie lists under Plugins and in its context menu (%F = the
  # selection), next to the ones it ships.
  xdg.dataFile."geeqie/applications/make-gif.desktop".text = ''
    [Desktop Entry]
    Version=1.0
    Type=Application
    Name=Make GIF
    Comment=Animate the selected pictures into one GIF
    Exec=${makeGif} %F
    Icon=geeqie
    Categories=X-Geeqie;Graphics;
    OnlyShowIn=X-Geeqie;
  '';

  # Bluetooth headset buttons control MPRIS playback.
  services.mpris-proxy.enable = true;

  home.packages = [
    pkgs.ffmpeg # also what yazi's mediainfo previewer shells out to
    pkgs.yt-dlp
    pkgs.gthumb # Viewer for multiple images
    pkgs.geeqie # Image viewer and organiser: fast culling, side-by-side compare
    pkgs.playerctl # MPRIS media control, used by hyprland media-key binds
    # Client for the Navidrome server. The server and its login are added in
    # the app and stay in ~/.config/feishin; nothing of them belongs here.
    pkgs.feishin
    # spotify comes from ./spotify.nix; a plain pkgs.spotify would shadow it.
  ];
}
