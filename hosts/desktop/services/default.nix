{ config, ... }: {
  services = {
    udev.extraRules = ''
      # Disable ASUS USB Audio
      SUBSYSTEM=="usb", ATTR{idVendor}=="0b05", ATTR{idProduct}=="1b9b", ATTR{authorized}="0"

      # Block usb1-port11 — phantom detection / enumeration failure causing 1min shutdown hang
      SUBSYSTEM=="usb", KERNEL=="1-11", ATTR{authorized}="0"
    '';

    plex = {
      enable = true;
      group = "wheel";
      user = config.defaults.username;
    };

    traefik-proxy = {
      enable = true;
      domain = "knoopx.net";
    };


    opensnitch = {
      enable = true;
      # The UI listens on a socket in the user's own runtime dir (see
      # hosts/desktop/home-manager/opensnitch-ui), not the shared default
      # /tmp/osui.sock: /tmp is sticky, so a socket another user left there —
      # the login greeter starts a UI too — can never be reclaimed by this
      # user. opensnitchd runs as root, so /run/user/<uid> (0700) is reachable.
      settings.Server.Address =
        let
          # users.users.<name>.uid is null unless pinned: NixOS gives the first
          # normal user uid 1000 at activation, which is what this resolves to.
          uid = config.users.users.${config.defaults.username}.uid;
        in
        "unix:///run/user/${if uid == null then "1000" else toString uid}/osui.sock";
    };
  };
}
