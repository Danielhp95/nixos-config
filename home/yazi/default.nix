{
  pkgs,
  lib,
  config,
  theme,
  ...
}:
let
  p = theme.hash;

  # https://github.com/yazi-rs/plugins — this pin MUST track nixpkgs' yazi
  # (26.9.1; this rev already follows yazi's unreleased API, behind fallbacks
  # that run clean on 26.9.1): the plugin API is versioned and a mismatch only
  # fails at runtime (e.g. yazi #4235's fetchers).
  officialPlugins = pkgs.fetchFromGitHub {
    owner = "yazi-rs";
    repo = "plugins";
    rev = "603fa36d554750a827bbdb3b4d5f779c5b066c38";
    hash = "sha256-DfcN2VU+8iQazgT9MXm2dj7742W5fhScSm1FEkd/5Tk=";
  };

  # piper.yazi's previewers (settings.plugin below) run these on the file.
  # A CSV as a table. --no-infer keeps every cell as written (nushell would
  # show 0.00847 as 0.01), --flexible takes the record `head` may cut short.
  # A file without rows is shown as it is: its table is the words "empty list",
  # even when there is a header line.
  csvTable = "let text = $in; let rows = $text | from csv --no-infer --flexible; if ($rows | is-empty) { $text } else { $rows | table --index false --width ($env.w | into int) }";
