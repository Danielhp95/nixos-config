# A pre-commit hook that refuses a commit with a secret in it. Only for this
# checkout, which is public, and the danvim repository inside it: a global
# core.hooksPath would switch off the hooks of every other repository.
# `git commit --no-verify` skips it.
{ lib, pkgs, ... }:
let
  hooks = pkgs.linkFarm "nix-config-git-hooks" {
    pre-commit = pkgs.writers.writeNu "pre-commit" ''
      ^${lib.getExe pkgs.gitleaks} git --pre-commit --staged --redact --verbose --no-banner --log-level warn --config ${../../.gitleaks.toml}
    '';
  };
in
{
  programs.git.includes = [
    {
      condition = "gitdir:~/nix_config/";
      contents.core.hooksPath = "${hooks}";
    }
  ];
}
