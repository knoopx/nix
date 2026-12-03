{ pkgs }:
let
  inherit (pkgs) lib;

  cuda = pkgs.cudaPackages_13_2;
  src = pkgs.fetchFromGitHub {
    owner = "jesdga95";
    repo = "basalt";
    rev = "8529ada96fd71836c6a5958c328819d65d02f86f";
    sha256 = "sha256-kpKsmKDjO53nVWEJ2qFfyDkY0d9WK2wSzEg7OLw5KnE=";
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
    "-DBASALT_MODELS=qwen4exp;qwen35;qwen35moe;inkling2"
  ];
in
# `cuda.backendStdenv`, not `pkgs.gccStdenv`: nvcc is wrapped with the GCC this CUDA
  # version supports (15.3 for 13.2), and CMake adds that host compiler's implicit link
  # directories (`-L .../gcc-15.3.0-lib/lib`) to every target that links a CUDA library.
  # Under gccStdenv those `-L` paths precede the compiler's own, so `-lstdc++` resolves to
  # GCC 15's libstdc++ while the C++ objects come from GCC 16's headers: `basalt-gguf` and
  # `bin/basalt` then fail to link over `std::__detail::__wait_impl`/`__notify_one_impl`
  # (GLIBCXX_3.4.35, reached from `<semaphore>` in kernels/cpu/pool.hpp). The backend stdenv
  # is the same 15.3 nvcc already uses as its host compiler, so one libstdc++ is used for
  # headers, objects and links — the fix nixpkgs applies to every CUDA C++ package
  # (llama.cpp, ctranslate2, faiss): "cuda imposes an upper bound on the gcc version".
cuda.backendStdenv.mkDerivation {
  pname = "basalt";
  version = "0-unstable-2026-12-02";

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

    # The image budget is compiled in: vision::Geometry{}.max_tokens is both smart_resize's
    # ceiling and the encoder arena (load/vision.cpp takes vis_max_tokens from the same
    # struct), and no config key, model-file key or env var reaches it. The stock 4096 merged
    # tokens cap the canvas at 4.19 MP, which shrinks a 3024x1964 phone shot to 2528x1632 and
    # a 4032x3024 one to 2336x1760. 8192 = 8.39 MP: 3840x2160 then keeps its own pixels and
    # only the 32-px patch-grid snap is left. The arena doubles with the budget, and the
    # engine prints its size per ENC request.
    substituteInPlace include/basalt/vision/preprocess.hpp \
      --replace 'int max_tokens = 4096;' 'int max_tokens = 8192;'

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
