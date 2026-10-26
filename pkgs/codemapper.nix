{pkgs}: let
  pname = "codemapper";
  version = "0-unstable-2026-11-12";

  src = pkgs.fetchFromGitHub {
    owner = "p1rallels";
    repo = "codemapper";
    rev = "915e0ece8139b99b8fd01f6a07c00740741c0e53";
    sha256 = "sha256-xaZsaTvW03cnD6LfJYlagW3RVV/+y6nSKab/XR0aPLY=";
  };
in
  pkgs.rustPlatform.buildRustPackage {
    inherit pname version src;

    cargoHash = "sha256-Tv5392d3JMbldrmCMI+aWpab1x1eHJ15xPtZA/BPJ1w=";

    doCheck = false;

    meta = {
      description = "Code intelligence on your CLI for AI agents";
      homepage = "https://github.com/p1rallels/codemapper";
      license = pkgs.lib.licenses.unfree; # No license specified
      maintainers = [];
      mainProgram = "cm";
    };
  }
