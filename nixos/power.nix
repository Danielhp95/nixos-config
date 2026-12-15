# Power on a laptop: TLP's policy on AC and on battery, and what UPower does
# when the battery runs out.
_: {
  # TLP instead of power-profiles-daemon (they conflict, and tlp.pd asserts it off).
  services.power-profiles-daemon.enable = false;
  services.tlp = {
    enable = true;
    # power-profiles-daemon's D-Bus API on top of TLP, so a profile switcher
    # (or `tlpctl performance`) picks performance for a heavy build or a long
    # ollama run without a rebuild.
    pd.enable = true;
    settings = {
      # Plugged in: balanced, with full turbo. "performance" set PL1 = PL2 =
      # 160 W: minutes of thermal throttling a day, and with the GPU's 95-110 W
      # more than the 180 W adapter delivers (2026-10-05 drained while charging).
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      PLATFORM_PROFILE_ON_AC = "balanced";
      CPU_BOOST_ON_AC = 1;

      # On battery: low power
      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
      PLATFORM_PROFILE_ON_BAT = "low-power";
      CPU_BOOST_ON_BAT = 0;
      PCIE_ASPM_ON_BAT = "powersupersave";
      RUNTIME_PM_ON_BAT = "auto";
      # Except the Ethernet card. igc's runtime suspend takes the RTNL, and an
      # ethtool query holds the RTNL while it waits for that suspend to finish:
      # a deadlock that blocks every netlink user. With no cable the card
      # re-suspends 5 s after each query, so a poller hits the window sooner or
      # later. Grayjay's did on 2026-10-07: networking hung, then suspend failed
      # for 48 min with the lid shut (blocked tasks can't freeze) and the
      # battery ran flat. The "+" makes the line `...DENYLIST+=igc`, which TLP
      # appends to its default list instead of replacing it.
      "RUNTIME_PM_DRIVER_DENYLIST+" = "igc";
      # The dGPU's HDMI audio function. NVIDIA's driver is on TLP's default
      # denylist, but its audio sibling is snd_hda_intel, which TLP pins "on"
      # on AC; the card reaches D3cold only when every function is idle.
      RUNTIME_PM_ENABLE = "01:00.1";
      USB_AUTOSUSPEND = 1;

      # No charge limit: charge to 100%. The thresholds live in the EC and
      # survive reboots, and TLP leaves unset ones alone, so 0/100 (TLP's
      # "factory default") is written explicitly to clear the old 80/85 cap.
      # For battery care again: START = 80, STOP = 85.
      START_CHARGE_THRESH_BAT0 = 0;
      STOP_CHARGE_THRESH_BAT0 = 100;
    };
  };

  services.upower = {
    enable = true;
    percentageCritical = 10;
    # Act before the cliff: 2% is under a minute at a 150 W load, less
    # than UPower's polling plus a shutdown can win (2026-10-05 ended in a hard
    # power loss). noctalia's fixed 5% warning fires as this does; its 2% one
    # (the "Life before death" text, home/noctalia/stormlight.nix) never shows.
    percentageAction = 5;
    # Hibernate to the swapfile (hosts/lenovo/hardware.nix); first clean
    # round trip 2026-11-15.
    criticalPowerAction = "Hibernate";
  };

  # Hibernation image target size. The default (2/5 of RAM, ~26 GB here) keeps
  # the page cache, so the first hibernate (2026-11-15) wrote a 25.8 GB image
  # (10 s just to preallocate it) and read it all back on resume. At 8 GiB the
  # kernel drops cache first: less to write and read, at the cost of a cold
  # cache after resume.
  systemd.tmpfiles.rules = [ "w /sys/power/image_size - - - - 8589934592" ];
}
