# prefix S: open the agent-status pane beside the Claude Code session running in
# the focused pane, and focus it, so that `q` closes it.

def main [
    agent_status: string # path to the agent-status binary
    pane: string         # the focused pane's id
    pane_pid: int        # the process tmux started in it
    client: string       # where messages go
] {
    let session = claude_session $pane_pid
    if $session == null {
        ^tmux display-message -c $client "Panel is not running a claude session"
        return
    }

    let out = with-env { AGENT_STATUS_SESSION: $session, TMUX_PANE: $pane } {
        ^$agent_status open --ask | complete
    }
    # "status pane opened (%7)…" or "status pane already open (%7)…"; --ask also
    # tells the Claude session about the pane so it posts a full status
    let view = $out.stdout | parse -r '\((?<id>%\d+)\)'
    if $out.exit_code != 0 or ($view | is-empty) {
        ^tmux display-message -c $client $"agent-status: ($out.stdout)($out.stderr)"
        return
    }
    ^tmux select-pane -t $view.0.id
}

# agent-status's hooks write pid-<pid> in its state directory, holding the session
# that Claude process is in. The pane's process is usually a shell, so search its
# descendants too, nearest first: a Claude started by that one's tools is deeper.
def claude_session [root: int] {
    let procs = ^ps -eo pid=,ppid= | lines | each { str trim | split row -r '\s+' | into int }
    # the same order as agent-status's own store::root_from
    let state = [
        $env.AGENT_STATUS_DIR?
        ($env.XDG_STATE_HOME? | if ($in | is-empty) { null } else { $in | path join agent-status })
        ($env.HOME | path join .local state agent-status)
    ] | where { $in | is-not-empty } | first
    mut level = [$root]
    while ($level | is-not-empty) {
        for pid in $level {
            let file = $state | path join $"pid-($pid)"
            if ($file | path exists) { return (open --raw $file | str trim) }
        }
        let parents = $level
        $level = ($procs | where { $in.1 in $parents } | each { $in.0 })
    }
    null
}
