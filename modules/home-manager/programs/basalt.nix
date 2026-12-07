# The basalt server: the package, its config file and the systemd user service, on the
# hosts with a GPU to run it on. The served models themselves live in defaults.models,
# which every host evaluates, because pi reads them for ~/.pi/agent/models.json.
{ pkgs
, lib
, config
, nixosConfig
, ...
}:
{
  options.basalt = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Install and run the basalt local inference engine (NVIDIA Blackwell) and write
        its server config. Only the GPU host turns this on; the model list pi serves
        comes from defaults.models on every host either way.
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
      assertion = nixosConfig.defaults.models != [ ];
      message = "defaults.models is empty: the config file's models list needs at least one served model.";
    }];

    # Only keys that are real engine flags and that every served model takes. An unknown
    # name in this block stops the start for every model, so "parallel" is gone: the engine
    # has no --parallel, and the slot knob is the entry option "max-running", whose default
    # is 1 request at a time: a model serves several only where an entry asks for it.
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
        nixosConfig.defaults.models;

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
