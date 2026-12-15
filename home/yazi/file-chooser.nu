# Run by xdg-desktop-portal-termfilechooser for every file dialog; arguments
# as in xdg-desktop-portal-termfilechooser(5). Replaces the package's
# yazi-wrapper.sh, whose save flow loses files: the portal writes a
# placeholder holding instructions at the suggested path and only removes it
# from that path on cancel. Move or rename the placeholder, then leave yazi
# without opening it, and the instructions stay behind under the document's
# name while the app is told the save was cancelled.
#
# Here a placeholder that was moved, renamed or copied *is* the answer, however
# yazi was left, and no placeholder of this dialog outlives it. Opening any
# other file asks first: the app writes over whatever a save names, unasked.

# This script, for the window that asks (`main confirm`).
const self = path self

# Regular files directly inside `dir`, with inodes; empty if it can't be read.
def files-in [dir: string] {
  try { ls -laf $dir | where type == file } catch { [] }
}

# The paths yazi wrote as its answer, one per line; none if it was just left.
def answers [out: string] {
  if ($out | path exists) { open --raw $out | lines } else { [] }
}

# Whether `file` holds the placeholder's text and nothing else.
def is-placeholder [file: string, placeholder: any] {
  if $placeholder == null or (ls -l $file | first).size != $placeholder.size { return false }
  (open --raw $file | into binary) == $placeholder.content
}

# A floating kitty of `width` by `height` running `command`; returns when the
# window closes, which is why it is plain `kitty` and not `kitty -1`.
# hyprland.lua floats and centres the window by this class; its size is
# kitty's own, because a floating kitty resizes itself to the size it
# remembers and so overrides a size rule.
def window [width: string, height: string, command: list<string>] {
  try {
    (^kitty --class file-chooser
      -o remember_window_size=no
      -o $"initial_window_width=($width)"
      -o $"initial_window_height=($height)"
      ...$command)
  }
}

# Why yazi came back instead of answering. A notification, because the window
# closes and reopens; without a notification daemon (the test harness) it is
# simply not shown.
def tell [why: string] {
  try { ^notify-send --app-name "File dialog" --expire-time 4000 $why }
}

# What an open dialog does with yazi's answer: { answer } to give the app, or
# { start, why } to reopen yazi at `start` (`why` shown when not empty). yazi
# in chooser mode answers with whatever Enter was pressed on, files and
# folders alike, and as many as were selected, whatever the app asked for.
def open-verdict [chosen: list<string>, directory: string, multiple: string] {
  let typed = $chosen | each {|p| { path: $p, type: ($p | path expand | path type) } }
  let dirs = $typed | where type == dir | get path
  let files = $typed | where type == file | get path
  if $directory == "1" {
    if ($files | is-not-empty) {
      return { start: $files.0, why: "Choose a folder: Enter on it, or q inside it" }
    }
    if $multiple != "1" and ($dirs | length) > 1 {
      return { start: $dirs.0, why: "This dialog takes one folder" }
    }
    return { answer: $dirs }
  }
  # Enter on a folder enters it, as in the file manager.
  if ($files | is-empty) {
    return { start: ($dirs | get 0? | default ($chosen.0 | path dirname)), why: "" }
  }
  if $multiple != "1" and ($files | length) > 1 {
    return { start: $files.0, why: "This dialog takes one file" }
  }
  # Folders selected together with files are dropped.
  { answer: $files }
}

# What the window that asks runs: `yes` is created on y, and on no other key.
def "main confirm" [file: string, yes: string] {
  print $"(ansi cursor_off)
  (ansi attr_bold)Overwrite this file?(ansi reset)

  ($file | path basename)
  in ($file | path dirname)

  y  overwrite it
  any other key  back to the files"
  if ((input listen --types [key]).code | str lowercase) == "y" { touch $yes }
}

