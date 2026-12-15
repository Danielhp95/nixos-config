# Virtual webcam "Window Cam" at /dev/video10, fed one window by `window-cam`
# (window-cam.py: the share picker picks the window, GStreamer copies it in).
{ config, pkgs, ... }:
let
  gstPlugins = [
    pkgs.gst_all_1.gstreamer.out # coreelements (capsfilter): the path replaces the default
    pkgs.gst_all_1.gst-plugins-base # videoconvert, videoscale, videorate
    pkgs.gst_all_1.gst-plugins-good # v4l2sink
    pkgs.pipewire # pipewiresrc
  ];

  script = pkgs.writers.writePython3Bin "window-cam" {
    libraries = [ pkgs.python3Packages.pygobject3 ];
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ./window-cam.py);

  window-cam = pkgs.symlinkJoin {
    name = "window-cam";
    paths = [ script ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    meta.mainProgram = "window-cam";
    postBuild = ''
      wrapProgram $out/bin/window-cam \
        --prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.gst_all_1.gstreamer ]} \
        --set GST_PLUGIN_SYSTEM_PATH_1_0 ${pkgs.lib.makeSearchPath "lib/gstreamer-1.0" gstPlugins} \
        --prefix GI_TYPELIB_PATH : ${pkgs.lib.makeSearchPath "lib/girepository-1.0" [ pkgs.glib.out ]}
    '';
  };
in
{
  # exclusive_caps=1 or Chromium-based apps don't list it as a camera.
  boot.extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];
  boot.kernelModules = [ "v4l2loopback" ];
  boot.extraModprobeConfig = ''
    options v4l2loopback devices=1 video_nr=10 card_label="Window Cam" exclusive_caps=1
  '';

  environment.systemPackages = [ window-cam ];
}
