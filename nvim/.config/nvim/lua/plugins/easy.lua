return {
  {
    "junegunn/vim-easy-align",
  },
  {
    "svermeulen/vim-easyclip",
    init = function()
      -- Disable default mappings BEFORE plugin is loaded
      vim.g.EasyClipUseCutDefaults = 0
    end,
    config = function()
      -- Your custom mappings
      vim.keymap.set("n", "<C-x>", "<Plug>MoveMotionPlug", { desc = "Cut over motion" })
      vim.keymap.set("x", "<C-x>", "<Plug>MoveMotionXPlug", { desc = "Cut selection" })
      vim.keymap.set("n", "ss", "<Plug>SubstituteOverMotionMap", { desc = "Substitute over motion" })
      vim.keymap.set("x", "ss", "<Plug>XEasyClipPaste", { desc = "Paste over selection" })
    end,
  },
}