# The backend passes six arguments, then (since 1.5.0) the words of its
# TERMCMD, which file-chooser.nix sets empty. --wrapped takes whatever comes
# after the six as plain strings, flags included, so a TERMCMD that is not
# empty after all (`kitty --title …`) is ignored instead of failing every
# dialog. The sixth, debug, is unused.
def --wrapped main [...args: string] {
  let multiple = $args.0
  let directory = $args.1
  let save = $args.2
  let path = $args.3 # where to start; for a save, the placeholder
  let out = $args.4 # one chosen path per line goes here

  let cwd_file = $"($out).cwd"
  let yes = $"($out).yes"
  rm -f $cwd_file $yes

  # What identifies the placeholder wherever it ends up: its inode if it was
  # moved or renamed, its content and age if it was copied or changed disk.
  let placeholder = if $save == "1" and ($path | path type) == "file" {
    ls -l $path | first | insert content (open --raw $path | into binary)
  }

  # What this dialog is and how to answer it, shown in yazi's header (init.lua
  # reads YAZI_DIALOG). The keys are the ones this script acts on.
  let dialog = if $save == "1" {
    "SAVE  Enter: save · r: rename · q: cancel"
  } else if $directory == "1" {
    "CHOOSE FOLDER  q inside it: choose · Q: cancel"
  } else if $multiple == "1" {
    "OPEN FILES  Space: select · Enter: open · q: cancel"
  } else {
    "OPEN FILE  Enter: open · q: cancel"
  }
  # Every window below inherits it; only yazi reads it.
  $env.YAZI_DIALOG = $dialog

  # yazi, and again for as long as its answer is not one to give the app: a
  # folder to enter, the wrong kind or number of paths, an overwrite turned
  # down.
  mut start = $path
  mut left = [] # every folder yazi was left in
  mut last_cwd = "" # where the last window was left with q; "" after Q
  loop {
    window 1200 800 [yazi $"--chooser-file=($out)" $"--cwd-file=($cwd_file)" $start]
    let cwd = if ($cwd_file | path exists) { open --raw $cwd_file | str trim } else { "" }
    rm -f $cwd_file
    if $cwd != "" { $left ++= [$cwd] }
    $last_cwd = $cwd

    let chosen = answers $out
    if ($chosen | is-empty) { break }

    if $save != "1" {
      let verdict = open-verdict $chosen $directory $multiple
      if "answer" in $verdict {
        $verdict.answer | each {|p| $"($p)\n" } | str join | save -f --raw $out
        break
      }
      rm -f $out
      if $verdict.why != "" { tell $verdict.why }
      $start = $verdict.start
      continue
    }

    # A save names one file. The portal is never handed a folder: it would
    # give up half way, the app getting an error and the placeholder staying
    # where it was, instructions under the document's name. Enter on a folder
    # enters it, as `l` does; with no answer the portal cancels and removes
    # the placeholder.
    let kind = $chosen.0 | path expand | path type
    if ($chosen | length) == 1 and $kind == "dir" {
      rm -f $out
      $start = $chosen.0
      continue
    }
    if ($chosen | length) > 1 {
      rm -f $out
      tell "Choose one file to save as"
      continue
    }
    if $kind != "file" {
      rm -f $out
      break
    }

    # A file that was there before the dialog: ask, and on anything but y go
    # back to yazi with that file under the cursor.
    if (is-placeholder $chosen.0 $placeholder) { break }
    window 72c 12c [$nu.current-exe --no-config-file $self confirm $chosen.0 $yes]
    if ($yes | path exists) {
      rm -f $yes
      break
    }
    rm -f $out
    $start = $chosen.0
  }

  # Choosing a directory: leaving yazi inside one with q picks it. Only the
  # window that ended the dialog counts: Q there cancels, even after a reopen.
  if $directory == "1" and (answers $out | is-empty) and $last_cwd != "" {
    $"($last_cwd)\n" | save -f --raw $out
  }

  if $placeholder == null { return }

  # Where the placeholder can have gone: the folder yazi started in, the ones
  # it was left in, and their subfolders. Anything older than this dialog
  # is never a match, so a save can't land on (or delete) an earlier file.
  let chosen = answers $out | get 0?
  let origin = $path | path dirname
  let near = $left
    | where ($it | path type) == "dir"
    | each {|dir| [$dir] ++ (try { ls -af $dir | where type == dir | get name } catch { [] }) }
    | flatten
  let moved = [$origin] ++ $near
    | uniq
    | each {|dir| files-in $dir }
    | flatten
    | where name != $path and name != $chosen
    | where size == $placeholder.size
    | where inode == $placeholder.inode or modified >= $placeholder.modified
    | where {|f| (open --raw $f.name | into binary) == $placeholder.content }
    | get name

  if $chosen == null and ($moved | length) == 1 {
    # Left without opening anything, but the placeholder was put somewhere:
    # save there. The portal removes the original path if it still exists.
    $"($moved.0)\n" | save -f --raw $out
  } else if ($moved | is-not-empty) {
    # Another file was opened, or it is ambiguous: no instructions stay behind.
    rm -f ...$moved
  }
}
