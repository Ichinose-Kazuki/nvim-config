{
  lib,
  pkgs,
  inputs,
  ...
}:
let
  # Fork of Mofiqul/vscode.nvim whose palette tracks VS Code's default Dark
  # Modern / Light Modern themes. Not packaged in nixpkgs, hence the flake input.
  vscodeNvimModern = pkgs.vimUtils.buildVimPlugin {
    pname = "vscode.nvim-modern";
    version = "unstable";
    src = inputs.vscode-nvim-modern;
  };
in
lib.nixvim.plugins.mkNeovimPlugin {
  name = "vscode-modern";
  isColorscheme = true;

  package = lib.mkOption {
    type = lib.types.package;
    default = vscodeNvimModern;
    description = "The vscode.nvim-modern package to use";
  };

  colorscheme = null; # The colorscheme is applied by `require("vscode").load()`

  callSetup = false;

  maintainers = [ ];

  settingsExample = {
    style = "dark";
    italic_comments = true;
    italic_inlayhints = true;
    underline_links = true;
    terminal_colors = true;
    color_overrides = {
      vscLineNumber = "#FFFFFF";
    };
  };

  extraConfig = cfg: {
    colorschemes.vscode-modern.luaConfig.content = ''
      local _vscode = require("vscode")
      _vscode.setup(${lib.nixvim.toLuaObject cfg.settings})
      _vscode.load()
    '';
  };
}
