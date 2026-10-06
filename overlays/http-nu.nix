final: prev: {
  http-nu = prev.rustPlatform.buildRustPackage rec {
    pname = "http-nu";
    version = "0.18.1";

    src = prev.fetchFromGitHub {
      owner = "cablehead";
      repo = "http-nu";
      tag = "v${version}";
      hash = "sha256-Wc7Y9ILX0bWacqR5hOjgSmGocYNgotKOP4q+AbrhKFM=";
    };

    cargoHash = "sha256-2v4bEYstJ4Y62g9cQNiJbmgt3dVZJNplDDIWRuvkn/g=";

    doCheck = false;

    meta = {
      description = "Serve a Nushell closure over HTTP";
      homepage = "https://github.com/cablehead/http-nu";
      license = prev.lib.licenses.mit;
      mainProgram = "http-nu";
    };
  };
}