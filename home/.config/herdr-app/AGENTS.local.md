# Notes on this Herdr setup (for agents)

- **This config lives in ~/.dotfiles** (`home/.config/herdr-app/`), linked
  into ~/.config/herdr-app by stow: `layouts/custom.json`, the `greys`,
  `greys-light` and `catppuccin-macchiato` themes, `keys.json`,
  `settings.json` and the mods `agent-tab`, `custom-side`, `custom-tabs`,
  `editor-links`, `file-editor`, `my-changes` (Changes with staging: Staged /
  Changes sections, stage, unstage, two-click discard, staged-only commit;
  side-by-side diff when the card is 700px+ wide; per-chunk Stage / Revert / Unstage
  via `git apply`; the diff is a plain scroll list because v_virtual_list rows can't
  hold buttons),
  `my-files`, `my-git-graph`, `shell-below`, `usage`.
  Edits there are dotfiles changes: commit them on a branch.
- **Hot reload doesn't see edits through the links.** macOS reports the change
  under ~/.dotfiles, not the watched path. After editing a linked mod, layout or
  theme, touch the link itself so Herdr reloads it:
  `touch -h ~/.config/herdr-app/mods/<mod>` (or `.../layouts/custom.json`,
  `.../themes/<name>.json`).
- **A new mod, theme or layout** made in ~/.config/herdr-app only stays on this
  machine. To keep it, move it into the dotfiles folder and run
  `stow --restow home` from ~/.dotfiles.
- **Mila spaces are purple:** `custom-tabs` and `custom-side` tint the tab
  bar, sidebar, badge, machine heading, active row and the space's square when
  the space's machine name starts with `mila` (`mila-dev`). `MILA_STYLE`
  (`soft`, `strong`, `line`, `deep`, `chrome`, `accent`; chosen: `chrome`) picks the look
  and must match in custom-tabs/main.js and custom-side/spaces.js.
  See ~/.dotfiles/docs/mila.md.
  The `chrome` look switches the theme: on a Mila space custom-side runs
  `app.theme` to `greys-mila-light` / `greys-mila` (the grey themes with a
  purple-tinted `chrome`), and back to `greys-light` / `greys` elsewhere. That's
  what tints the layout's own spacers and the area outside rounded corners,
  which mods can't paint. Theme picks are layout clicks (`layouts/.state/`),
  so settings.json stays untouched. If you change greys(-light).json, change
  the -mila copies too.
