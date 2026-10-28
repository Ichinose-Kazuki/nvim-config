{ lib, myNvimCfg, ... }:
let
  mkZenKeymap = mode: key: {
    inherit mode key;
    action.__raw = ''
      function()
        if vim.bo.filetype == "oil" then
          require("oil").close()
        end
        vim.cmd("ZenMode")
      end
    '';
    options = {
      silent = true;
      desc = "Toggle zen mode";
    };
  };
in
lib.mkIf myNvimCfg.plugins.zen.enable {
  plugins.zen-mode = {
    enable = true;

    settings = {
      window = {
        backdrop = 0.95;
        width = 120;
        height = 1;
        options = {
          signcolumn = "no";
          number = false;
          relativenumber = false;
          cursorline = false;
          foldcolumn = "0";
        };
      };
      plugins = {
        options = {
          enabled = true;
          ruler = false;
          showcmd = false;
        };
        tmux.enabled = false;
      };
    };
  };

  keymaps = [
    (mkZenKeymap "n" "<leader>z")
    (mkZenKeymap [
      "n"
      "i"
    ] "<C-z>")
  ];
}
