-- Fortran debugging with nvim-dap and the native DAP mode of GDB (14 or newer).
-- Expects a Makefile in the working directory with a line such as:
--   PROGRAM = ground_test
-- The program is rebuilt with make before every launch.
--
-- Usage:
--   start the debugger as usual   build and debug, no arguments
--   :FortranDebugArgs             build and debug, asks for arguments
--
-- This message at startup is normal and can be ignored:
--   No source file named .../file.f90.
--   Breakpoint 1 (...) pending.
-- Breakpoints are sent to GDB before it has loaded the program. They are
-- resolved once the symbols are loaded.

local function abort(msg)
  vim.notify(msg, vim.log.levels.ERROR)
  return require("dap").ABORT
end

local function build()
  local root = vim.fn.getcwd()
  local makefile = root .. "/Makefile"
  if vim.fn.filereadable(makefile) ~= 1 then
    return abort("No Makefile in " .. root)
  end

  local name
  for _, line in ipairs(vim.fn.readfile(makefile)) do
    name = name or line:match("^PROGRAM%s*:?=%s*([%w_%-%.]+)")
  end
  if not name then
    return abort("No PROGRAM = line in Makefile")
  end

  -- save modified buffers, so that make sees the latest sources
  vim.cmd("silent! wall")

  local out = vim.fn.system({ "make", "-C", root, name })
  if vim.v.shell_error ~= 0 then
    return abort(out)
  end
  return root .. "/" .. name
end

local function ask_args()
  local input = vim.fn.input("Arguments: ")
  return vim.split(input, " +", { trimempty = true })
end

return {
  {
    "mfussenegger/nvim-dap",
    opts = function()
      local dap = require("dap")

      if not dap.adapters.gdb then
        dap.adapters.gdb = {
          type = "executable",
          command = "gdb",
          args = { "--interpreter=dap", "--eval-command", "set print pretty on" },
        }
      end

      local base = {
        type = "gdb",
        request = "launch",
        program = build,
        cwd = "${workspaceFolder}",
        stopAtBeginningOfMainSubprogram = false,
      }

      -- Only one configuration, so the debugger starts without a selection prompt.
      -- (nvim-dap shows a menu when there are two or more.)
      dap.configurations.fortran = {
        vim.tbl_extend("force", base, { name = "Build and debug" }),
      }

      -- To pass command-line arguments, run :FortranDebugArgs instead.
      -- The command exists once nvim-dap has loaded, e.g. after setting a breakpoint.
      vim.api.nvim_create_user_command("FortranDebugArgs", function()
        dap.run(vim.tbl_extend("force", base, {
          name = "Build and debug (with args)",
          args = ask_args,
        }))
      end, {})
    end,
  },
}
