return {
  "HakonHarnes/img-clip.nvim",
  event = "VeryLazy",
  opts = {
    default = {
      -- where copied and pasted images go: sliki/ if it exists, otherwise figures/
      dir_path = function()
        return vim.fn.isdirectory(vim.fn.expand("%:p:h") .. "/sliki") == 1 and "sliki" or "figures"
      end,
      drag_and_drop = { insert_mode = true },
    },
  },
  config = function(_, opts)
    require("img-clip").setup(opts)
    -- Files already in the document's folder (or below) are linked in place,
    -- files from anywhere else are copied to dir_path.
    local paste = require("img-clip.paste")
    local paste_from_path = paste.paste_image_from_path
    paste.paste_image_from_path = function(src)
      local root = vim.uv.fs_realpath(vim.fn.expand("%:p:h"))
      local real = vim.uv.fs_realpath(src)
      local inside = root and real and vim.startswith(real, root .. "/")
      require("img-clip.config").api_opts = { copy_images = not inside }
      return paste_from_path(inside and real or src)
    end
  end,
  keys = {
    { "<leader>ip", "<cmd>PasteImage<cr>", desc = "Paste image" },
  },
}
