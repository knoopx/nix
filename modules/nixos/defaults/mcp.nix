{ lib
, pkgs
, ...
}:
with lib; let
  mcpServerType = types.submodule {
    options = {
      command = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Store path of the stdio server command; null for remote (url) servers";
      };

      args = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Arguments passed to the stdio command";
      };

      url = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Endpoint URL of a remote MCP server; null for stdio (command) servers";
      };

      description = mkOption {
        type = types.str;
        default = "";
        description = "Human-readable description of the server";
      };
    };
  };
in
{
  options.defaults.mcp.servers = mkOption {
    type = types.attrsOf mcpServerType;
    default = { };
    description = "MCP servers exposed to the pi agent via ~/.pi/agent/mcp.json";
  };

  # stdio: headless CLIs of the *craft apps (store paths, so they work without
  # the system profile); remote: exa (keyless, `pi mcp login exa` for OAuth or
  # an x-api-key header for team plans).
  config.defaults.mcp.servers = {
    deckcraft = {
      command = "${pkgs.deckcraft}/bin/deckcraft-cli";
      args = [ "mcp" ];
      description = "DeckCraft presentation app: create/edit decks, slides, text, charts (PowerPoint clone)";
    };
    figcraft = {
      command = "${pkgs.figcraft}/bin/figcraft-cli";
      args = [ "mcp" ];
      description = "FigCraft design app: interface design, prototyping, components (Figma clone)";
    };
    gridcraft = {
      command = "${pkgs.gridcraft}/bin/gridcraft-cli";
      args = [ "mcp" ];
      description = "GridCraft spreadsheet app: cells, formulas, tables, charts (Excel clone)";
    };
    photocraft = {
      command = "${pkgs.photocraft}/bin/photocraft-cli";
      args = [ "mcp" ];
      description = "PhotoCraft image editor: layers, formats, filters, batch (Photoshop clone)";
    };
    vectorcraft = {
      command = "${pkgs.vectorcraft}/bin/vectorcraft-cli";
      args = [ "mcp" "--headless" ];
      description = "VectorCraft vector illustration app: shapes, paths, artboards, export (Illustrator clone)";
    };
    wordcraft = {
      command = "${pkgs.wordcraft}/bin/wordcraft-cli";
      args = [ "mcp" ];
      description = "WordCraft word processor: documents, text, tables, citations, export (Word clone)";
    };
    solidcraft = {
      command = "${pkgs.solidcraft}/bin/solidcraft-cli";
      args = [ "mcp" ];
      description = "SolidCraft parametric 3D CAD app: sketches, features, assemblies, STEP (Fusion clone)";
    };
    exa = {
      url = "https://mcp.exa.ai/mcp";
      description = "Exa web search and research: web_search_exa, web_fetch_exa, agent_run (keyless)";
    };
  };
}
