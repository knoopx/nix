{pkgs, lib, ...}: {
  services = {
    # scx.enable = true;
    # scx.package = pkgs.scx_git.full;
    # scx.scheduler = "scx_lavd";
  };

  boot = {
    # No kernel pin here: this host takes the shared boot.kernelPackages from
    # modules/nixos/system/boot.nix (pkgs.linuxPackages_zen), the same kernel the
    # desktop, minibookx and vm hosts run.
    #
    # The old pin to 7.2.8 (built from its kernel.org tarball with buildLinux) is
    # gone: it existed because nixpkgs dropped the EOL 7.2 series, and it dragged
    # in a hand-written fetchurl hash that nix now rejects as a malformed SRI
    # value, which broke evaluation of the whole system.
    kernelModules = ["kvm-intel"];
    extraModulePackages = [];

    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "usb_storage"
        "sd_mod"
        "sdhci_pci"
        "dm_crypt"
        "cryptd"
      ];
    };

    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };

    plymouth.enable = lib.mkForce false;
  };
}
