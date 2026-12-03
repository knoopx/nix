{pkgs}: let
  pname = "gogcli";
  version = "0.48.2";

  src = pkgs.fetchFromGitHub {
    owner = "steipete";
    repo = "gogcli";
    rev = "v${version}";
    hash = "sha256-M6Dt5IzpWPbjrJ0Iryeub0l5uCMCxzeyiw1u0drKOK8=";
  };
in
  pkgs.buildGoModule {
    inherit pname version src;

    vendorHash = "sha256-ZDKRGXRFfjMp1z/aV4gBjmHY8AjCfFU3Ath8t4bwjNA=";

    subPackages = ["cmd/gog"];

    buildInputs = [
      pkgs.sqlite
    ];

    nativeBuildInputs = [
      pkgs.pkg-config
    ];

    meta = {
      description = "Google Suite CLI: Gmail, GCal, GDrive, GContacts";
      homepage = "https://github.com/steipete/gogcli";
      license = pkgs.lib.licenses.mit;
      maintainers = [];
      mainProgram = "gog";
    };
  }
