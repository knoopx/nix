#!/usr/bin/env nu

let program_name = if $env.PROGRAM_NAME? != null { $env.PROGRAM_NAME } else { "session-control" }

# Same notification pattern as virtual-keyboard-control: notify-send (libnotify)
# talks to the mako daemon over the session bus; point it at the bus socket
# explicitly because the service env may not have DBUS_SESSION_BUS_ADDRESS.
def notify [msg: string] {
  $env.DBUS_SESSION_BUS_ADDRESS = $"unix:path=($env.XDG_RUNTIME_DIR)/bus"
  ^notify-send "Keep awake" $msg
}

def main [action: string] {
  match $action {
    "lock" => { hyprlock }
    "logout" => { niri msg action quit }
    "suspend" => { systemctl suspend }
    "hibernate" => { systemctl hibernate }
    "reboot" => { systemctl reboot }
    "poweroff" => { systemctl poweroff }
    "keep-awake" => {
      # Toggle an idle inhibitor lock so swayidle's timeouts (monitor-off,
      # then lock) hold off while the session is meant to stay awake. The
      # lock lives in its own transient systemd user unit, so it outlives
      # the click that started it and can be stopped by name. systemd-inhibit
      # is in runtimeInputs via pkgs.systemd; no new wrapper deps.
      let active = (^systemctl --user is-active --quiet kOS-keep-awake | complete)
      if $active.exit_code == 0 {
        ^systemctl --user stop kOS-keep-awake
        notify "off — idle inhibitors released"
        print "Keep awake off — idle inhibitors released"
      } else {
        ^systemd-run --user --quiet --collect --unit=kOS-keep-awake --description="Keep awake: hold off idle" systemd-inhibit --what=idle --mode=block --who="kOS keep awake" --why="Keep awake: holding off idle" sleep infinity
        notify "on — idle held off"
        print "Keep awake on — idle held off"
      }
    }
    _ => {
      print $"Usage: ($program_name) lock|logout|suspend|hibernate|reboot|poweroff|keep-awake"
      exit 1
    }
  }
}
