# Caps Lock: Escape when tapped, Control when held. keyd remaps below the
# compositor (it grabs the keyboards and types through one virtual device), so
# the key is the same on a tty as in Hyprland. In place of xkb's caps:escape.
_: {
  services.keyd = {
    enable = true;
    keyboards.default = {
      # Every keyboard but the two uinput devices that type for a program,
      # which stay on the path they were tested on: ydotoold (the cursor
      # submap's wheel, home/hyprland/hyprland.lua) and vicinae's snippets.
      ids = [
        "*"
        "-2333:6666"
        "-1234:5678"
      ];
      # Not plain overload(): that makes Caps a Control as soon as another key
      # goes down, so Esc rolled into `k` would arrive as Ctrl-K. This one is
      # a Control once held 200 ms, or once another key was pressed and
      # released under it (a chord); otherwise an Escape.
      settings.main.capslock = "overloadt2(control, esc, 200)";
    };
  };

  # libinput pauses the touchpad while the built-in keyboard types, and keyd's
  # virtual keyboard is not one it knows as built in (keyd's README).
  environment.etc."libinput/local-overrides.quirks".text = ''
    [keyd virtual keyboard]
    MatchUdevType=keyboard
    MatchName=keyd*keyboard
    AttrKeyboardIntegration=internal
  '';
}
