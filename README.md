# dotfiles

## Installing

You will need `git` and GNU `stow`

Clone into directory of choice and edit `.stowrc`
```
--target=/home/user_name
```

Run `stow` to symlink everything or just select what you want

```bash
stow */ # Everything (the '/' ignores the root files)
```

```bash
stow zsh # Just my zsh config
```

## Obsidian checkout (`ob`)

`ob` (`zsh/.config/zsh/scripts/ob.sh`) lets me work on a few Obsidian notes on
Manjaro while the iCloud vault on the Mac stays the main copy. Notes are checked
out from the vault mirror `~/Mirko/research/Obsidian` (refreshed by `s`, never
edit it) into `~/Mirko/research/Obsidian-checkout`, and checked back into iCloud
on the Mac. Syncthing carries the checkout folder between the computers.
Run `ob -h` for all options.

### Example day

Optional, before leaving the Mac: run `s`, so the mirror is current.

Morning, on Manjaro: check out what you need (`.md` may be left out; a folder
brings its images too).

```
❯ ob out PMU Diary/2026-12-25
Checked out: 14 new, 0 refreshed, 0 already there
```

Open `~/Mirko/research/Obsidian-checkout` in Obsidian ("Open folder as vault")
and work there. `ob out` can be run again later to add notes; notes you have
already edited are never overwritten.

Before shutting down: close Obsidian and check that Syncthing has sent everything.

```
❯ ob status
  changed                     PMU/Placement.md
  changed                     Diary/2026-12-25.md
  new                         PMU/Results.md
  deleted in the checkout     PMU/old-draft.md
  2 changed, 1 new, 1 deleted, 11 unchanged
Syncthing: up to date
```

Evening, on the Mac: preview, then check in.

```
❯ ob in -n
  update    Diary/2026-12-25.md
  new       PMU/Results.md
  conflict  PMU/Placement.md (changed in iCloud too; your version is saved as a (Manjaro) copy)
  deleted   PMU/old-draft.md (only in the checkout; still in iCloud, delete it there yourself if you meant to)
1 updated, 1 new, 1 conflict copies, 1 deleted only here, 11 unchanged.
Dry run: nothing was changed.

❯ ob in
Checked in. The checkout folder is empty again; the files are archived in ~/.local/state/ob/archive/2026-12-25_2114
Merge the 1 "(Manjaro)" copies in Obsidian, then delete them.
```

Then, in Obsidian on the Mac: merge `Placement (Manjaro).md` into
`Placement.md` and delete the copy, delete `old-draft.md` if that was meant,
and run `s` to refresh the mirror.

### What `ob in` does with each file

| In the checkout | In iCloud since check-out | Result |
|---|---|---|
| unchanged | anything | nothing |
| changed | unchanged | copied into iCloud |
| changed | changed or deleted | saved next to it as `Name (Manjaro).md` |
| new | name free | copied into iCloud |
| new | name taken | saved as `Name (Manjaro).md` |
| deleted | anything | only reported; iCloud keeps the note |

`ob in` refuses to run while Syncthing on the Mac is still fetching files
(`--force` skips that check), and stops before writing anything if a note is
not downloaded from iCloud (set the vault to "Keep Downloaded" in Finder).
Checked-in files are kept for 30 days in `~/.local/state/ob/archive`.
