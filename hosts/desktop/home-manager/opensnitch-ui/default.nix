{ pkgs, ... }:
{
  home.packages = [
    pkgs.opensnitch-ui-gtk4 # OpenSnitch prompt dialog (GTK4, custom)
  ];

  # One UI per machine: opensnitchd connects to the single socket its
  # Server.Address names. Declared here rather than under the system's
  # systemd.user.services so the login greeter does not start a second UI: the
  # greeter's socket in sticky /tmp can't be unlinked by this user, and the
  # session's UI then can't bind ("cannot take the socket ... it belongs to uid
  # 60578") and hits the start limit. %t is this user's runtime dir, which only
  # this user can write to, so a leftover can never outlive the session that
  # made it; the daemon side matches it in hosts/desktop/services/default.nix.
  systemd.user.services.opensnitch-ui-gtk4 = {
    Unit = {
      Description = "opensnitch-ui-gtk4 - GTK4 UI for OpenSnitch";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.opensnitch-ui-gtk4}/bin/opensnitch-ui-gtk4 --socket unix:%t/osui.sock";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
