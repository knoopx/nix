{ pkgs
, lib
, config
, ...
}:
{
  options.basalt = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the basalt local inference engine (NVIDIA Blackwell) and its server config.";
    };
    model = lib.mkOption {
      type = lib.types.attrs;
      description = "The single model basalt serves (basalt is a single-model engine); artifact is the .basalt filename in the models dir.";
      default = {
        id = "Qwen3.8-FN-GSQ-RCO-IQ3_S";
        name = "Qwen3.8-FN-GSQ-RCO-IQ3_S";
        family = "qwen3.8";
        releaseDate = "2026-08-26";
        lastUpdated = "2026-10-23";
        contextWindow = 262144;
        toolCall = true;
        reasoning = true;
        inputTypes = [ "text" "image" ];
        outputTypes = [ "text" ];
        openWeights = true;
        costInput = 0.0;
        costOutput = 0.0;
        costCacheRead = 0.0;
        costCacheWrite = 0.0;
        maxTokens = 32768;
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
        artifact = "Qwen3.8-FN-GSQ-RCO-IQ3_S.basalt";
      };
    };
  };

  config = lib.mkIf config.basalt.enable {
    home.packages = [ pkgs.basalt ];

    xdg.dataFile."basalt/basalt_config.json".text = lib.toJSON {
      server = {
        model = "${config.xdg.dataHome}/basalt/models/${config.basalt.model.artifact}";
        alias = "${config.basalt.model.name}";
        gpu = "0";
        host = "127.0.0.1";
        port = 5090;
        # parallel = 2; # server option -> engine --batch 2 (1..8); must live under "server"
        # grammar = false; # engine refuses grammar keys on the --batch path (generate.cpp:7442)
        vision = "dynamic"; # server option: off|on|peer|dynamic|cpu; cpu = encoder with no VRAM
      };
      engine = {
        "expert-cache" = "auto";
        "prefill" = "auto";
        "kv" = "int8";
        "max-context" = 262144;
        # "max-context" = 393216;
        "vram-reserve-mib" = 700;
        # "vram-reserve-mib" = 256;
        "resident-experts" = true;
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
      ];

      systemd.services."" = {
        description = "Basalt local inference server";
        serviceConfig = {
          WorkingDirectory = "${pkgs.basalt}/share/basalt";
          Restart = "on-failure";
          RestartSec = "5";
        };
      };
    };
  };
}
