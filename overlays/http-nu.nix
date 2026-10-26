final: prev: {
  http-nu = prev.rustPlatform.buildRustPackage rec {
    pname = "http-nu";
    version = "0.19.0";

    src = prev.fetchFromGitHub {
      owner = "cablehead";
      repo = "http-nu";
      tag = "v${version}";
      hash = "sha256-aiFZ5Liql+KjQ+W+5PSPZZtVMF0jnc5zMEeJw+yklo4=";
    };

    cargoHash = "sha256-UUxam6cF00h6qQpUQVfFg/MhlvK0b6HKlqd+tcf3oEw=";

    doCheck = false;

    meta = {
      description = "Serve a Nushell closure over HTTP";
      homepage = "https://github.com/cablehead/http-nu";
      license = prev.lib.licenses.mit;
      mainProgram = "http-nu";
    };
  };
}