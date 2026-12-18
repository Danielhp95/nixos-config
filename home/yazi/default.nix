{
  pkgs,
  lib,
  config,
  theme,
  ...
}:
let
  p = theme.hash;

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
    # From pkgs.yaziPlugins wherever nixpkgs has the plugin, at the revision
    # it carries: no pins here, and they move with the nixpkgs input. That is
    # no promise they fit nixpkgs' yazi: the plugin API is versioned and a
    # mismatch only fails at runtime (e.g. yazi #4235's fetchers), so run them
    # after a bump that touches yazi or one of them.
    plugins = {
      inherit (pkgs.yaziPlugins)
        toggle-pane
        mount
        vcs-files
        zoom
        chmod
        smart-enter
        git
        full-border
        # Any shell command as a previewer: the notebook and CSV rules below
        piper
        # MIME type from the extension instead of file(1), on GVfs mounts only
        # (the fetcher rule below): reading the head of every file there is slow
        mime-ext
        yamb
        # Thumbnail + metadata preview (needs mediainfo, ffmpeg and
        # imagemagick). Upstream deprecated it on 2026-09-08, as it did
        # restore.yazi and gvfs.yazi, with yazi 26.9.1 the newest it supports.
        mediainfo
        # Phones (MTP), cameras and network shares via GVfs; the system side is
        # services.gvfs in nixos/desktop.nix (it turns on udisks2).
        gvfs
        ;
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
      # Search with broot and reveal the pick (<c-f>)
      broot = ./broot;
      tv = pkgs.fetchFromGitHub {
        owner = "cap153";
        repo = "tv.yazi";
        rev = "b6b1f123bec3e0db59bc2e4dce929e116a5465a3";
        hash = "sha256-VIs8BYbXbXVSrlKpmYAhuahIiWR4PWzjKZvOm+J6TBk=";
      };
      # Pinned: nixpkgs' compress is the 0.6 tag, older than this revision and
      # its multi-select fix.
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
      # Images at the panel's resolution: the preset's 600x900 px cap is
      # upscaled to fill a preview pane over 1200 px wide on the 3840x2400
      # screen. Cached previews keep their old size until the cache is cleared.
      preview = {
        max_width = 1920;
        max_height = 2400;
        image_quality = 90;
      };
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
          # file(1) calls some .m4a files video/mp4 (generic MP4 container, as
          # Android writes them), and the video previewer fails on them.
          {
            url = "*.m4a";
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
    mediainfo # required by mediainfo.yazi (ffmpeg comes from ../media.nix)
    # `gio`, which every gvfs.yazi action shells out to: services.gvfs ships
    # only the daemons, the CLI lives in glib.
    glib
  ];
}
