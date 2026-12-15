---
slug: sable
upstream: SableClient/sable-next
host: github
branch: main
aliases: [sable-next, sableclient/sable-next, sable-desktop, git.sable.moe]
---
# Sable

Matrix client (Rust + Svelte, Electron desktop shell), the user's replacement for
Element (commit 8df3bc3). GitHub repo is a mirror of git.sable.moe/SableClient/sable-next.
The user runs the `sable-desktop` package from the flake input `sable-next`.

## News sources
- `CHANGELOG.md` on `main`: per-release sections (`## 26.11.4 (2026-11-19)`) with
  Features / Fixes. Releases are CalVer YY.MM.N; GitHub releases are empty, so use the file.
- `.changeset/*.md`: unreleased entries (knope). Each is a one-paragraph user-facing
  note with `default: feature|patch` front matter. Between releases this is the news.
- Commit log via `compare`: subjects are conventional (`feat(x)`, `fix(linux)`,
  `fix(nix)`), plus many `chore(nix): auto-fix nix hashes` (noise).

## Local setup
- `flake.nix:66-70`: `sable-next.url = "github:SableClient/sable-next";`, deliberately
  NOT following our nixpkgs (comment: unstable's cargoSetupHook breaks aws-lc/sqlite crates).
- `home/sable.nix`: installs `inputs.sable-next.packages.<system>.sable-desktop`; generates
  `~/.config/sable/{dark,light}.sable.css` from the palette and copies them on activation
  (real files so the mtime changes and Sable reloads).
- `docs/manual-steps.md:10-12`: one-time GUI import of the two theme files.

## Pin
- `jq '.nodes["sable-next"].locked.rev' ~/nix_config/flake.lock` (also check
  `git diff flake.lock` for an uncommitted bump).
- Running: `readlink -f $(command -v sable)` → `sable-desktop-<version>` store path. The
  version string lags: unreleased HEAD still reports the last release.
- Built yet? `nix eval --raw --impure --expr 'let f = builtins.getFlake (toString ./.); in
  f.inputs.sable-next.packages.x86_64-linux.sable-desktop.outPath'` then `test -e`. Not
  on cache.nixos.org, so a bump = a local source build.

## Fragile points
- `home/sable.nix` theme file: depends on the `@sable-theme` header fields (name,
  author, kind, contrast, tags) parsed in `src/lib/settings/theme-file.ts`, on the CSS
  custom property names in `src/styles.css` (`--bg-container*`, `--surface-*`,
  `--surface-var-*`, `--{primary,sec,success,warn,crit}-{main,container}*`, `--focus-ring`,
  `--shadow-color`, `--overlay`, `--tc-link`, `--mx-uc-1..8`, `--font-family-*-base`), on
  arborium's code-highlight variables (`--arb-<tag>-{dark,light}`, one per tag, from
  `src/lib/ui/code-highlight.ts`; the tag list is in arborium's `base.css`), on the
  built-in blocks (light on `html`, dark on `:root.dark` and a `prefers-color-scheme`
  `:root:not(.light)`; all beaten by `:root:root:root`), and on the desktop app
  re-reading imported files on mtime change (`electron/src/theme-files.ts`).
- The no-follows choice in `flake.nix` (cargoSetupHook); recheck when upstream touches
  `packaging/nix/` or system-lib linking.

## Verifying at the pin
- Ancestry: `gh api repos/SableClient/sable-next/compare/<pin>...main` — commits listed
  there are not in the pin.
- Shape: fetch files at the rev (`contents/<path>?ref=<rev>`), diff `src/styles.css`
  between old and new pins, and confirm every `--var` that `home/sable.nix` sets still
  exists. `commits?path=<file>&since=<old pin date>` finds theme-loader changes.

## Report specifics
- Tags: [ADOPT] (config change worth making), [GUI] (a setting to try in the app, no
  Nix change), [WATCH] (affects the theme or build), [INFO].
- Always state: running version/rev, pinned rev, whether the pin is built, and whether
  the theme surface changed.

## Applying
- Nix changes go in `home/sable.nix` / `flake.nix`. Most news is GUI-only settings,
  which the user sets in the app, not in Nix (Sable keeps settings in its own account
  data). Don't rebuild or switch; sudo is unavailable, so hand off the switch.
