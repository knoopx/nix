#!/usr/bin/env nu

let window_width = 600
let window_height = 340
let tile_padding = 7
let margin = 12
let stack_gap = 6
let fifo_path = "/tmp/window-control.fifo"

# Process names that are "infrastructure" (shells, emulators, multiplexers,
# init) — skipped when deriving a window's "main" process for float-all-to-corner.
const INFRA_PROCS = [
  sh bash zsh fish dash nu nushell
  ssh sshd tmux screen
  kitty alacritty wezterm gnome-terminal konsole xfce4-terminal xterm
  systemd systemd-init
]

def get-screen-size [] {
  let workspaces = (^niri msg --json workspaces | from json)
  let focused_output = ($workspaces | where is_focused == true | get output.0)
  let outputs = (^niri msg --json outputs | from json)
  let output_data = ($outputs | get $focused_output)
  { width: ($output_data.logical | get width), height: ($output_data.logical | get height) }
}

def restack [managed: list<record<id: int, width: float, height: float, fullscreen: bool>>] {
  if ($managed | length) == 0 { return }
  let screen = (get-screen-size)
  let tile_w = $window_width + $tile_padding
  let tile_h = $window_height + $tile_padding
  let count = ($managed | length)

  # How many rows of tiles fit on the screen; each column is filled to this
  # height. Column-major, right-to-left: fill the rightmost column top-to-
  # bottom, then the next column to the left, and so on.
  let raw_max_rows = ((($screen.height - (2 * $margin)) / $tile_h) | math floor | into int)
  let rows = (if $raw_max_rows < 1 { 1 } else { $raw_max_rows })

  $managed | enumerate | each { |it|
    let col_from_right = (($it.index / $rows) | math floor | into int)
    let row = ($it.index mod $rows)
    let x = $screen.width - $margin - (($col_from_right + 1) * $tile_w)
    let y = $margin + ($row * $tile_h)
    ^niri msg action move-floating-window --id ($it.item.id | into string) --x $x --y $y
  }
}

# --- process-based window detection (for float-all-to-corner) ---

# All processes as {pid, ppid, comm}.
def all-procs [] {
  ^ps -eo pid=,ppid=,comm=
    | lines
    | where { |l| ($l | str trim) != "" }
    | parse --regex '(?P<pid>\d+)\s+(?P<ppid>\d+)\s+(?P<comm>.*)$'
    | each { |r| { pid: ($r.pid | into int), ppid: ($r.ppid | into int), comm: ($r.comm | str trim) } }
}

def comm-of [pid: int, procs: list] {
  ($procs | where pid == $pid | get comm.0 | default "")
}

# Walk up the parent chain from a pid, returning every ancestor pid.
def ancestors [start: int, map: list] {
  mut out = []
  mut cur = $start
  while true {
    let e = ($map | where pid == $cur | first)
    if ($e == null) { break }
    $cur = $e.ppid
    $out = ($out | append $cur)
    if ($cur == 0 or $cur == 1) { break }
  }
  $out
}

# pids that are ancestors of a process whose comm matches $marker — i.e. the
# host (window) pids of every window running $marker.
def host-pids [marker: string] {
  let procs = (all-procs)
  let ppid_map = ($procs | each { |p| { pid: $p.pid, ppid: $p.ppid } })
  ($procs | where { |p| ($p.comm | str contains $marker) } | get pid)
  | each { |p| ancestors $p $ppid_map }
  | flatten
  | uniq
}

def collect-windows [marker: string] {
  let windows = (^niri msg --json windows | from json)
  let hosts = (host-pids $marker)
  $windows | where { |w| ($w.pid in $hosts) }
}

# The "main" process of the focused window: the deepest process in its tree
# (starting at the window's pid) whose comm is not in INFRA_PROCS. For a GUI
# window this is the app itself; for a terminal it is the TUI app running in it.
def active-proc [] {
  let windows = (^niri msg --json windows | from json)
  let focused = ($windows | where is_focused == true | first)
  if ($focused == null) { return "" }
  let wpid = ($focused.pid | into int)
  let procs = (all-procs)

  mut frontier = [{ pid: $wpid, depth: 0 }]
  mut best = { comm: (comm-of $wpid $procs), depth: 0 }

  while ($frontier | length) > 0 {
    let node = ($frontier | first)
    $frontier = ($frontier | skip 1)
    let npid = $node.pid
    let ndepth = $node.depth
    let ncomm = (comm-of $npid $procs)
    if not ($ncomm in $INFRA_PROCS) {
      if $ndepth >= $best.depth { $best = { comm: $ncomm, depth: $ndepth } }
    }
    for $c in ($procs | where ppid == $npid | get pid) {
      $frontier = ($frontier | append { pid: $c, depth: ($ndepth + 1) })
    }
  }
  $best.comm
}

# The `float` FIFO line the daemon expects: float <id> <w> <h> <is_fullscreen>.
def float-cmd [w: record] {
  let screen = (get-screen-size)
  let size = $w.layout.window_size
  let win_w = ($size | get 0)
  let win_h = ($size | get 1)
  let is_fs = ((($win_w | into int) == $screen.width) and (($win_h | into int) == $screen.height))
  $"float ($w.id) ($win_w) ($win_h) ($is_fs)\n"
}

