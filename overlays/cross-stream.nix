final: prev: {
  cross-stream = prev.rustPlatform.buildRustPackage rec {
    pname = "cross-stream";
    version = "0.16.0";

    src = prev.fetchFromGitHub {
      owner = "cablehead";
      repo = "xs";
      rev = "v${version}";
      hash = "sha256-xwhb8VTCuS6ZTL0DHAitFMP6cG0171hBsqmW1GZKv4g=";
    };

    cargoLock = {
      lockFile = src + "/Cargo.lock";
    };

    nativeBuildInputs = [ prev.rustPlatform.cargoSetupHook ]
      ++ [ prev.pkg-config prev.cmake prev.perl ];

    buildInputs = [ prev.sqlite ];

    doCheck = false;

    meta = with prev.lib; {
      description = "An event stream store for personal, local-first use";
      homepage = "https://github.com/cablehead/xs";
      license = licenses.mit;
      mainProgram = "xs";
    };
  };
}