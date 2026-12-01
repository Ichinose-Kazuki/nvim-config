{ ... }:
{
  # 'autoread' silently reloads buffers whose file changed on disk, but only
  # when the buffer itself has no unsaved changes. These autocommands make the
  # detection frequent enough to be useful, and surface the modified-buffer
  # case that autoread skips, where the disk version and the unsaved edits
  # have diverged.
  autoCmd = [
    {
      event = [
        "BufEnter"
        "CursorHold"
        "CursorHoldI"
        "FocusGained"
      ];
      pattern = "*";
      command = "checktime";
      desc = "Check whether any loaded buffer's file changed on disk";
    }
    {
      event = "FileChangedShell";
      pattern = "*";
      desc = "Warn about disk changes that conflict with unsaved buffer changes";
      callback.__raw = ''
        function(ev)
          local name = ev.file
          if name == "" then
            name = vim.api.nvim_buf_get_name(ev.buf)
          end

          if vim.v.fcs_reason == "conflict" then
            vim.notify(
              string.format(
                "File changed on disk while the buffer has unsaved changes: %s\nRun :DiffOrig to review and merge the differences.",
                name
              ),
              vim.log.levels.WARN
            )
          elseif vim.v.fcs_reason == "deleted" then
            vim.notify("File deleted on disk: " .. name, vim.log.levels.WARN)
          end
        end
      '';
    }
  ];

  # Shows the unsaved buffer next to the current file contents in diff mode,
  # so conflicting disk changes can be merged with do/dp and written with :w.
  # Same definition as documented at :h DiffOrig.
  userCommands.DiffOrig = {
    command = "vert new | set buftype=nofile | read ++edit # | 0d_ | diffthis | wincmd p | diffthis";
    desc = "Diff the current buffer against the file on disk";
  };
}
