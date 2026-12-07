{ lib
, config
, nixosConfig
, ...
}:
with lib; let
  palette = nixosConfig.defaults.colorScheme.palette;

  theme = {
    # The pi repo moved (badlogic/pi-mono -> earendil-works/pi); the schema now lives
    # at pi.dev and the old raw.githubusercontent URL 404s.
    "$schema" = "https://pi.dev/schemas/theme.schema.json";
    name = "nix-defaults";
    appearance = "dark";
    vars = {
      base00 = "#${palette.base00}";
      base01 = "#${palette.base01}";
      base02 = "#${palette.base02}";
      base03 = "#${palette.base03}";
      base04 = "#${palette.base04}";
      base05 = "#${palette.base05}";
      base06 = "#${palette.base06}";
      base07 = "#${palette.base07}";
      base08 = "#${palette.base08}";
      base09 = "#${palette.base09}";
      base0A = "#${palette.base0A}";
      base0B = "#${palette.base0B}";
      base0C = "#${palette.base0C}";
      base0D = "#${palette.base0D}";
      base0E = "#${palette.base0E}";
      base0F = "#${palette.base0F}";
    };
    colors = {
      accent = "base0D";
      border = "base03";
      borderAccent = "base0D";
      borderMuted = "base02";
      success = "base0B";
      error = "base08";
      warning = "base0A";
      muted = "base04";
      dim = "base03";
      text = "base05";
      thinkingText = "base04";

      selectedBg = "base02";
      # Scrollbar, search highlight and thinking-max tokens added upstream after this
      # theme was first written; the built-in dark theme defines all five. Mappings
      # follow the built-ins' relations: searchMatchBg shares the selectedBg scale
      # (the palette has no dark yellow), searchMatchText is muted, the scrollbar
      # ramps track < thumb < text, and thinkingMax is the hottest red past xhigh.
      scrollbarTrack = "base03";
      scrollbarThumb = "base04";
      searchMatchBg = "base02";
      searchMatchText = "base04";
      userMessageBg = "base01";
      userMessageText = "base05";
      customMessageBg = "base01";
      customMessageText = "base05";
      customMessageLabel = "base0E";
      toolPendingBg = "base01";
      toolSuccessBg = "base01";
      toolErrorBg = "base01";
      toolTitle = "base0D";
      toolOutput = "base06";

      mdHeading = "base0D";
      mdLink = "base0C";
      mdLinkUrl = "base03";
      mdCode = "base0B";
      mdCodeBlock = "base05";
      mdCodeBlockBorder = "base03";
      mdQuote = "base04";
      mdQuoteBorder = "base03";
      mdHr = "base03";
      mdListBullet = "base0D";

      toolDiffAdded = "base0B";
      toolDiffRemoved = "base08";
      toolDiffContext = "base04";

      syntaxComment = "base03";
      syntaxKeyword = "base0E";
      syntaxFunction = "base0D";
      syntaxVariable = "base08";
      syntaxString = "base0B";
      syntaxNumber = "base09";
      syntaxType = "base0A";
      syntaxOperator = "base0C";
      syntaxPunctuation = "base06";

      thinkingOff = "base03";
      thinkingMinimal = "base04";
      thinkingLow = "base0D";
      thinkingMedium = "base0C";
      thinkingHigh = "base0E";
      thinkingXhigh = "base0F";
      thinkingMax = "base08";

      bashMode = "base08";
    };
  };

  # Every default model, as declared in defaults.models: the list is evaluated on every
  # host, not just the one that serves it, so this config works everywhere. desktop is
  # the only GPU host and basalt serves them all. The router loads one at a time, so a
  # request's model id picks the entry: pi's id equals the model's alias, and asking for
  # another model waits through a swap.
  localModels = nixosConfig.defaults.models;

  # pi takes a fixed set of keys from models.json and drops the rest (verified
  # against pi 1.7.0's ModelRuntime: its model record carries only api, baseUrl,
  # compat, contextWindow, cost, headers, id, input, inputLimits, maxTokens, name,
  # promptCache, provider, reasoning, samplingParams*, thinkingLevelMap). So the
  # context limit must be spelled contextWindow - a misspelt key is ignored and pi
  # falls back to its 128000 default, silently budgeting half the served window.
  # family, tool_call, attachment, output, open_weights, release_date and
  # last_updated are pi's catalog spellings: inert here, kept for whoever reads the
  # generated file by hand.
  models = map
    (localModel: {
      id = localModel.id;
      name = localModel.name;
      family = localModel.family;
      tool_call = localModel.toolCall;
      reasoning = localModel.reasoning;
      attachment = elem "image" localModel.inputTypes;
      input = localModel.inputTypes;
      output = localModel.outputTypes;
      open_weights = localModel.openWeights;
      release_date = localModel.releaseDate;
      last_updated = localModel.lastUpdated;
      cost = {
        input = localModel.costInput;
        output = localModel.costOutput;
        cacheRead = localModel.costCacheRead;
        cacheWrite = localModel.costCacheWrite;
      };
      contextWindow = localModel.contextWindow;
      maxTokens = localModel.maxTokens;
      compat = {
        supportsDeveloperRole = localModel.compatSupportsDeveloperRole;
        maxTokensField = localModel.compatMaxTokensField;
      };
    } // optionalAttrs (localModel.thinkingLevelMap != { }) {
      thinkingLevelMap = localModel.thinkingLevelMap;
    })
    localModels;

  # Cloud model identifiers for settings.json enabledModels.
  cloudModels = [ "deepseek/deepseek-v4.1-flash" ]; # 0.035 / $0.29 per 1M

  # Settings.json model management; the first served model is the default, so the
  # common path never pays for a swap.
  enabledModels = map (localModel: "local/${localModel.id}") localModels ++ cloudModels;
  defaultModel = "local/${(head localModels).id}";

  settingsJson = {
    defaultProvider = "local";
    inherit defaultModel;
    inherit enabledModels;
    toolOutputExpanded = true;
    defaultThinkingLevel = "xhigh";
    branchSummary = { skipPrompt = true; };
    retry = {
      maxRetries = 10;
      baseDelayMs = 2500;
    };
    theme = "nix-defaults";
    images = { autoResize = false; };
  };

  settingsJsonText = builtins.toJSON settingsJson;

  settingsJsonPath = "${config.home.homeDirectory}/.pi/agent/settings.json";

  jqFilter = concatStringsSep " | " [
    ".defaultProvider = ${builtins.toJSON "local"}"
    ".defaultModel = ${builtins.toJSON defaultModel}"
    ".enabledModels = ${builtins.toJSON enabledModels}"
    ".toolOutputExpanded = true"
    ".defaultThinkingLevel = ${builtins.toJSON "xhigh"}"
    ".branchSummary.skipPrompt = true"
    ".retry.maxRetries = 10"
    ".retry.baseDelayMs = 2500"
    ".theme = ${builtins.toJSON "nix-defaults"}"
    ".images.autoResize = false"
  ];



