local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  -- bootstrap lazy.nvim
  -- stylua: ignore
  vim.fn.system({ "git", "clone", "--filter=blob:none", "https://github.com/folke/lazy.nvim.git", "--branch=stable", lazypath })
end
vim.opt.rtp:prepend(vim.env.LAZY or lazypath)

-- Only the Mac writes the shared lazy-lock.json. The other computers work on a
-- private copy, renewed at every start: use ":Lazy restore" there to get the
-- Mac's plugin versions.
local lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json"
if vim.fn.has("mac") == 0 then
  local shared = lockfile
  lockfile = vim.fn.stdpath("state") .. "/lazy-lock.json"
  vim.fn.mkdir(vim.fn.stdpath("state"), "p")
  vim.uv.fs_copyfile(shared, lockfile)
end

require("lazy").setup({
  lockfile = lockfile,
  spec = {
    -- add LazyVim and import its plugins
    { "LazyVim/LazyVim", import = "lazyvim.plugins" },
    -- import any extras modules here
    { import = "lazyvim.plugins.extras.lang.python" },
    { import = "lazyvim.plugins.extras.lang.tex" },
    -- { import = "lazyvim.plugins.extras.lang.typescript" },
    -- { import = "lazyvim.plugins.extras.lang.json" },
    -- { import = "lazyvim.plugins.extras.ui.mini-animate" },
    -- import/override with your plugins
    { import = "plugins" },
  },
  defaults = {
    -- By default, only LazyVim plugins will be lazy-loaded. Your custom plugins will load during startup.
    -- If you know what you're doing, you can set this to `true` to have all your custom plugins lazy-loaded by default.
    lazy = false,
    -- It's recommended to leave version=false for now, since a lot the plugin that support versioning,
    -- have outdated releases, which may break your Neovim install.
    version = false, -- always use the latest git commit
    -- version = "*", -- try installing the latest stable version for plugins that support semver
  },
  dev = {
    path = "~/Mirko/research", -- where my own plugins live
    fallback = true, -- install from GitHub if there is no local copy
  },
  install = { colorscheme = { "tokyonight", "habamax" } },
  -- check for plugin updates on the Mac only; the others follow its versions
  checker = { enabled = vim.fn.has("mac") == 1 },
  performance = {
    rtp = {
      -- disable some rtp plugins
      disabled_plugins = {
        "gzip",
        -- "matchit",
        -- "matchparen",
        -- "netrwPlugin",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
      },
    },
  },
})
