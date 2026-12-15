{
  config,
  lib,
  theme,
  ...
}:
let
  p = theme.hash;
  # A style record, written whole: Home Manager would flatten a Nix attrset
  # into `$env.config.color_config.header.fg = …`, which fails on nushell's
  # string default and aborts the rest of config.nu.
  style =
    attrs:
    lib.hm.nushell.mkNushellInline "{ ${
      lib.concatStringsSep ", " (lib.mapAttrsToList (k: v: "${k}: \"${v}\"") attrs)
    } }";
  bold =
    fg:
    style {
      inherit fg;
      attr = "b";
    };
in
{
  # home-manager's snippet runs `$env.GPG_TTY = (tty)` unguarded, which aborts
  # config.nu without a TTY (`nu -c`); a guarded copy is in extraConfig below.
  # SSH_AUTH_SOCK doesn't depend on this option.
  services.gpg-agent.enableNushellIntegration = false;

  # Starship, fzf, zoxide, atuin and tv add their nushell init by default.
  programs.nushell = {
    enable = true;
    # Keep the pre-26.11 default; home.stateVersion is still 24.05.
    loadSessionVariables = false;

    settings = {
      show_banner = false;
      edit_mode = "vi";
      history = {
        max_size = 1000000;
        file_format = "sqlite";
        isolation = false;
      };
      completions.algorithm = "fuzzy";

      # The palette, in zsh-syntax-highlighting's voice (../zsh): commands the
      # accent, flags its dim step, strings olive, interpolation steel, values
      # sage, structure mauve, paths soft ink underlined. Then the tables:
      # headers the accent, numbers sage, sizes and durations gold.
      color_config = {
        shape_external = p.accent;
        shape_external_resolved = p.accent;
        shape_internalcall = p.accent;
        shape_custom = p.accent;
        shape_flag = p.accentDim;
        shape_externalarg = p.fg;
        shape_string = p.olive;
        shape_raw_string = p.olive;
        shape_string_interpolation = p.steel;
        shape_glob_interpolation = p.steel;
        shape_int = p.sage;
        shape_float = p.sage;
        shape_bool = p.sage;
        shape_nothing = p.sage;
        shape_binary = p.sage;
        shape_datetime = p.sage;
        shape_range = p.sage;
        shape_literal = p.sage;
        shape_variable = p.gold;
        shape_vardecl = p.gold;
        shape_keyword = p.mauve;
        shape_operator = p.mauve;
        shape_pipe = p.mauve;
        shape_redirection = p.mauve;
        shape_signature = p.mauve;
        shape_match_pattern = p.mauve;
        shape_block = p.fgSoft;
        shape_closure = p.fgSoft;
        shape_record = p.fgSoft;
        shape_list = p.fgSoft;
        shape_table = p.fgSoft;
        shape_filepath = style {
          fg = p.fgSoft;
          attr = "u";
        };
        shape_directory = style {
          fg = p.fgSoft;
          attr = "u";
        };
        shape_globpattern = p.steel;
        shape_matching_brackets = bold p.accentBright;
        # error is near-equiluminant with accent: bold, never hue alone.
        shape_garbage = bold p.error;

        header = bold p.accent;
        row_index = p.fgDim;
        separator = p.divider;
        hints = p.muted;
        empty = p.muted;
        leading_trailing_space_bg = style { bg = p.surface; };
        string = p.fg;
        bool = p.sage;
        int = p.sage;
        float = p.sage;
        nothing = p.muted;
        binary = p.sage;
        range = p.sage;
        filesize = p.gold;
        duration = p.gold;
        datetime = p.mauve;
        cell-path = p.steel;
        glob = p.steel;
        record = p.fg;
        list = p.fg;
        block = p.fg;
        closure = p.fgSoft;
        search_result = style {
          fg = p.bg;
          bg = p.accent;
        };
        selection = style { bg = p.border; };
      };
    };

    # `ls` stays nushell's structured ls (pipelines need it); `la` is eza.
    shellAliases.la = "eza -lahF --git";

    # Home Manager's nushell module does not read home.sessionVariables.
    environmentVariables = {
      inherit (config.home.sessionVariables) EDITOR _ZO_FZF_OPTS;
    };

    # Integrations bind the same keys and the last one in config.nu wins: atuin
    # gets Ctrl-R and fzf Ctrl-T, as in zsh; tv's autocomplete is on Tab-Tab.
    extraConfig = ''
      # `zz <cmd>`: run cmd on an interactively picked frecent dir, as in zsh.
      def --wrapped zz [...cmd: string] {
        let picked = (zoxide query -i | complete)
        if $picked.exit_code != 0 { return }
        run-external ...$cmd ($picked.stdout | str trim)
      }

      # Resolve a command through the nix store (zsh's `whichnix`)
      def whichnix [cmd: string] {
        readlink -f (which $cmd | get 0.path)
      }

      # Tab-Tab -> tv smart autocomplete, as in zsh. Reedline has no timed key
      # sequences: the first Tab opens the completion menu, a Tab while it is
      # open launches tv (cycle entries with the arrows or Ctrl-N/P).
      $env.config.keybindings = (
        $env.config.keybindings | append {
          name: tab_tab_television
          modifier: none
          keycode: tab
          mode: [emacs, vi_normal, vi_insert]
          event: {
            until: [
              { send: menu, name: completion_menu }
              { send: executehostcommand, cmd: "tv_smart_autocomplete" }
            ]
          }
        }
      )

      # The gpg-agent snippet, guarded (see enableNushellIntegration above).
      if (is-terminal --stdin) {
        $env.GPG_TTY = (^tty)
        ${config.programs.gpg.package}/bin/gpg-connect-agent --quiet updatestartuptty /bye | ignore
      }

      # Branch from which the current branch forked (zsh's `git-parent`)
      def git-parent [] {
        git log --pretty=format:%D HEAD^
        | lines
        | where ($it =~ "origin/")
        | first
        | split row ","
        | first
        | str replace "origin/" ""
        | str trim
      }
    '';
  };
}
