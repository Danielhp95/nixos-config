# Looking at and poking the machine.
{ pkgs, theme, ... }:
let
  p = theme.hash;
in
{
  home.packages = [
    pkgs.acpi # Laptop battery levels
    pkgs.brightnessctl # Control brightness via CLI
    pkgs.pciutils # For `lspci` command.
    pkgs.nvtop # Better `nvidia-smi`; covers every GPU family
    pkgs.powertop # Analyze power consumption for intel based processors
    pkgs.bluetui # Bluetooth tui
    pkgs.android-tools
  ];

  # impala (the iwd TUI, installed in nixos/network.nix) takes its colours
  # from this file. bluetui has no theme setting: it draws in the terminal's
  # ANSI slots, which kitty already maps to the palette.
  xdg.configFile."impala/config.toml".source = (pkgs.formats.toml { }).generate "impala-config.toml" {
    theme = {
      background = p.surface; # the selected row
      border = p.accent;
      text_color = p.fg;
      hidden_color = p.muted;
      info_color = p.olive;
      warning_color = p.gold;
      error_color = p.error;
    };
  };
}
