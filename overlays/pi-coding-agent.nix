final: prev:
let
  piPatch = final.fetchurl {
    url = "https://github.com/earendil-works/pi/compare/main...knoopx:pi-coding-agent:main.patch";
    name = "pi-coding-agent-patch";
    sha256 = "sha256-HsHkS3EBHVMatiQBOoS4Owy97rMl+gBAA0wjO68MELA=";
  };
in
{
  pi-coding-agent = prev.pi-coding-agent.overrideAttrs (old:
    let
      aotPhase = ''
        local root="$(pwd)"
        local agent="$root/packages/coding-agent"
        local piexe="$out/bin/pi"
        cd "$agent"

        # bun >= 1.4: AOT is the --bytecode build flag (see below); the legacy
        # BUN_AOT / BUN_AOT_JIT / BUN_STATIC_HEAP knobs no longer exist and only
        # trigger a "must be prefixed with BUN_JSC_" warning. BUN_JSC_useJIT is a
        # real JSC option. Re-check knob names against `strings $(bun) | grep JSC_`
        # after any bun bump.
        export BUN_JSC_useJIT=0

        local entries=(dist/bun/cli.js src/utils/image-resize-worker.ts)
        [ -f src/extensions/codemode/worker.ts ] && entries+=(src/extensions/codemode/worker.ts)

        bun build --compile \
          --no-compile-autoload-bunfig --no-compile-autoload-dotenv \
          --target="bun-linux-x64" \
          --bytecode --format=esm \
          --compile-exec-argv=--smol \
          ''${entries[@]} --outfile "$piexe"

        cp "$agent/package.json" "$agent/README.md" "$agent/CHANGELOG.md" "$out/bin/"
        mkdir -p "$out/bin/theme" "$out/bin/assets" "$out/bin/export-html/vendor" \
          "$out/bin/native/linux/prebuilds"
        cp "$agent"/src/modes/interactive/theme/*.json "$out/bin/theme/"
        cp "$agent"/src/modes/interactive/assets/* "$out/bin/assets/"
        cp "$agent"/src/core/export-html/template.html \
          "$agent"/src/core/export-html/template.css \
          "$agent"/src/core/export-html/template.js "$out/bin/export-html/"
        cp "$agent"/src/core/export-html/vendor/*.js "$out/bin/export-html/vendor/"
        cp "$root/node_modules/@silvia-odwyer/photon-node/photon_rs_bg.wasm" "$out/bin/"
        cp -R "$root/packages/tui/native/linux/prebuilds/linux-x64" "$out/bin/native/linux/prebuilds/"
      '';
    in
    {
      # patches = (old.patches or [ ]) ++ [ piPatch ];
      nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ final.bun ];
      postInstall = (old.postInstall or "") + aotPhase;
    });
}
