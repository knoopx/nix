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
        description = "Context window in tokens; keep it at the entry's max-context.";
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
          max-context = 262144; # tokens; above 32768 the KV cache is elastic (grows from a 32768-cell floor).
          vision = "dynamic"; # off | dynamic | cpu | a GPU number (sidecar always on that card).
          idle-sleep = 300; # free the VRAM after this many idle seconds; the next request wakes it in seconds.
        };
      }


      {
        id = "Swift-1.5-Qwen3.8-27B-NVFP4";
        name = "Swift-1.5-Qwen3.8-27B-NVFP4";
        artifact = "Swift-1.5-Qwen3.8-27B-NVFP4.basalt";
        family = "qwen3.8";
        releaseDate = "2026-11-16";
        lastUpdated = "2026-11-16";
        contextWindow = 262144 / 2;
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
          gpu = "0"; # one card holds the whole dense model; a second Blackwell card would be the prompt line.
          kv = "int8"; # fp16 | int8; int8 is the only format whose cache reaches the model's 262144 on a 32 GB card.
          max-context = 262144 / 2; # tokens; above 32768 the KV cache is elastic (grows from a 32768-cell floor).
          vision = "dynamic"; # the checkpoint's BF16 Qwen3-VL tower, loaded to the card per request.
          idle-sleep = 300;
        };
      }

    ];


    basalt.engine = {
      "expert-cache" = "auto"; # blobs in VRAM; auto fills what fits after the weights, the session and the reserve.
      "prefill" = "auto"; # prompt chunk; auto takes the largest chunk the expert cache can lend.
      "resident-experts" = true; # keep the experts the GPU does not hold in page-locked RAM      "vram-reserve-mib" = 1024; # left free on the main card; the floor is 256 (128 on Linux), a value this
      "vram-reserve-mib" = 1000; # left free on the main card; the floor is 256 (128 on Linux), a value this
      # "conversation-cache-disk-mib" = 32768; # parked conversations on disk, kept across a model swap.
      "parallel" = 1;
    };


    xdg.dataFile."basalt/basalt_config.json".text = lib.toJSON {
      version = 2;

      models = map
        (model: {
          model = "${config.xdg.dataHome}/basalt/models/${model.artifact}";
          alias = model.name;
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
