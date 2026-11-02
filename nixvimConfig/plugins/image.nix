{ pkgs, ... }:
let
  # image.nvim decides between referencing a local file (fast) and sending the
  # image inline (works when the terminal is on another machine) once, when its
  # Kitty backend is loaded, based on SSH environment variables. A pane can be
  # viewed locally and later over SSH, so select the medium on every render
  # instead, from vim.g.image_kitty_transmit_medium. The transmission cache key
  # includes the medium so switching it forces a fresh transmission.
  image-nvim = pkgs.vimPlugins.image-nvim.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace lua/image/backends/kitty/init.lua \
        --replace-fail \
          'if is_SSH then transmit_medium = codes.control.transmit_medium.direct end' \
          'if vim.g.image_kitty_transmit_medium == "direct" or (vim.g.image_kitty_transmit_medium ~= "file" and is_SSH) then transmit_medium = codes.control.transmit_medium.direct end' \
        --replace-fail \
          'local preprocessing_hash = ("%s-%s"):format(image.id, image.resize_hash)' \
          'local preprocessing_hash = ("%s-%s-%s"):format(image.id, image.resize_hash, transmit_medium)' \
        --replace-fail \
          'local preprocessing_hash = ("%s-%s-%s"):format(image.id, image.resize_hash, image.crop_hash)' \
          'local preprocessing_hash = ("%s-%s-%s-%s"):format(image.id, image.resize_hash, image.crop_hash, transmit_medium)'
    '';
  });
in
{
  # ImageMagick is required by the Sixel backend, so it must always be on PATH
  # regardless of which backend ends up being used.
  extraPlugins = [ image-nvim ];
  extraPackages = [ pkgs.imagemagick ];

  extraConfigLua = ''
    -- Allow Kitty/Sixel graphics to reach the outer terminal through tmux for
    -- this pane only. image.nvim caches the passthrough state when its tmux
    -- utility is first required, so this must run before require("image")
    -- below; otherwise the Kitty backend throws.
    if vim.env.TMUX and vim.env.TMUX_PANE then
      vim.fn.system({ "tmux", "set", "-p", "-t", vim.env.TMUX_PANE, "allow-passthrough", "all" })
      vim.api.nvim_create_autocmd("VimLeavePre", {
        callback = function()
          vim.fn.system({ "tmux", "set", "-p", "-u", "-t", vim.env.TMUX_PANE, "allow-passthrough" })
        end,
      })
    end

    -- How the Kitty backend sends images: "auto" follows the SSH check,
    -- "file" references a local path, "direct" inlines the data. Switchable at
    -- runtime with :ImageTransmit because the viewing terminal can change.
    vim.g.image_kitty_transmit_medium = "auto"

    -- Map a terminal name to the rendering backend. ghostty reports
    -- xterm-ghostty (Kitty graphics) and Windows Terminal reports
    -- xterm-256color (Sixel).
    function _G.image_backend_from_name(name)
      name = (name or ""):lower()
      if name:find("ghostty", 1, true) or name:find("kitty", 1, true) then
        return "kitty"
      end
      if name:find("xterm-256color", 1, true) or name:find("sixel", 1, true) then
        return "sixel"
      end
      return "kitty"
    end

    -- Choose the image rendering backend from the terminal that actually draws
    -- the image. Inside tmux the outer terminal's TERM name is masked, so we
    -- ask tmux for the client terminal name.
    local function image_detect_backend()
      if vim.env.TMUX and vim.env.TMUX ~= "" then
        local name = vim.trim(vim.fn.system({ "tmux", "display-message", "-p", "#{client_termname}" }))
        return image_backend_from_name(name)
      end
      local term = vim.env.TERM or ""
      local prog = vim.env.TERM_PROGRAM or ""
      return image_backend_from_name(term .. " " .. prog)
    end

    -- Per-integration rendering for document images. Only render the image
    -- under the cursor and show it in a popup, which keeps Sixel usable on
    -- slower terminals. These apply to document integrations (markdown below),
    -- not to floating previews created directly with image.from_file.
    local image_integrations = {
      markdown = {
        only_render_image_at_cursor = true,
        only_render_image_at_cursor_mode = "popup",
      },
    }

    local function image_config(backend)
      return {
        backend = backend,
        -- Images inside tmux must be positioned with unicode placeholders so
        -- tmux can relay them as text cells.
        kitty_method = "unicode-placeholders",
        -- Neither focus tracking nor per-window hiding is needed, which also
        -- removes the requirement for tmux focus-events.
        tmux_show_only_in_active_window = false,
        editor_only_render_when_focused = false,
        -- Open matching image files directly with image.nvim instead of showing
        -- their binary contents.
        hijack_file_patterns = {
          "*.png",
          "*.jpg",
          "*.jpeg",
          "*.gif",
          "*.webp",
          "*.avif",
          "*.bmp",
          "*.tiff",
          "*.tif",
        },
        integrations = image_integrations,
      }
    end

    local function image_set_backend(backend)
      backend = backend == "sixel" and "sixel" or "kitty"
      require("image").setup(image_config(backend))
      vim.notify("Image rendering backend: " .. backend)
    end

    image_set_backend(image_detect_backend())

    vim.api.nvim_create_user_command("GraphBackend", function(args)
      image_set_backend(args.args)
    end, {
      nargs = 1,
      complete = function()
        return { "kitty", "sixel" }
      end,
    })

    vim.api.nvim_create_user_command("ImageTransmit", function(args)
      local medium = args.args
      if medium ~= "auto" and medium ~= "file" and medium ~= "direct" then
        vim.notify("ImageTransmit: expected auto|file|direct", vim.log.levels.ERROR)
        return
      end
      vim.g.image_kitty_transmit_medium = medium
      for _, img in ipairs(require("image").get_images()) do
        pcall(function() img:clear() end)
        pcall(function() img:render() end)
      end
      vim.notify("Image transmit medium: " .. medium)
    end, {
      nargs = 1,
      complete = function()
        return { "auto", "file", "direct" }
      end,
    })
  '';
}
