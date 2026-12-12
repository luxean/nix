{ lib, ... }:

let
  lavenderTheme = ./themes/catppuccin-lavender.json;
  catppuccin = builtins.fromJSON (builtins.readFile lavenderTheme);
  withoutItalics = theme: theme // {
    name = "${theme.name} - No Italics";
    style = theme.style // {
      syntax = lib.mapAttrs (_: token:
        token // lib.optionalAttrs ((token.font_style or null) == "italic") {
          font_style = null;
        }
      ) theme.style.syntax;
    };
  };
in
{
  programs.zed-editor = {
    enable = true;

    extensions = [
      "catppuccin"
      "html"
      "xml"
    ];

    themes = {
      catppuccin-lavender = lavenderTheme;
      catppuccin-no-italics-lavender = catppuccin // {
        themes = map withoutItalics catppuccin.themes;
      };
    };

    userSettings = {
      cli_default_open_behavior = "existing_window";

      project_panel.dock = "left";
      outline_panel.dock = "left";
      collaboration_panel.dock = "left";
      git_panel.dock = "left";
      agent = {
        dock = "right";
        favorite_models = [ ];
        model_parameters = [ ];
      };
      agent_servers.claude-acp.type = "registry";

      colorize_brackets = true;
      buffer_font_family = "JetBrainsMonoNL Nerd Font Mono";
      buffer_font_features = {
        zero = true;
        cv01 = true;
      };
      ui_font_size = 15;
      buffer_font_size = 14.0;

      icon_theme = {
        mode = "dark";
        light = "Zed (Default)";
        dark = "Zed (Default)";
      };
      theme = {
        mode = "dark";
        light = "One Dark";
        dark = "Catppuccin Mocha (lavender) - No Italics";
      };

      lsp.rust-analyzer.initialization_options.check.command = "clippy";
    };
  };
}
