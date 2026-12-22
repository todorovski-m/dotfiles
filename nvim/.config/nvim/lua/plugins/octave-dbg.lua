return {
  "todorovski-m/octave-dbg.nvim",
  dev = true, -- use the local copy if there is one (see dev in config/lazy.lua)
  ft = { "octave", "matlab" },
  cmd = "OctaveDbg",
  opts = {
    setup_keymap = true, -- keymap_prefix defaults to "<leader>o"
    matlab_keys = true, -- F5 run/continue, F9, F10, F11, S-F11, F12, S-F5
  },
}
