# Looking at and poking the machine.
{ pkgs, ... }:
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
}
