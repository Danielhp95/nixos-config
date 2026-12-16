# Claude Code managed settings. A NixOS module: on Linux they are only read
# from /etc/claude-code (symlinked drop-ins are fine). They outrank the user
# file, which keeps the runtime-owned keys (seeded by ../home/claude-code/default.nix), and
# apply to every user on the machine.
{ inputs, pkgs, ... }:
{
  environment.etc."claude-code/managed-settings.d/50-dani.json".text = builtins.toJSON {
    # ../home/claude-code/statusline-command.nu, installed as `claude-statusline` by ../home/claude-code/default.nix.
    statusLine = {
      type = "command";
      command = "claude-statusline";
      refreshInterval = 5;
    };
    # The status pane's hooks: they log each tool call and helper agent, add
    # the session to `agent-status` commands, and remind an agent whose pane
    # is open to post (~/Projects/status_report).
    hooks =
      inputs.agent-status.lib.hooksWith
        inputs.agent-status.packages.${pkgs.stdenv.hostPlatform.system}.default;
    # No Co-Authored-By trailer or PR line; sessionUrl = false also drops the
    # Claude-Session trailer that Remote Control sessions add.
    attribution = {
      commit = "";
      pr = "";
      sessionUrl = false;
    };
  };
}
