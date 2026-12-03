{pkgs}: let
  pname = "nu-jupyter-kernel";
  version = "0.1.16+0.117.0";

  src = pkgs.fetchFromGitHub {
    owner = "cptpiepmatz";
    repo = "nu-jupyter-kernel";
    rev = "nu-jupyter-kernel/v${version}";
    hash = "sha256-jHMHJBRVBfJHGwwve1an8CsDy0YJb+PIi673sDDcJ98=";
  };
in
  pkgs.rustPlatform.buildRustPackage {
    inherit pname version src;

    cargoHash = "sha256-D7dD3YIY/+WrejQhzJ87M7Ex6yR4lzak72lIDSzC7fc=";

    nativeBuildInputs = [pkgs.pkg-config];

    buildInputs = [
      pkgs.fontconfig
    ];

    meta = {
      description = "A Jupyter raw kernel for Nushell";
      homepage = "https://github.com/cptpiepmatz/nu-jupyter-kernel";
      license = pkgs.lib.licenses.mit;
      maintainers = []; # TODO: add your handle
      mainProgram = "nu-jupyter-kernel";
    };
  }
