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
        A flag a model does not have is left out for it and named on its start line,
        so a key here must exist on every served model; a value a model refuses stops
        the start.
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
          kv = "int8"; # fp16 | int8 | q4_0 | k8v4; int8 halves the VRAM the cache takes (Flash-Next only).
          vision = "dynamic"; # off | dynamic | cpu | a GPU number (sidecar always on that card).
          idle-unload = 300; # the engine process ends; VRAM and its page-locked experts return to the OS
        };
      }
      {
        # Thinking Machines Labs Inkling 2 Mini, the official pack (Hugging Face
        # jesdga/Inkling-2-Mini-Basalt, 19.7 GB): 24 layers visited 48 times a token, 128
        # routed experts a layer (top 8), sliding-window and full attention, one card.
        # The engine needs basalt 0.5.5 or newer for the inkling2 architecture.
        id = "Inkling-2-Mini";
        name = "Inkling-2-Mini";
        artifact = "Inkling-2-Mini-NVFP4-q8.basalt";
        family = "inkling2";
        releaseDate = "2026-11-20";
        lastUpdated = "2026-11-21";
        contextWindow = 262144; # at 1048576 the engine sends 2567 of 3072 experts (12.57 GiB) to RAM as a conversation grows
        maxTokens = 32768;
        toolCall = true;
        reasoning = true; # at effort none the model still writes a short thinking block, so keep room
        inputTypes = [ "text" "image" ];
        outputTypes = [ "text" ];
        openWeights = true; # Apache-2.0
        costInput = 0.0;
        costOutput = 0.0;
        costCacheRead = 0.0;
        costCacheWrite = 0.0;
        compatSupportsDeveloperRole = true;
        compatMaxTokensField = "max_tokens";
        # every level the template names is on offer: none, minimal, low, medium, high, xhigh, max.
        thinkingLevelMap = {
          off = "none";
          minimal = "minimal";
          low = "low";
          medium = "medium";
          high = "high";
          xhigh = "xhigh";
          max = "max";
        };

        entry = {
          gpu = "0";
          kv = "fp8";
          vision = "dynamic";
          idle-unload = 300; # the engine process ends; VRAM and its page-locked experts return to the OS
        };
      }
      {
        # the new file, 2026-11-30 - mirrors the Inkling 2 Mini entry
        id = "Caveling-2-Mini-NVFP4-MX8";
        name = "Caveling-2-Mini-NVFP4-MX8";
        artifact = "Caveling-2-Mini-NVFP4-MX8.basalt";
        family = "inkling2";
        releaseDate = "2026-11-30"; # file mtime
        lastUpdated = "2026-11-30"; # file mtime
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
        # every level the template names is on offer (same as Inkling)
        thinkingLevelMap = {
          off = "none";
          minimal = "minimal";
          low = "low";
          medium = "medium";
          high = "high";
          xhigh = "xhigh";
          max = "max";
        };
        entry = {
          gpu = "0"; # one card; no kv line - the engine default applies
          vision = "dynamic";
          idle-unload = 300; # the engine process ends; VRAM and page-locked experts return to the OS
        };
      }
    ];


    basalt.engine = {
      "expert-cache" = "auto"; # blobs in VRAM; auto fills what fits after the weights, the session and the reserve.
      "prefill" = "auto"; # prompt chunk; auto takes the largest chunk the expert cache can lend.
      "resident-experts" = true; # keep the experts the GPU does not hold in page-locked RAM
      "vram-reserve-mib" = 512; # was 1000: every MiB here is taken off the expert cache before the weights load # left free on the main card; the floor is 256 (128 on Linux), a value this
      "conversation-cache-disk-mib" = 32768; # parked conversations on disk, kept across a model swap.
      "parallel" = 1;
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
        host = "127.0.0.1";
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