def main [action: string, ...args: string] {
  match $action {
    "float-to-corner" => {
      let windows = (^niri msg --json windows | from json)
      let focused = ($windows | where is_focused == true | first)

      if $focused.is_floating {
        $"unfloat ($focused.id)\n" | save -a $fifo_path
      } else {
        let screen = (get-screen-size)
        let size = $focused.layout.window_size
        let is_fullscreen = (($size | get 0 | into int) == $screen.width and ($size | get 1 | into int) == $screen.height)
        let win_w = ($focused.layout.window_size | get 0)
        let win_h = ($focused.layout.window_size | get 1)
        $"float ($focused.id) ($win_w) ($win_h) ($is_fullscreen)\n" | save -a $fifo_path
      }
    }
    "float-all-to-corner" => {
      # Float every window running $proc (or the focused window's main process
      # by default) to the corner, by dispatching float commands to the daemon.
      let marker = (if ($args | length) > 0 { $args | get 0 } else { (active-proc) })
      if $marker == "" {
        print "no focused window; cannot determine the active process (pass a process name)"
        return
      }
      let windows = (collect-windows $marker)
      if ($windows | length) == 0 {
        print ("no windows running " + $marker)
        return
      }
      print ($windows | select id title app_id is_floating | table)

      # Toggle: if any window of the process is already floating, uncollect
      # (unfloat them all); otherwise collect (float every tiled one).
      let floating = ($windows | where is_floating == true)
      let tiled = ($windows | where is_floating != true)

      if ($floating | length) > 0 {
        $floating | each { |w| $"unfloat ($w.id)\n" | save -a $fifo_path }
        print ("dispatched unfloat for " + ($floating | length | into string) + " window(s) [" + $marker + "]")
      } else {
        $tiled | each { |w| (float-cmd $w) | save -a $fifo_path }
        print ("dispatched float for " + ($tiled | length | into string) + " window(s) [" + $marker + "]")
      }
    }
    "fullscreen" => {
      let focused = (^niri msg --json focused-window | from json)
      $"fullscreen ($focused.id)\n" | save -a $fifo_path
    }
    "webcam" => {
      let windows = (^niri msg --json windows | from json)
      let existing = ($windows | where title == "/dev/video0")

      if ($existing | length) > 0 {
        let wid = ($existing | first | get id)
        ^niri msg action close-window --id ($wid | into string)
      } else {
        ^bash -c "nohup ffplay -fflags nobuffer -analyzeduration 0 -video_size 640x480 /dev/video0 > /dev/null 2>&1 &"
      }
    }
    "daemon" => {
      if ($fifo_path | path exists) { rm $fifo_path }
      ^mkfifo $fifo_path

      ^tail -f $fifo_path
        | lines
        | each { |line| $"cmd:($line)" }
        | interleave { ^niri msg --json event-stream | lines | each { |line| $"niri:($line)" } }
        | reduce -f [] { |msg, managed|
            if ($msg | str starts-with "cmd:") {
              let cmd = ($msg | str substring 4..)
              let parts = ($cmd | split row " ")
              let action = ($parts | get 0)

              if $action == "float" {
                let wid = ($parts | get 1 | into int)
                let tile_w = ($parts | get 2 | into float)
                let tile_h = ($parts | get 3 | into float)
                let is_fs = ($parts | get 4) == "true"

                let new_managed = ($managed | append { id: $wid, width: $tile_w, height: $tile_h, fullscreen: $is_fs })

                ^niri msg action toggle-window-floating --id ($wid | into string)
                ^niri msg action set-window-width --id ($wid | into string) $window_width
                ^niri msg action set-window-height --id ($wid | into string) $window_height

                restack $new_managed
                $new_managed

              } else if $action == "unfloat" {
                let wid = ($parts | get 1 | into int)
                let entry = ($managed | where id == $wid)
                let new_managed = ($managed | where id != $wid)

                ^niri msg action toggle-window-floating --id ($wid | into string)

                if ($entry | length) > 0 {
                  let geo = ($entry | first)
                  if $geo.fullscreen {
                    ^niri msg action fullscreen-window --id ($wid | into string)
                  } else {
                    ^niri msg action set-window-width --id ($wid | into string) ($geo.width | math round | into int | into string)
                    ^niri msg action set-window-height --id ($wid | into string) ($geo.height | math round | into int | into string)
                  }
                } else {
                  # Not a managed window: just center it after unfloating.
                  ^niri msg action center-window --id ($wid | into string)
                }

                restack $new_managed
                $new_managed

              } else if $action == "fullscreen" {
                let wid = ($parts | get 1 | into int)
                ^niri msg action fullscreen-window --id ($wid | into string)
                restack $managed
                $managed

              } else {
                $managed
              }

            } else if ($msg | str starts-with "niri:") {
              let payload = ($msg | str substring 5..)
              let event = ($payload | from json)
              let event_type = ($event | columns | first)

              if $event_type == "WindowClosed" {
                let closed_id = $event.WindowClosed.id
                if ($managed | any { |entry| $entry.id == $closed_id }) {
                  let new_managed = ($managed | where id != $closed_id)
                  restack $new_managed
                  $new_managed
                } else {
                  $managed
                }

              } else if $event_type == "WorkspaceActivated" and $event.WorkspaceActivated.focused {
                if ($managed | length) > 0 {
                  let workspaces = (^niri msg --json workspaces | from json)
                  let focused_ws = ($workspaces | where is_focused == true | first)
                  $managed | each { |entry|
                    ^niri msg action move-window-to-workspace --window-id ($entry.id | into string) --focus false ($focused_ws.idx | into string)
                  }
                }
                $managed

              } else {
                $managed
              }

            } else {
              $managed
            }
          }
    }
    _ => {
      print "Usage: window-control <float-to-corner|float-all-to-corner [proc]|fullscreen|daemon|webcam>"
      exit 1
    }
  }
}
