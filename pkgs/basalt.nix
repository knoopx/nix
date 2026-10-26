{ pkgs }:
let
  inherit (pkgs) lib;

  cuda = pkgs.cudaPackages_13_2;
  src = pkgs.fetchFromGitHub {
    owner = "jesdga95";
    repo = "basalt";
    rev = "6809edfae74de8b49662e2e1afecdb6456670ac5";
    sha256 = "sha256-+SftW1pUSuyGt4v8ZO0lJrw1rVrouHLBhKAv7fYdGCw=";
  };

  python = pkgs.python3;

  deps = with pkgs.python3Packages; [
    numpy
    jinja2
    markupsafe
    regex
    pyyaml
    tqdm
    pillow
    psutil
  ];

  serve = python.pkgs.buildPythonPackage {
    pname = "basalt-serve";
    version = "0.0.1";
    inherit src;
    format = "other";
    buildPhase = ''
      runHook preBuild
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/${python.sitePackages}/tools"
      cp -a serve "$out/${python.sitePackages}/serve"
      cp -a tools/model_file.py tools/tokenizer.py "$out/${python.sitePackages}/tools/"
      runHook postInstall
    '';
    doCheck = false;
    doInstallCheck = false;
    meta = {
      description = "Basalt OpenAI/Anthropic-compatible Python server (serve module)";
      homepage = "https://github.com/jesdga95/basalt";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
    };
  };


  serverPython = python.withPackages (ps: deps ++ [ serve ]);

  cmakeFlags = [

    "-DCMAKE_CUDA_ARCHITECTURES=120"
  ];
in
pkgs.gccStdenv.mkDerivation {
  pname = "basalt";
  version = "0-unstable-2026-11-15";

  inherit src;

  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.pkg-config
    pkgs.makeWrapper
    cuda.cuda_nvcc
  ];

  buildInputs = [
    cuda.cudatoolkit
  ];

  inherit cmakeFlags;

  hardeningDisable = [ "format" ];
  enableParallelBuilding = true;
  doCheck = false;
  dontUseCmakeBuildDir = true;

  # Upstream dropped the compiled-in BASALT_SOURCE_DIR: the engine now finds its own
  # tree with platform::install_root() — the directory above the binary, which here is
  # $out — and reads its expert profiles from $out/data/profiles. So data goes in
  # $out/data, and only the two benchmark paths are left to rewrite.
  patchPhase = ''
    runHook prePatch

    substituteInPlace CMakeLists.txt \
      --replace 'BASALT_BENCH_ENGINE="$<TARGET_FILE:basalt>"' \
                'BASALT_BENCH_ENGINE="'"$out/bin/basalt"'"' \
      --replace 'BASALT_BENCH_FIXTURES="''${CMAKE_CURRENT_SOURCE_DIR}/data/bench"' \
                'BASALT_BENCH_FIXTURES="'"$out/data/bench"'"'

    runHook postPatch
  '';

  installPhase = ''
    runHook preInstall

    install -Dm0755 bin/basalt        "$out/bin/basalt"
    install -Dm0755 bin/basalt-bench  "$out/bin/basalt-bench"
    install -Dm0755 bin/basalt-probe  "$out/bin/basalt-probe"
    install -Dm0755 bin/basalt-vision "$out/bin/basalt-vision"

    # the shipped expert profiles (data/profiles/<family>.prof), read from install_root()/data
    cp -a data "$out/data"

    runHook postInstall
  '';

  passthru = {
    inherit cuda serve serverPython;
  };

  meta = {
    description = "Local inference engine for the Qwen3.8-Flash-Next MoE model on NVIDIA Blackwell (sm_120), with an OpenAI/Anthropic-compatible Python server";
    homepage = "https://github.com/jesdga95/basalt";
    license = lib.licenses.mit;
    maintainers = [ ];
    mainProgram = "basalt";
    platforms = [ "x86_64-linux" ];
  };
}
