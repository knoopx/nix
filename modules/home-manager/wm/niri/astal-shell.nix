{
  nixosConfig,
  nix-colors,
  pkgs,
  lib,
  ...
}: let
  palette = nixosConfig.defaults.colorScheme.palette;

  # Helper function to create rgba strings from hex colors
  rgba = hex: alpha: let
    rgb = nix-colors.lib.conversions.hexToRGB hex;
  in "rgba(${toString (builtins.elemAt rgb 0)}, ${toString (builtins.elemAt rgb 1)}, ${toString (builtins.elemAt rgb 2)}, ${toString alpha})";
in {
  services.astal-shell = {
    enable = true;

    # Configure theme
    theme = {
      background = {
        primary = rgba palette.base02 1.0;
        secondary = rgba palette.base03 1.0;
      };
      text = {
        primary = rgba palette.base05 1.0;
        secondary = rgba palette.base04 0.7;
        focused = rgba palette.base05 1.0;
        unfocused = rgba palette.base04 0.7;
      };
      accent = {
        primary = rgba palette.base0D 1.0;
        secondary = rgba palette.base02 1.0;
        border = rgba palette.base04 1.0;
        overlay = rgba palette.base00 0.7;
      };
      status = {
        success = rgba palette.base0B 1.0;
        warning = rgba palette.base0A 1.0;
        error = rgba palette.base08 1.0;
      };
    };

    # Setting quickSettings replaces the package default list wholesale, so
    # the stock shutdown/reboot/logout buttons are restated here after the
    # keep-awake toggle.
    quickSettings = [
      {
        id = "keep-awake";
        # Real Adwaita icon (resolved through MoreWaita's Inherits): sunrise
        # reads as awake, against the moon = sleep.
        icon = "daytime-sunrise-symbolic";
        label = "Keep awake — inhibit sleep";
        # Toggles an idle inhibitor lock (transient systemd user unit
        # kOS-keep-awake) so swayidle's monitor-off and lock timeouts hold off.
        command = [ (lib.getExe pkgs.session-control) "keep-awake" ];
        confirm = false;
      }
      {
        id = "shutdown";
        icon = "system-shutdown-symbolic";
        label = "Shutdown";
        command = ["systemctl" "poweroff"];
        confirm = true;
      }
      {
        id = "reboot";
        icon = "system-reboot-symbolic";
        label = "Reboot";
        command = ["systemctl" "reboot"];
        confirm = true;
      }
      {
        id = "logout";
        icon = "system-log-out-symbolic";
        label = "Logout";
        command = ["niri" "msg" "action" "quit" "-s"];
        confirm = true;
      }
    ];
  };

}
