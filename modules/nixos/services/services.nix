{ pkgs
, lib
, ...
}: {
  services = {
    timesyncd.enable = lib.mkDefault true;
    fwupd.enable = true;
    printing.enable = false;
    libinput.enable = true; # required for niri mouse handling

    atd.enable = true;
    pipewire = {
      enable = true;
    };

    openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        # Forward the caller's colour-capability hints so remote TUI apps (pi in
        # particular) keep truecolor instead of falling back to 256-colour
        # quantisation; without AcceptEnv sshd silently drops SendEnv.
        AcceptEnv = [ "COLORTERM" "KITTY_WINDOW_ID" ];
      };
    };

    dbus = {
      enable = true;
      packages = with pkgs; [
        darkman
        dconf
        gnome-keyring
        gvfs
        udisks2
        gcr_4
      ];
    };

    avahi = {
      enable = true;
      nssmdns4 = true;
      settings.publish = {
        "disable-publishing" = false;
        "publish-addresses" = true;
        "publish-workstation" = true;
      };
    };

    fail2ban = {
      enable = true;
      maxretry = 3;
      bantime = "1h";
      jails = {
        sshd.settings = {
          backend = "systemd";
          mode = "aggressive";
        };
      };
    };
  };
}
