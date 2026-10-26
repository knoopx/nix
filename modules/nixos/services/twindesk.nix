{ inputs
, lib
, pkgs
, ...
}: {
  imports = [ inputs.twindesk.nixosModules.twindesk ];

  services.twindesk = {
    enable = lib.mkDefault true;
    package = inputs.twindesk.packages.${pkgs.stdenv.hostPlatform.system}.default;
    virtualCamera = lib.mkDefault false;
  };
}