in
{
  imports = [
    ./file-chooser.nix
    ./file-manager.nix
  ];

  programs.yazi = {
    enable = true;
    # No cd-on-exit wrapper in any shell (zsh has `fm`). The
    # name stays pinned so HM's 26.05 default-change warning can't fire.
    shellWrapperName = "yy";
    enableZshIntegration = false;
    enableNushellIntegration = false;
    initLua = ./init.lua;
    plugins = {
      toggle-pane = "${officialPlugins}/toggle-pane.yazi";
      mount = "${officialPlugins}/mount.yazi";
      vcs-files = "${officialPlugins}/vcs-files.yazi";
      zoom = "${officialPlugins}/zoom.yazi";
      chmod = "${officialPlugins}/chmod.yazi";
      smart-enter = "${officialPlugins}/smart-enter.yazi";
      git = "${officialPlugins}/git.yazi";
      full-border = "${officialPlugins}/full-border.yazi";
      # Any shell command as a previewer: the notebook and CSV rules below
      piper = "${officialPlugins}/piper.yazi";
      # MIME type from the extension instead of file(1), on GVfs mounts only
      # (the fetcher rule below): reading the head of every file there is slow
      mime-ext = "${officialPlugins}/mime-ext.yazi";
      # Jump to a visible file by its label, like Vimium's link hints. Set up
      # from here, not in init.lua: the label colours are the palette's.
      easyjump = {
        package = pkgs.yaziPlugins.easyjump;
        setup = true;
        settings = {
          icon_fg = p.accent;
          # the first key of a two-key label, once typed
          first_key_fg = p.gold;
        };
      };
      # Local plugin: cd to sibling dirs of the parent from anywhere (K/J on parent pane)
      parent-arrow = ./parent-arrow;
      # Search with broot and reveal the pick (<c-f>)
      broot = ./broot;
      tv = pkgs.fetchFromGitHub {
        owner = "cap153";
        repo = "tv.yazi";
        rev = "b6b1f123bec3e0db59bc2e4dce929e116a5465a3";
        hash = "sha256-VIs8BYbXbXVSrlKpmYAhuahIiWR4PWzjKZvOm+J6TBk=";
      };
      compress = pkgs.fetchFromGitHub {
        owner = "KKV9";
        repo = "compress.yazi";
        rev = "80e5268ec74c7ac17d4d739e13a9958cba4c70d3";
        hash = "sha256-9cdA8D/TtwHcLqrtoyIixA0YJmTs+c8FSNrjxp8CYI0=";
      };
      # Copy and paste files through the Wayland clipboard (wl-clipboard comes
      # from ../hyprland); falls back to yazi's own yank/paste when it's empty.
      ucp = pkgs.fetchFromGitHub {
        owner = "simla33";
        repo = "ucp.yazi";
        rev = "5ef8203d9d061f57b444b2c031f3b6172b060a03";
        hash = "sha256-G6PiS+srbxNu30Vz9Q1k3thfuQySMuNpdtmwgf6CjQc=";
      };
      yamb = pkgs.fetchFromGitHub {
        owner = "h-hg";
        repo = "yamb.yazi";
        rev = "971b85862a1a2c5b8133da88b0dd4569adff296e";
        hash = "sha256-pbwKj4NuIiBMyuRVtbOYWBREZbyg1mKLoCWIAkxrygc=";
      };
      restore = pkgs.fetchFromGitHub {
        owner = "boydaihungst";
        repo = "restore.yazi";
        rev = "7bfcfcbda078b7e51d1ff9a62db9c654a3952fa4";
        hash = "sha256-pmyS1rU5C6U9LloGoDFB8s6GwoMqG1Jve5OFooI64tU=";
      };
      # Thumbnail + metadata preview (needs mediainfo, ffmpeg and imagemagick).
      # The repo's last commit: upstream deprecated it on 2026-09-08, as it did
      # restore.yazi and gvfs.yazi, with yazi 26.9.1 the newest it supports.
      mediainfo = pkgs.fetchFromGitHub {
        owner = "boydaihungst";
        repo = "mediainfo.yazi";
        rev = "f1cec0b43a6b5904e1638ad050f044c4eb1383da";
        hash = "sha256-p+wfTgQ4Td7Q/AIzsECzijam3NcPXxEPrpnUnT/028E=";
      };
      # Phones (MTP), cameras and network shares via GVfs; the system side is
      # services.gvfs and services.udisks2 in nixos/desktop.nix.
      gvfs = pkgs.fetchFromGitHub {
        owner = "boydaihungst";
        repo = "gvfs.yazi";
        rev = "ebdb87c9783d302a0129911c31c0ae3eb27a5c9f";
        hash = "sha256-0vW2LBv0r3N91wy5ajra8b0jPeLJ89iE0kP/meTVc7U=";
      };
    };
    keymap.mgr.prepend_keymap = import ./keymap.nix { inherit lib; };
    theme = import ./theme.nix { inherit lib p; };

    settings = {
      mgr = {
        linemode = "size";
      };
      # The preset's `open`, orphaned like its `play`: the app gets a session
      # of its own and outlives yazi's terminal (Super+Shift+Y's float, `fm`).
      # Text still goes to `edit`, $EDITOR in this terminal, back to yazi on
      # quit.
      opener.open = [
        {
          run = "xdg-open %s1";
          desc = "Open";
          for = "linux";
          orphan = true;
        }
      ];
      tasks = {
        # To render images past a given size
        image_bound = [
          10000
          10000
        ];
      };
      input = {
        cursor_blink = true;
      };
      plugin = {
        # git.yazi status signs next to filenames
        prepend_fetchers = [
          {
            url = "*";
            run = "git";
            group = "git";
          }
          {
            url = "*/";
            run = "git";
            group = "git";
          }
          # mime-ext.yazi for the files on GVfs mounts. Only the first match
          # of a group runs, and this one is ahead of the preset's file(1).
          {
            url = "/run/user/1000/gvfs/**/*";
            run = "mime-ext.local";
            prio = "high";
            group = "mime";
          }
        ];
        # mediainfo.yazi replaces the built-in image/video previewers. GVfs
        # mounts are too slow to preview from, so noop them first (first match
        # wins); an absolute path because env vars don't expand here (uid 1000).
        prepend_preloaders = [
          {
            url = "/run/user/1000/gvfs/**/*";
            run = "noop";
          }
          {
            mime = "{audio,video,image}/*";
            run = "mediainfo";
          }
        ];
        prepend_previewers = [
          # Keep folder listings working everywhere, incl. GVfs mounts
          {
            url = "*/";
            run = "folder";
          }
          {
            url = "/run/user/1000/gvfs/**/*";
            run = "noop";
          }
          # piper.yazi: "$1" is the file, $w the width of the preview pane.
          # Prose wraps at $w, as piper clips what is wider.
          {
            url = "*.ipynb";
            run = ''piper -- ${lib.getExe pkgs.jq} -r -f ${../terminal/notebook-cells.jq} "$1" | fold -sw "$w" | ${lib.getExe pkgs.bat} -pl md --color=always'';
          }
          # The first 500 rows: nushell draws a table only once it has all of it
          {
            url = "*.csv";
            run = ''piper -- head -n 501 "$1" | ${lib.getExe pkgs.nushell} --no-config-file --stdin -c ${lib.escapeShellArg csvTable}'';
          }
          {
            mime = "{audio,video,image}/*";
            run = "mediainfo";
          }
        ];
      };
    };
  };
  # The broot plugin's look, from ../terminal/broot.nix. JSON is hjson.
  xdg.configFile."yazi/broot-look.hjson".text = builtins.toJSON (
    lib.getAttrs [
      "skin"
      "icon_theme"
      "kitty_graphics_display"
      "preview_transformers"
    ] config.programs.broot.settings
  );
  home.packages = with pkgs; [
    exiftool # Tool to read, write and edit EXIF meta information
    imagemagick # For resizing preview images
    trash-cli # required by restore.yazi
    mediainfo # required by mediainfo.yazi (ffmpeg comes from ../media.nix)
    # `gio`, which every gvfs.yazi action shells out to: services.gvfs ships
    # only the daemons, the CLI lives in glib.
    glib
  ];
}
