# The terminal's tools. Each one with more than a line or two of configuration
# has its own file; the small ones are here.
{
  pkgs,
  config,
  ...
}:
{
  imports = [
    ./ls-colors.nix
    ./television.nix
    ./iris.nix
    ./cli.nix
    ./btop.nix
    ./atuin.nix
    ./fzf.nix
    ./bat.nix
    ./broot.nix
  ];

  # Zoxide hygiene. Literal paths, not $HOME: nushell loads these unexpanded.
  home.sessionVariables = {
    # Skip ~ itself (jumping "home" is trivial), the store, and .git internals
    _ZO_EXCLUDE_DIRS = "${config.home.homeDirectory}:/nix/store/*:*/.git/*";
    # Dedupe symlinked paths before scoring — most things are symlinks on NixOS
    _ZO_RESOLVE_SYMLINKS = "1";
  };

  home.packages = [
    pkgs.jq
    pkgs.rsync
  ];

  # Never set TERM globally: inside tmux it must stay tmux-256color, and a forced
  # "kitty" makes nvim send kitty sequences through tmux and corrupt rendering.
  programs = {
    # Per-project shells. nix-direnv (on by default) GC-roots the evaluated
    # shell in .direnv/, so `use flake` is instant on re-entry and survives
    # `nh clean`.
    direnv.enable = true;
    # tldr client (binary `tldr`); auto-updates keep the page cache fresh.
    tealdeer = {
      enable = true;
      enableAutoUpdates = true;
    };
    # `ls` replacement
    eza.enable = true;
    # Smart cd (also feeds yazi's builtin z/Z jumps)
    zoxide.enable = true;
    # Better grep; the television text channel runs it. The arguments go to
    # the file RIPGREP_CONFIG_PATH names, so they hold for every rg started
    # in the session, danvim's included.
    ripgrep = {
      enable = true;
      # Case-insensitive unless the pattern has an upper-case letter.
      arguments = [ "--smart-case" ];
    };
  };
  my.liveSessionVariables = [ "RIPGREP_CONFIG_PATH" ];
}
