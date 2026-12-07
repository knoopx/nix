# The default models: one entry per model pi knows about. pi turns this list into
# ~/.pi/agent/models.json on every host, so it lives in the defaults namespace and is
# evaluated everywhere; the basalt server module (home-manager programs/basalt.nix,
# which only the GPU host enables) builds its config file's models list from the same
# entries. Nothing here installs or starts anything.
{ lib, ... }:
with lib; let
  modelType = types.submodule {
    options = {
      id = mkOption {
        type = types.str;
        description = ''
          The id pi requests (local/<id> in models.json and settings.json). A serving
          request picks a model by alias, so it stays equal to name.
        '';
      };
      name = mkOption {
        type = types.str;
        description = ''
          The model name, used as the config entry's alias: the name the API reports
          and a request's model field matches.
        '';
      };
      artifact = mkOption {
        type = types.str;
        description = "The model pack filename in the server's models dir; the entry's model path is built from it.";
      };

      entry = mkOption {
        type = types.attrs;
        default = { };
        description = ''
          This model's keys in the server config's models list: its own engine flags
          (which win over the shared engine block) and the per-model server options.
          The entry's model path and alias are derived from artifact and name, and a
          key named here overrides them.
        '';
      };

      family = mkOption {
        type = types.str;
        default = "qwen3.8";
        description = "Model family pi groups it under.";
      };
      releaseDate = mkOption { type = types.str; default = "2026-08-26"; description = "Pack release date."; };
      lastUpdated = mkOption { type = types.str; default = "2026-10-23"; description = "Last pack update."; };
      contextWindow = mkOption {
        type = types.int;
        default = 262144;
        description = "Context in tokens: pi gets it as contextWindow and the server config gets it as this model's max-context, derived from here.";
      };
      maxTokens = mkOption { type = types.int; default = 32768; description = "Largest output pi asks for."; };
      toolCall = mkOption { type = types.bool; default = true; description = "Serves tool calls."; };
      reasoning = mkOption { type = types.bool; default = true; description = "Serves thinking blocks."; };
      inputTypes = mkOption {
        type = types.listOf types.str;
        default = [ "text" "image" ];
        description = "Input types (image needs the entry's vision).";
      };
      outputTypes = mkOption { type = types.listOf types.str; default = [ "text" ]; description = "Output types."; };
      openWeights = mkOption { type = types.bool; default = true; description = "Open weights."; };
      costInput = mkOption { type = types.float; default = 0.0; description = "Cost per input token (free: 0)."; };
      costOutput = mkOption { type = types.float; default = 0.0; description = "Cost per output token (free: 0)."; };
      costCacheRead = mkOption { type = types.float; default = 0.0; description = "Cost per cached input token read."; };
      costCacheWrite = mkOption {
        type = types.float;
        default = 0.0;
        description = "Cost per cached input token written.";
      };
      compatSupportsDeveloperRole = mkOption {
        type = types.bool;
        default = true;
        description = "Accepts the developer role.";
      };
      compatMaxTokensField = mkOption {
        type = types.str;
        default = "max_tokens";
        description = "The output-cap field the API reads.";
      };
      thinkingLevelMap = mkOption {
        type = types.attrs;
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
  options.defaults.models = mkOption {
    type = types.listOf modelType;
    default = [ ];
    description = ''
      The default models: one entry per model, the list pi writes to models.json from on
      every host and the basalt server builds its config file's models list from. The
      server loads one model at a time and a request's model field (the alias, i.e. the
      model's name) picks it, so every entry shares one GPU and pays for the swap between
      it and the next. The first entry is the model pi asks for by default, so put the
      everyday one there.
    '';
  };

  config.defaults.models = [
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
      # against this card's ~170 and 2.5k on the Flash-Next pack below. Parallel work pays here:
      # the same card totals 417 / 924 / 1,278 tok/s at 1 / 8 / 32 requests at once, so several
      # agents share the pack instead of queueing behind one another. A served start runs one
      # request at a time unless "max-running" asks for more (the engine's default is 1, not
      # the slot count), so the entry sets it: 8, the middle of the figures above (924 tok/s
      # at 8 requests), under the engine's 64 cap, and the KV pool admits only as many as
      # its room backs.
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
        "max-running" = 8; # a served start runs one request at a time unless this asks for more (the engine's default is 1, not the slot count): 8, the middle of the measured figures above, under the 64 cap; the KV pool admits only as many slots as its room backs.
        vision = "dynamic"; # the encoder borrows expert-cache slots, so it holds no VRAM between images
        idle-unload = 300; # 46 GB: the card and the page-locked experts are better free between models
      };
    }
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
        # max-running (1..64) stays unset on purpose: a served start runs one request at a
        # time unless the key asks for more (the engine's default is 1, not the slot count),
        # so this entry serves one at a time; set it to share the card with other requests.
      };
    }
  ];
}