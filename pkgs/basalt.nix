{ pkgs }:
let
  inherit (pkgs) lib;

  # Basalt targets NVIDIA Blackwell (sm_120) and hard-requires CUDA >= 13.0
  # (see CMakeLists.txt). nixpkgs' CUDA 13.2 suite satisfies that.
  cuda = pkgs.cudaPackages_13_2;

  src = pkgs.fetchFromGitHub {
    owner = "jesdga95";
    repo = "basalt";
    rev = "31aacda2d45e6c5deba84a56eeb0e7d74e1f86e3";
    sha256 = "sha256-hdbf5PzsnStfkdmPHzGsKYUehFT8nyTqfx9nOouYNw8=";
  };

  python = pkgs.python3;

  # The server (serve/) dependencies, from requirements.txt.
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

  # The serve module as a nixpkgs python package: a pure module (no setup.py /
  # pyproject.toml in the repo), so format = "other" and installPhase copies it
  # straight into site-packages. No build, no bin launcher.
  #
  # serve/engine/modelfile.py and serve/server.py insert <root>/tools into
  # sys.path (root = two dirs above serve/engine/, i.e. site-packages once
  # installed) and import model_file / tokenizer bare, so the two tools
  # modules the server loads must be bundled alongside it.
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

  # The interpreter that runs the server: python3 with the serve module and
  # every dependency on PYTHONPATH. This is the `python3` the engine's
  # `serve` subcommand falls back to (see serve_subcommand in
  # src/program/generate.cpp: <tree>/.venv/bin/python else python3 on PATH).
  serverPython = python.withPackages (ps: deps ++ [ serve ]);

  # The engine must build with a plain C++20 GCC (upstream supports GCC or
  # Clang; its grammar headers only compile with GCC's libstdc++). The stdenv
  # GCC (15.3.0) provides matching libstdc++ headers and runtime.
  cmakeFlags = [
    # Blackwell only: the kernels use sm_120 instructions (the CMake fatals on
    # any other base arch). The fp4 target pins its own 120a-real.
    "-DCMAKE_CUDA_ARCHITECTURES=120"
  ];
in
pkgs.gccStdenv.mkDerivation {
  pname = "basalt";
  version = "0-unstable-2026-10-25";

  inherit src;

  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.pkg-config
    cuda.cuda_nvcc
  ];

  buildInputs = [
    # The full CUDA 13.2 toolkit: provides CUDA::cudart (runtime) and
    # CUDA::cublas (prefill tensor-core GEMMs) that the CMake targets link.
    cuda.cudatoolkit
  ];

  inherit cmakeFlags;

  # nixpkgs stdenv enables the `format` hardening flag by default, which the
  # gcc cc-wrapper injects as `-Wformat -Wformat-security -Werror=format-security`
  # (invisible in the displayed ninja command line). The unmodified source
  # (src/program/probe_rates.cpp: `std::fprintf(out, f, a...)` with a
  # non-literal format) trips `-Werror=format-security`, so disable just that
  # flag. Source stays unpatched; no new strict flags are added.
  hardeningDisable = [ "format" ];

  enableParallelBuilding = true;
  # Kernel parity / GPU tests need a Blackwell device; CI runs the CPU label only.
  doCheck = false;

  # nixpkgs' cmake hook defaults to a separate build dir (cd build; cmake ..),
  # so installPhase's CWD would be <src>/build while CMake writes the release
  # binaries to <src>/bin (RUNTIME_OUTPUT_DIRECTORY = ${CMAKE_SOURCE_DIR}/bin).
  # The installPhase below uses the relative path `bin/basalt`, which only
  # resolves when the CWD is the source root. Build in-source so the two agree;
  # installPhase stays unchanged.
  dontUseCmakeBuildDir = true;

  # basalt-bench and basalt-probe bake two absolute build-tree paths into the
  # binary at compile time (CMakeLists.txt: BASALT_BENCH_ENGINE is
  # $<TARGET_FILE:basalt>, BASALT_BENCH_FIXTURES is <src>/data/bench), so the
  # shipped binaries point at /build/source, which is gone once the build ends.
  # basalt-bench has no way to recover: --community refuses --engine (any
  # engine override would make a public row incomparable), and dropping the
  # defines only falls back to an empty engine path and a CWD-relative
  # data/bench. Re-bake both onto the install tree, where installPhase puts the
  # engine at $out/bin/basalt and the fixtures at $out/share/basalt/data/bench.
  patchPhase = ''
    runHook prePatch

    substituteInPlace CMakeLists.txt \
      --replace 'BASALT_BENCH_ENGINE="$<TARGET_FILE:basalt>"' \
                'BASALT_BENCH_ENGINE="'"$out/bin/basalt"'"' \
      --replace 'BASALT_BENCH_FIXTURES="''${CMAKE_CURRENT_SOURCE_DIR}/data/bench"' \
                'BASALT_BENCH_FIXTURES="'"$out/share/basalt/data/bench"'"'

    runHook postPatch
  '';

  # CMake writes every release binary to <src>/bin (RUNTIME_OUTPUT_DIRECTORY);
  # basalt-vision does the same via ${VISION_ROOT}/bin.
  installPhase = ''
    runHook preInstall

    # The CUDA engine binaries.
    install -Dm0755 bin/basalt        "$out/bin/basalt"
    install -Dm0755 bin/basalt-bench  "$out/bin/basalt-bench"
    install -Dm0755 bin/basalt-probe  "$out/bin/basalt-probe"
    install -Dm0755 bin/basalt-vision "$out/bin/basalt-vision"

    # The stable tree the server runs from: `serve.server` reads data/ relative
    # to its working directory, and the engine bakes BASALT_SOURCE_DIR at
    # compile time (the build sandbox), which does not survive install. The
    # server is launched with WorkingDirectory set to this tree (see the
    # basalt home-manager service); the serve module itself comes from
    # serverPython's site-packages, so only data/ is bundled here.
    install -d "$out/share/basalt"
    cp -a data "$out/share/basalt/data"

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
