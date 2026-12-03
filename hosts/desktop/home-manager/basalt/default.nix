{ pkgs
, lib
, config
, ...
}:
let
  modelType = lib.types.submodule {
    options = {
      id = lib.mkOption {
        type = lib.types.str;
        description = ''
          The id pi requests (local/<id> in models.json and settings.json). A basalt
          request picks a model by alias, so it stays equal to name.
        '';
      };
      name = lib.mkOption {
        type = lib.types.str;
        description = ''
          The model name, used as the config entry's alias: the name the API reports
          and a request's model field matches.
        '';
      };
      artifact = lib.mkOption {
        type = lib.types.str;
        description = "The .basalt filename in the models dir; the entry's model path is built from it.";
      };

      entry = lib.mkOption {
        type = lib.types.attrs;
        default = { };
        description = ''
          This model's keys in the config file's models list: its own engine flags
          (which win over the shared engine block) and the per-model server options.
          The entry's model path and alias are derived from artifact and name, and a
          key named here overrides them.
        '';
      };

      family = lib.mkOption {
        type = lib.types.str;
        default = "qwen3.8";
        description = "Model family pi groups it under.";
      };
      releaseDate = lib.mkOption { type = lib.types.str; default = "2026-08-26"; description = "Pack release date."; };
      lastUpdated = lib.mkOption { type = lib.types.str; default = "2026-10-23"; description = "Last pack update."; };
      contextWindow = lib.mkOption {
        type = lib.types.int;
        default = 262144;
        description = "Context in tokens: pi gets it as contextWindow and the config file gets it as this model's max-context, derived from here.";
      };
      maxTokens = lib.mkOption { type = lib.types.int; default = 32768; description = "Largest output pi asks for."; };
      toolCall = lib.mkOption { type = lib.types.bool; default = true; description = "Serves tool calls."; };
      reasoning = lib.mkOption { type = lib.types.bool; default = true; description = "Serves thinking blocks."; };
      inputTypes = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "text" "image" ];
        description = "Input types (image needs the entry's vision).";
      };
      outputTypes = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ "text" ]; description = "Output types."; };
      openWeights = lib.mkOption { type = lib.types.bool; default = true; description = "Open weights."; };
      costInput = lib.mkOption { type = lib.types.float; default = 0.0; description = "Cost per input token (free: 0)."; };
      costOutput = lib.mkOption { type = lib.types.float; default = 0.0; description = "Cost per output token (free: 0)."; };
      costCacheRead = lib.mkOption { type = lib.types.float; default = 0.0; description = "Cost per cached input token read."; };
      costCacheWrite = lib.mkOption {
        type = lib.types.float;
        default = 0.0;
        description = "Cost per cached input token written.";
      };
      compatSupportsDeveloperRole = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Accepts the developer role.";
      };
      compatMaxTokensField = lib.mkOption {
        type = lib.types.str;
        default = "max_tokens";
        description = "The output-cap field the API reads.";
      };
      thinkingLevelMap = lib.mkOption {
        type = lib.types.attrs;
        default = {
          off = null;
          minimal = null;
          low = "low";
          medium = "medium";
          high = null;
          xhigh = "xhigh";
          max = null;
        };
        description = "pi's thinking levels as the API names them (null: not offered).";
      };
    };
  };
