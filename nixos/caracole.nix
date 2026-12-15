# caracole: the nightly run that builds the chord sheet library, its page on
# this machine and the tailnet, and `sudo caracole-admin <command>` for the
# rest. Everything lives in /var/lib/caracole, as the units' sandbox hides
# /home; docs/manual-steps.md moves a library in.
{
  inputs,
  host,
  pkgs,
  ...
}:
{
  imports = [ inputs.caracole.nixosModules.default ];

  # No ntfy topic: this repo is public, and a topic's URL is all it takes to
  # read it. A failed unit says so in the journal alone.
  services.caracole = {
    enable = true;
    settings.name = "Tour D'Ær";
    web = {
      enable = true;
      # Every address, which the firewall keeps to this machine and the
      # tailnet: port 8737 stays shut, and tailscale0 is trusted
      # (./tailscale.nix). Listening on the tailnet address alone would fail
      # the unit for good when tailscale is not up 5 minutes after boot.
      address = "0.0.0.0";
    };
    # Chords worked out from audio: the caracole-autochords unit after each
    # nightly run, the YouTube step, and the page's sheet from a YouTube video.
    # Brings torch, beat_this, librosa, yt-dlp and the two model files.
    autochords = {
      enable = true;
      cuda = true;
    };
    # Weekly (Sun 05:00, offline) a gzip of every site index in
    # /var/lib/caracole/publish, readable by group caracole. Once it
    # succeeds, the system starts this user's caracole-upload.service below.
    publish = {
      enable = true;
      uploadUser = host.user;
    };
  };

  # The upload is this user's, with their own gh login, as the module holds
  # no token. The publish starts it (publish.uploadUser), and a weekly timer
  # catches up what that missed: the script is idempotent ("already
  # published"), and is skipped before any publish. No path unit: systemd
  # watches every folder down to published.json, and this user can't read
  # /var/lib/caracole (0710), so one never fires.
  systemd.user.services.caracole-upload = {
    description = "Upload caracole's site indexes to GitHub";
    unitConfig = {
      ConditionUser = host.user;
      ConditionPathExists = "/var/lib/caracole/publish/published.json";
    };
    path = [ pkgs.gh ];
    script = ''
      export GH_TOKEN=$(gh auth token --user Danielhp95)
      exec ${
        inputs.caracole.packages.${pkgs.stdenv.hostPlatform.system}.publish-indexes
      }/bin/publish-indexes /var/lib/caracole/publish
    '';
  };
  # The upload starts only while dani's user manager runs. No linger: gh may
  # keep its token in the login keyring, locked without a session. A publish
  # made while the manager was down is caught up by the timer (Persistent),
  # at the next login after Monday 06:00.
  systemd.user.timers.caracole-upload = {
    description = "Weekly catch-up upload of caracole's site indexes";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "Mon 06:00";
      Persistent = true;
    };
  };

  # The library is group caracole, setgid, mode 2775: wanted.txt,
  # overrides.toml and _inbox/ are editable without sudo.
  users.users.${host.user}.extraGroups = [ "caracole" ];
}