in
{
  home.file = {
    # Pi resolves themes by their `name` field, but hot-reload only watches
    # <themes-dir>/<name>.json, so the filename must match the theme name.
    ".pi/agent/themes/${theme.name}.json".text = builtins.toJSON theme;
    ".pi/agent/models.json".text = builtins.toJSON {
      providers = {
        local = {
          # desktop is the GPU host, named by tailscale's MagicDNS: this host runs the
          # engine when it is desktop itself (basalt.enable) and reaches it over the
          # tailnet from every other machine.
          baseUrl = "http://desktop:5090/v1";
          apiKey = "nokey";
          api = "openai-completions";
          inherit models;
        };
      };
    };
    # ".pi/agent/mcp.json".text = builtins.toJSON { mcpServers = mcpServersJson; };
  };

  home.activation.updatePiAiSettings = ''
    if command -v jq >/dev/null 2>&1; then
      mkdir -p "$(dirname "${settingsJsonPath}")"
      if [ ! -f "${settingsJsonPath}" ]; then
        printf '%s\n' '${settingsJsonText}' > "${settingsJsonPath}"
      fi
      jq '${jqFilter}' "${settingsJsonPath}" > "${settingsJsonPath}.tmp" \
        && mv "${settingsJsonPath}.tmp" "${settingsJsonPath}"
    fi
  '';

}
