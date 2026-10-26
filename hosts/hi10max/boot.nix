{pkgs, lib, ...}: {
  services = {
    # scx.enable = true;
    # scx.package = pkgs.scx_git.full;
    # scx.scheduler = "scx_lavd";
  };

  boot = {
    # 7.2.8, pinned to its source tarball.
    #
    # nixpkgs deletes the whole derivation of a kernel series once it is end of
    # life upstream: the locked 26.11pre keeps 6.1 / 6.6 / 6.12 / 6.18 / 7.3 in
    # pkgs/os-specific/linux/kernel/kernels-org.json and turns pkgs.linux_7_2
    # into a throw (pkgs/top-level/linux-kernels.nix). Asking for 7.2 therefore
    # aborted every evaluation of this host, camera stack included.
    #
    # 7.2.8 is still the right kernel here, so the source is pinned instead of
    # the nixpkgs attribute: hosts/hi10max/gc5035-camera.nix patches the GC5035 +
    # int3472 pair against the 7.2.8 in-tree led.c (the v7.0 led.c does not even
    # compile against 7.2.8), and moving to 7.3 would re-open that work.
    #
    # pkgs.buildLinux is nixpkgs' own kernel builder (linux-kernels.nix:
    # `buildLinux = callPackage .../kernel/generic.nix { }`), so the config stays
    # nixpkgs' common config, PINCTRL_ALDERLAKE=y still goes in through
    # structuredExtraConfig, and linuxPackagesFor gives the out-of-tree camera
    # and v4l2loopback modules a kernel to build against — the NixOS "pinning a
    # kernel version" pattern. It is a derivation, so boot.kernelPackages' `apply`
    # re-override still works.
    #
    # lib.mkForce: the shared modules/nixos/system/boot.nix also defines
    # boot.kernelPackages (plain definition); the option is unique, so the host
    # pin has to force over the shared default.
    kernelPackages = lib.mkForce (lib.recurseIntoAttrs (
      pkgs.linuxPackagesFor (
        pkgs.buildLinux {
          version = "7.2.8";
          modDirVersion = "7.2.8";
          # kernel.org's published sha256 for this tarball.
          src = pkgs.fetchurl {
            url = "mirror://kernel/linux/kernel/v7.x/linux-7.2.8.tar.xz";
            hash = "sha256-0h8rwp1zipb0szf3y05pbmqyscdi4902x239bid7rbfifflxbs0j";
          };
          # The two config-enabling patches nixpkgs carries on its 7.x kernels.
          kernelPatches = [
            pkgs.kernelPatches.bridge_stp_helper
            pkgs.kernelPatches.request_key_helper
          ];
          structuredExtraConfig = {
            PINCTRL_ALDERLAKE = lib.kernel.yes;
          };
          extraMeta.branch = "7.2";
        }
      )
    ));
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
