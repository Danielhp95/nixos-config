# Manual steps

What a rebuild cannot do. Each item names the module whose comments say why.

## On a new machine or a fresh profile

- **Element** (`home/element.nix`): pick the palette's theme once in
  Settings → Appearance. `default_theme` only applies to a profile that never
  chose a theme; the choice lives in account data.
- **Sable** (`home/sable.nix`): Settings → Appearance → custom themes →
  import `~/.config/sable/dark.sable.css` and `light.sable.css` once, and
  select each for its mode. Sable re-reads them when a switch rewrites them.
- **Chromium** (`home/chromium.nix`): chrome://settings/appearance → Theme →
  Use GTK, once per profile.
- **Vimium** (`home/firefox/vimium.nix`): Vimium Options → Backup and Restore →
  `~/.local/share/vimium/vimium-settings.json`. Nix cannot write Vimium's
  storage.sync; only the hint and vomnibar CSS is written on each switch.
- **fcitx5** (`home/fcitx5/settings.nix`): `~/.config/fcitx5` is a read-only
  store link, so a change made in fcitx5-configtool has to be ported into that
  file. It holds only non-default keys: port the keys the change touched, not
  the whole configtool dump.
- **caracole** (`nixos/caracole.nix`): log in again, for group `caracole`.
  Then build Ultimate Guitar's index once, `sudo caracole-admin index build`
  (about 10 minutes), or move in a library a caracole run by hand kept, with
  nothing else running caracole on it:

  ```sh
  sudo systemctl stop caracole-web.service
  L=/var/lib/caracole
  # The service's own database goes, its WAL with it: a WAL left beside
  # another database corrupts it.
  sudo rm -f $L/state/caracole.sqlite $L/state/caracole.sqlite-wal $L/state/caracole.sqlite-shm
  sudo rsync -a --chown=caracole:caracole ~/Tabs/ $L/library/
  sudo rsync -a --chown=caracole:caracole ~/.cache/caracole/ $L/cache/
  sudo rsync -a --chown=caracole:caracole --include='caracole.sqlite' \
    --include='caracole.sqlite-wal' --exclude='*' ~/.local/state/caracole/ $L/state/
  # rsync copied ~/Tabs's own mode: the group writes, and keeps, the library.
  sudo chmod -R g+rwX $L/library
  sudo find $L/library -type d -exec chmod g+s {} +
  sudo systemctl start caracole-web.service
  ```
- **Handy** (`home/handy.nix`): its settings are app state, in
  `.settings` of `~/.local/share/com.pais.handy/settings_store.json`. With
  Handy stopped, set `selected_model` (the id `handy
  --list-models` prints; the model downloads from its settings window into
  `~/.cache/huggingface`), `shortcut_activation = "toggle"`,
  `keyboard_implementation = "none"` (Hyprland owns Ctrl+Shift+Space),
  `model_unload_timeout = "never"`, `typing_tool = "wtype"`,
  `paste_method = "external_script"`, `external_script_path =
  "/etc/profiles/per-user/dani/bin/handy-router-deliver"`, `auto_submit =
  false` (handy-router delivers the text and decides on Enter),
  `post_process_enabled = false` (handy-router-clean, the transcription hook,
  does the cleanup), `history_limit = 200` and `overlay_style = "none"`
  (handy-router-popup shows the live text), then start it.

## After a switch

- **EQ curves** (`hosts/lenovo/audio-eq/`): a switch does not reload them.
  `systemctl --user restart wireplumber`.
- **New Tab Override** (`home/firefox/default.nix`): Firefox imports
  `extensions.settings` only on the add-on's first run. A later edit needs the
  add-on's data reset, or its own options page.
- **Noctalia's plugin list** (`home/noctalia/plugins.nix`):
  `noctalia msg plugins enable/disable` and the settings GUI write a
  `[plugins]` block into `~/.local/state/noctalia/settings.toml`, which then
  replaces the whole Nix list. Delete that block if the Nix list stops
  applying.
- **Noctalia's community plugins** (`home/noctalia/plugins.nix`): they come
  from a `blob:none` clone that noctalia never lazy-fetches. Update with
  `noctalia msg plugins update`. After a bare `git fetch` the catalog comes up
  empty, and a newly enabled plugin can too; pre-warming the plugin's blobs
  (`git cat-file --batch-check`) is the other way out.
- **danvim** (`flake.nix`): a commit in `danvim/` reaches a rebuild only after
  `nix flake update danvim`.
- **caracole** (`flake.nix`): a push to its `main` reaches a rebuild only after
  `nix flake update caracole`. A switch never cuts a nightly run short; the
  next run uses the new package.
