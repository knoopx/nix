{ pkgs }:
let
  pname = "deckcraft";
  version = "0.20.0";
  # NVIDIA Vulkan ICD (share/vulkan/icd.d/nvidia_icd.json + lib/libGLX_nvidia.so.0).
  # In current nixpkgs the driver lives under linuxPackages, and its src is
  # gated on acceptLicense (the repo config only sets allowUnfree).
  nvidiaX11 = pkgs.linuxPackages.nvidia_x11_latest.override { acceptLicense = true; };

  # Runtime dlopen libraries: winit opens windows through the Wayland/X11
  # client libs, wgpu renders through the EGL/Vulkan loaders, and rfd's file
  # dialogs reach xdg-desktop-portal via libdbus-1 — none of which a plain
  # invocation under Nix finds, so the wrapper must export them.
  runtimeLibs = [
    pkgs.wayland
    pkgs.libxkbcommon
    pkgs.libglvnd
    pkgs.vulkan-loader
    nvidiaX11
    pkgs.dbus
    pkgs.libx11
    pkgs.libxcursor
    pkgs.libxi
    pkgs.libxrandr
    pkgs.libxrender
    pkgs.libxext
    pkgs.libxcb
  ];
in
pkgs.rustPlatform.buildRustPackage (finalAttrs: {
  inherit pname version;

  src = pkgs.fetchFromGitHub {
    owner = "storytold";
    repo = "deckcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-VnxdvFL2BnUz8tuuaynazPCet/RxPgy+uAv4kXY5AGk=";
  };

  cargoHash = "sha256-JpncnX153QBLRVOLgAA0dhv20Xtju5SVFFCi1pxdBRw=";

  # Build only the native apps; skip xtask.
  cargoBuildFlags = [
    "-p"
    "deckcraft"
    "-p"
    "deckcraft-cli"
  ];

  doCheck = false;

  # `cargo vendor` only packs packages in the dependency graph, so the
  # [patch.crates-io] entries cargo marks as [[patch.unused]] in Cargo.lock
  # (here: egui_demo_lib, egui_extras, egui_inspection,
  # egui_system_font_provider) have no crate directory in the vendored source,
  # and the offline build aborts with
  #   error: patch location `https://github.com/storytold/egui.git?rev=...'
  #          does not contain packages matching `egui_demo_lib'
  # Drop exactly those entries, scoped to the [patch...] tables: egui_extras is
  # patched *and* declared in [workspace.dependencies], and only the patch line
  # may go. Cargo.lock is untouched, so cargoHash (vendor tree from the
  # unpatched src) holds.
  postPatch = ''
    patchUnused=$(mktemp)
    sed -n '/^\[\[patch\.unused\]\]/{n;s/^name = "\(.*\)"$/\1/p;}' Cargo.lock > "$patchUnused"
    if [ -s "$patchUnused" ]; then
      echo "Dropping [patch.*] entries cargo marks as unused: $(tr '\n' ' ' < "$patchUnused")"
      awk '
        NR == FNR { drop[$0] = 1; next }
        /^\[/ { inPatch = ($0 ~ /^\[patch([^A-Za-z0-9_-]|$)/) }
        {
          key = $0
          sub(/^[ \t]*/, "", key)
          eq = index(key, "=")
          if (inPatch && eq > 0) {
            sub(/[ \t]*=.*$/, "", key)
            gsub(/^"|"$/, "", key)
            if (key in drop) { print "  dropped: " $0 > "/dev/stderr"; next }
          }
          print
        }
      ' "$patchUnused" Cargo.toml > Cargo.toml.patched
      mv Cargo.toml.patched Cargo.toml
    fi
  '';

  nativeBuildInputs = [ pkgs.makeWrapper pkgs.pkg-config ];

  # cpal -> alsa-sys discovers the ALSA dev libraries via pkg-config.
  buildInputs = [ pkgs.alsa-lib ];

  postInstall = ''
    install -Dm644 packaging/linux/ai.storyteller.deckcraft.desktop \
      $out/share/applications/ai.storyteller.deckcraft.desktop
    # The upstream entry launches by bare name; point it at the wrapped binary.
    # TryExec must go first: "Exec=deckcraft" is a substring of
    # "TryExec=deckcraft", so replacing Exec first would rewrite the TryExec
    # line and the --replace-fail check below would no longer match.
    substituteInPlace $out/share/applications/ai.storyteller.deckcraft.desktop \
      --replace-fail "TryExec=deckcraft" "TryExec=$out/bin/deckcraft" \
      --replace-fail "Exec=deckcraft" "Exec=$out/bin/deckcraft"
    for size in 16 24 32 48 64 128 256 512; do
      install -Dm644 \
        assets/app-icon/hicolor/$size\x$size/apps/ai.storyteller.deckcraft.png \
        $out/share/icons/hicolor/$size\x$size/apps/ai.storyteller.deckcraft.png
    done
    wrapProgram $out/bin/deckcraft \
      --set VK_ICD_FILENAMES "${nvidiaX11}/share/vulkan/icd.d/nvidia_icd.json" \
      --suffix LD_LIBRARY_PATH : "${pkgs.lib.makeLibraryPath runtimeLibs}"
  '';

  meta = {
    description = "Open-source, clean-room reimplementation of Microsoft PowerPoint in pure Rust (part of ArtCraft)";
    homepage = "https://github.com/storytold/deckcraft";
    changelog = "https://github.com/storytold/deckcraft/releases/tag/v${finalAttrs.version}";
    license = with pkgs.lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "deckcraft";
    maintainers = [ ];
    platforms = pkgs.lib.platforms.unix;
  };
})
