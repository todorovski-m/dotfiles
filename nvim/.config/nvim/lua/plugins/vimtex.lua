local function init_vimtex()
  if vim.fn.has("macunix") == 1 then
    vim.g["vimtex_view_method"] = "skim"
  else
    vim.g["vimtex_view_method"] = "zathura"
  end

  -- Disable spell checking in comments in LaTeX files
  --vim.g["tex_comment_nospell"] = 1

  vim.g["vimtex_quickfix_mode"] = 2
  -- 0 The quickfix window is never opened/closed automatically.
  -- 1 The quickfix window is opened automatically when there are errors,
  --   and it becomes the active window.
  -- 2 The quickfix window is opened automatically when there are errors,
  --   but it does not become the active window.

  vim.g["vimtex_quickfix_autoclose_after_keystrokes"] = 0

  -- Disable custom warnings based on regexp
  vim.g["vimtex_quickfix_ignore_filters"] = {
    "Marginpar on page",
    "Underfull",
    "LaTeX Font Warning",
    "Overfull",
    "Fancyhdr",
  }

  vim.cmd([[
    augroup vimtex
        autocmd BufRead,BufNewFile *.tex setlocal textwidth=80
        autocmd BufRead,BufNewFile *.tex setlocal spell
        autocmd BufRead,BufNewFile *.tex setlocal tabstop=4 shiftwidth=4
        " autocmd User VimtexEventQuit call vimtex#compiler#clean(0)
    augroup end
    ]])

  vim.g["tex_conceal"] = ""
  -- By default, g:tex_conceal is set to "admgs" to enable concealment
  -- for the following sets of characters:
  -- a = accents/ligatures
  -- b = bold and italic
  -- d = delimiters
  -- m = math symbols
  -- g = Greek
  -- s = superscripts/subscripts

  -- Tips and Tricks
  -- https://jdhao.github.io/2019/03/26/nvim_latex_write_preview/

  -- TeX tools: keys under <localleader>t (\t), only in TeX buffers.
  -- Press \t and wait: which-key lists them as the group "TeX tools".
  vim.api.nvim_create_autocmd("FileType", {
    pattern = "tex",
    group = vim.api.nvim_create_augroup("tex_tools", { clear = true }),
    callback = function(args)
      local function map(mode, key, rhs, desc)
        vim.keymap.set(mode, "<localleader>t" .. key, rhs, { buffer = args.buf, silent = true, desc = desc })
      end
      map("x", "i", "c\\textit{}<Esc>P", "Wrap in \\textit{}")
      map("x", "b", "c\\textbf{}<Esc>P", "Wrap in \\textbf{}")
      map("x", "u", "c\\underline{}<Esc>P", "Wrap in \\underline{}")
      map("x", "r", "c\\mathrm{}<Esc>P", "Wrap in \\mathrm{}")
      map("n", "r", "s\\mathrm{}<Esc>P", "Wrap character in \\mathrm{}")
      map("x", "m", "c\\mathbf{}<Esc>P", "Wrap in \\mathbf{}")
      map("n", "m", "s\\mathbf{}<Esc>P", "Wrap character in \\mathbf{}")
      map("n", "d", "O% TODO: ", "Insert a TODO comment above")
      map("n", "p", ":call OtvoriTexZaPdf()<CR>", "Open the .tex of the PDF figure")
      map("n", "h", ":call AddToFile()<CR>", "Add word to vnms-slogovi.tex")
      map("x", "l", ":call SrediMatlabLatex()<CR>", "Clean MATLAB LaTeX")
      -- vimtex's "surround with an environment": as an operator (\teip) and
      -- for a selection. vimtex has no key for the operator, and <F6> in
      -- normal mode is :VimtexView (autocmds.lua).
      local function plug(mode, key, rhs, desc)
        vim.keymap.set(mode, "<localleader>t" .. key, rhs, { buffer = args.buf, remap = true, desc = desc })
      end
      plug("n", "e", "<Plug>(vimtex-env-surround-operator)", "Surround lines with environment (motion)")
      plug("x", "e", "<Plug>(vimtex-env-surround-visual)", "Surround lines with environment")
      -- vimtex maps its toggle, change and delete keys without descriptions.
      -- Set the same maps again with one, so that both which-key and the
      -- keymap search (<leader>sk) show it.
      local vimtex_keys = {
        { "nx", "tsf", "Fraction: \\frac{a}{b} <-> a/b" },
        { "n", "tss", "Environment star: equation <-> equation*" },
        { "n", "tsc", "Command star: \\section <-> \\section*" },
        { "n", "tse", "List: itemize <-> enumerate" },
        { "n", "ts$", "Math: $...$ -> \\[...\\] -> equation" },
        { "nx", "tsd", "Delimiter: ( <-> \\left(" },
        { "nx", "tsD", "Delimiter: toggle in reverse order" },
        { "n", "tsb", "Line break \\\\ on or off" },
        { "n", "cse", "Change environment" },
        { "n", "csc", "Change command" },
        { "n", "cs$", "Change math environment" },
        { "n", "csd", "Change delimiter" },
        { "n", "dse", "Delete environment" },
        { "n", "dsc", "Delete command" },
        { "n", "ds$", "Delete math environment" },
        { "n", "dsd", "Delete delimiter" },
      }
      for _, k in ipairs(vimtex_keys) do
        for mode in k[1]:gmatch(".") do
          local m = vim.fn.maparg(k[2], mode, false, true)
          if m.buffer == 1 and (m.rhs or ""):find("vimtex", 1, true) then
            vim.keymap.set(mode, k[2], m.rhs, {
              buffer = args.buf, remap = true, silent = true, nowait = m.nowait == 1, desc = k[3],
            })
          end
        end
      end
      local ok, wk = pcall(require, "which-key")
      if ok then
        wk.add({
          { "<localleader>l", group = "vimtex", buffer = args.buf, mode = { "n", "x" } },
          { "<localleader>t", group = "TeX tools", buffer = args.buf, mode = { "n", "x" } },
          { "ts", group = "toggle (vimtex)", buffer = args.buf, mode = { "n", "x" } },
          { "cs", group = "change (vimtex)", buffer = args.buf },
          { "ds", group = "delete (vimtex)", buffer = args.buf },
        })
      end
    end,
  })

  vim.g["tex_flavor"] = "latex"
  -- Fast folding
  -- https://github.com/Konfekt/FastFold
  vim.g["tex_fold_enabled"] = 1

  -- Dodaj zbor za delenje na slogovi
  -- (inserts the word under the cursor as line 2, after "\hyphenation{")
  vim.cmd([[
    function! AddToFile()
      let file = expand("~/Mirko/vnms/vnms-latex/vnms-slogovi.tex")
      let current_word = expand("<cword>")
      let lines = readfile(file)
      call insert(lines, current_word, 1)
      call writefile(lines, file)
      echon "Додаден збор: " . current_word
    endfunction
    ]])

  -- Otvori ja orginalnata tex datoteka za tekovnata pdf slika
  -- na primer ako kursorot e nad sliki/vodovi/ednofazen.pdf ke se otvori datotekata sliki/vodovi/ednofazen.tex
  vim.cmd([[
    function! OtvoriTexZaPdf()
      exec "normal! yi{"
      let datoteka = getreg("\"")
      let datoteka = substitute(datoteka, ".pdf", ".tex", "")
      exec ":e " . datoteka
    endfunction
    ]])

  -- g - global
  -- e - suppress errors
  vim.cmd([[
    function! SrediMatlabLatex()
        :s/\\mathrm{alpha}/\\alpha/ge
        :s/\\mathrm{beta}/\\beta/ge
        :s/\\mathrm{theta}/\\theta/ge
        :s/\\mathrm{log}/\\ln/ge
        :s/\\mathrm{phi}/\\varphi/ge
        :s/\\!/ /ge
        :s/\\,/ /ge
        :s/\\left(\\mathrm{\\alpha}\\right)/\\alpha/ge
        :noh
    endfunction
    ]])
end

return {
  "lervag/vimtex",
  lazy = false, -- lazy-loading will disable inverse search
  init = init_vimtex,
  config = function()
    vim.g.vimtex_mappings_disable = { ["n"] = { "K" } } -- disable `K` as it conflicts with LSP hover
    vim.g.vimtex_quickfix_method = vim.fn.executable("pplatex") == 1 and "pplatex" or "latexlog"
  end,
}