in
{
  options.basalt = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the basalt local inference engine (NVIDIA Blackwell) and its server config.";
    };
    models = lib.mkOption {
      type = lib.types.listOf modelType;
      default = [ ];
      description = ''
        The served models: one entry per model in the config file's models list. The
        router loads one at a time and a request's model field (the alias, i.e. the
        model's name) picks it, so every entry shares one GPU and pays for the swap
        between it and the next. The first entry is the model pi asks for by default,
        so put the everyday one there.
      '';
    };
    engine = lib.mkOption {
      type = lib.types.attrs;
      default = { };
      description = ''
        The config file's shared engine block: flags for every model that takes them.
        Per upstream's checks at start: a flag the engine knows but this model does not
        take is left out for it and named on a start line; an unknown name stops the
        start, and so does a value a model refuses. So every key here must be a real
        engine flag - there is no "parallel", the slot knob is the entry option
        "max-running" - and a flag only one model has (resident-experts, prefill: all
        Flash-Next only) belongs in that model's own entry.
      '';
    };
  };

  config = lib.mkIf config.basalt.enable {
    home.packages = [ pkgs.basalt ];

    assertions = [{
      assertion = config.basalt.models != [ ];
      message = "basalt.models is empty: the config file's models list needs at least one served model.";
    }];

    basalt.models = [
      {
        id = "Qwen3.8-FN-GSQ-RCO-IQ3_S";
        name = "Qwen3.8-FN-GSQ-RCO-IQ3_S";
        artifact = "Qwen3.8-FN-GSQ-RCO-IQ3_S.v2.basalt";
        family = "qwen3.8";
        releaseDate = "2026-08-26";
        lastUpdated = "2026-10-23";
        contextWindow = 262144;
        maxTokens = 32768;
        toolCall = true;
        reasoning = true;
        inputTypes = [ "text" "image" ];
        outputTypes = [ "text" ];
        openWeights = true;
        costInput = 0.0;
        costOutput = 0.0;
        costCacheRead = 0.0;
        costCacheWrite = 0.0;
        compatSupportsDeveloperRole = true;
        compatMaxTokensField = "max_tokens";
        thinkingLevelMap = {
          off = null;
          minimal = null;
          low = "low";
          medium = "medium";
          high = null;
          xhigh = "xhigh";
          max = null;
        };

        entry = {
          gpu = "0"; # the cards as nvidia-smi numbers them; the first is the main card, "auto" every Blackwell card.
          kv = "int8"; # fp16 | int8 | q4_0 | k8v4 | k8v5; int8 halves the VRAM the cache takes and keeps the shared-window attention kernel the parallel slots run through (the 4-bit and k8v formats have none and just take turns on one stream).
          vision = "dynamic"; # off | dynamic | cpu | a GPU number (sidecar always on that card).
          idle-unload = 300; # the engine process ends; VRAM and its page-locked experts return to the OS
          "prefill" = "auto"; # prompt chunk, auto = the largest the expert cache can lend. Flash-Next only, so it lives here, not in the shared engine block.
          "resident-experts" = true; # the experts the card does not hold, in page-locked RAM. Flash-Next only.
          # max-running (1..64) stays unset on purpose: above a 32,768 context the elastic KV
          # already serves several requests at once with no setting, and this key only caps them.
        };
      }
      {
        # Qwen's first open Qwen4 (Hugging Face Qwen/Qwen4-35B-A3B, 2026-12-03, Apache-2.0): 35B,
        # 3B active, on qwen4exp - the architecture the Flash-Next pack runs: 40 layers (30 gated
        # delta-net, 10 Qwen sparse attention with an indexer), 256 routed experts a layer (top 8)
        # plus one shared, native context 1048576. Upstream publishes no pack for this one: the file
        # is a local tools/convert/convert.py run on Qwen's BF16 checkpoint (experts NVFP4, dense
        # projections Q6_K/Q8_0, n-gram table Q8_0) with RadixArk's DFlash 2 block drafter attached
        # as its dflash2 section, which the engine drafts with on one card instead of the pack's MTP.
        # RadixArk's NVFP4 checkpoint converts with the same command and its calibrated expert scales
        # score closer to BF16, so take it if the pack is ever rebuilt. 46.2 GB on one card: 16.9 GiB
        # of experts, which a 32 GB card holds all of, and 23.1 GiB of GGUF, mostly the 21.7 GiB
        # n-gram table the engine reads off the SSD row by row (its default --ple-io direct). The
        # expert profile for this shape (data/profiles/qwen4exp-40x256.prof) ships with the engine.
        # Upstream's figures are an RTX 5090, int8 KV, --max-context 262144, one request at a
        # time: 500 tok/s on a conversation, 1,028 on structured output, 16.4k reading a prompt,
        # against this card's ~170 and 2.5k on the Flash-Next pack above. Parallel work pays here:
        # the same card totals 417 / 924 / 1,278 tok/s at 1 / 8 / 32 requests at once, so several
        # agents share the pack instead of queueing behind one another. It needs no setting: the
        # model makes up to 64 slots from its KV pool, and max-running only caps them.
        id = "Qwen4-35B-A3B";
        name = "Qwen4-35B-A3B";
        artifact = "Qwen4-35B-A3B-NVFP4.basalt";
        family = "qwen4";
        releaseDate = "2026-12-03";
        lastUpdated = "2026-12-05"; # the converted file's date
        contextWindow = 1048576; # the pack's native window: the guide takes max-context up to 1,048,576 with int8 KV, and every slot reaches the whole context. The KV cache grows with it, so the start log's KV pool line says how many slots that width leaves beside one long conversation.
        maxTokens = 32768;
        toolCall = true; # <tool_call> calls, read by the Qwen4 dialect (serve/models/qwen4.py)
        reasoning = true;
        inputTypes = [ "text" "image" ]; # the pack also reads video, with FFmpeg on the machine
        outputTypes = [ "text" ];
        openWeights = true;
        costInput = 0.0;
        costOutput = 0.0;
        costCacheRead = 0.0;
        costCacheWrite = 0.0;
        compatSupportsDeveloperRole = true;
        compatMaxTokensField = "max_tokens";
        thinkingLevelMap = {
          off = null;
          minimal = null;
          low = "low";
          medium = "medium"; # the Qwen4 encoder has no medium: it takes high, its default
          high = null;
          xhigh = "xhigh";
          max = null;
        };

        entry = {
          gpu = "0"; # one card: the drafter it carries runs with no layer split, and 32 GB holds its experts
          kv = "int8"; # fp16 (the engine's default) or int8; the guide recommends int8 at this width
          vision = "dynamic"; # the encoder borrows expert-cache slots, so it holds no VRAM between images
          idle-unload = 300; # 46 GB: the card and the page-locked experts are better free between models
        };
      }
    ];


    # Only keys that are real engine flags and that every served model takes. An unknown
    # name in this block stops the start for every model, so "parallel" is gone: the engine
    # has no --parallel, and the slot knob is the entry option "max-running", whose default
    # is already the model's most slots (64), i.e. parallel work with nothing set.
    basalt.engine = {
      "expert-cache" = "auto"; # blobs in VRAM; auto fills what fits after the weights, the session and the reserve.
      "vram-reserve-mib" = 700; # upstream's default and the figure in its one-GPU-32GB example: VRAM kept free on the main card for graphs, scratch and the head. The floor is 128 on Linux (below it the driver pages GPU memory) and the kernels raise it to at least 320 from four slots up; 512 was neither the default nor a measured need, and every MiB here comes off the expert cache - so set the docs' 700 and let expert-cache auto take the rest.
      "conversation-cache-disk-mib" = 32768; # parked conversations on disk, kept across a model swap.
    };


    xdg.dataFile."basalt/basalt_config.json".text = lib.toJSON {
      version = 2;

      models = map
        (model: {
          model = "${config.xdg.dataHome}/basalt/models/${model.artifact}";
          alias = model.name;
          "max-context" = model.contextWindow;
        } // model.entry)
        config.basalt.models;

      engine = config.basalt.engine;

      server = {
        # 0.0.0.0: reachable from the other tailnet devices (desktop.tail7abf.ts.net:5090,
        # 100.72.215.35:5090) as well as this machine, so pi's localhost baseUrl keeps working.
        # The wildcard also serves the LAN (192.168.2.36:5090) with no key: pass
        # --api-key-file in the service argv to gate it, and --allowed-host for the MagicDNS name.
        host = "0.0.0.0";
        port = 5090;
      };
    };

    home.services.basalt = {
      process.argv = [
        "${pkgs.basalt.serverPython}/bin/python3"
        "-m"
        "serve.server"
        "--engine-bin"
        "${pkgs.basalt}/bin/basalt"
        "--config"
        "${config.xdg.dataHome}/basalt/basalt_config.json"
        "--lazy" # start unloaded; a model loads on its first request
      ];

      systemd.services."" = {
        description = "Basalt local inference server";
        serviceConfig = {
          # the engine reads its data (profiles, bench fixtures) from the directory
          # above its binary, so the server runs from the package root
          WorkingDirectory = "${pkgs.basalt}";
          Restart = "on-failure";
          RestartSec = "5";
        };
      };
    };
  };
}
