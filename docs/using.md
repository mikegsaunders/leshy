# Using leshy

`leshy` opens a window on the tabs you left, or a new one. `leshy new` always opens a new one.

## Keys

- Alt+Q: hide the window. Every tab keeps running, and `leshy` brings them back, with those on other machines too.
- Ctrl+Space: the palette. Type to find a tab, a machine from `~/.ssh/config`, an action or a setting.
- Ctrl+Shift+Space: light up the last command, path or link above. Up and Down move to the others,
  Enter copies it, Tab puts it at the prompt without running it, Esc cancels.
- Ctrl+Shift+F: find words in this session and its history, in any case. Up or Enter goes to an older match, Down or Shift+Enter to a
  newer one, and Esc closes it.
- Shift+Page Up and Page Down: scroll a page. Shift+Home and End: the top and the bottom. A full-screen program gets these keys itself.
- Ctrl+]: new tab on the same machine. Ctrl+Shift+T: new tab on this one.
- Alt+, and Alt+.: previous and next tab. Ctrl+Tab and Ctrl+Shift+Tab: next and previous machine.
- Alt+/: go to the next tab that wants you.
- Alt+W: close the pane beside, or the tab if there is none. Alt+Shift+W: bring a tab back.
- Ctrl+Alt+Up and Down: centre the window, or centre it wider, which is also the size it opens at.
  Ctrl+Alt+Left and Right: previous and next screen. On Linux these need KDE.
- Ctrl+Alt+, and Ctrl+Alt+.: move between the session and the pane beside it.
- Ctrl+Shift+C and V: copy and paste. Ctrl with +, - and 0: zoom. Ctrl+Enter: full screen.
  Ctrl+Shift+O: see through the window, or not.
- On Linux, a middle click pastes what was last selected, here or in another program. When a program has the mouse, hold Shift.
- Drop files on the window to type their paths. In a tab on another machine, dropping one offers to send it there.
- Click a link to open it, or a Markdown file to read it beside. When a program has the mouse,
  use Ctrl+click.

When a tab wants you and the window isn't in front, a notification says which. On KDE, leshy's button in the taskbar
is also highlighted until you look. On Windows it flashes instead.

## Commands

- `leshy prepare "COMMAND" --why "REASON"` puts a command in front of you to run or dismiss.
- `leshy beside "COMMAND"` runs one in a pane beside the session.
- `leshy show shot.png` shows a picture, or `--beside` keeps it in the pane. On Windows it always goes in the pane.
- `leshy browse 3000` shows a web page beside the session, drawn by Ladybird, which has to be installed on the
  computer with the window, even when the session is on another machine. You can also type an address
  in the palette. Ctrl+Alt+. moves to it, then Ctrl+L goes to an address, Ctrl+R reloads and Alt+Left goes back.
  Agents can read, click and type in it. A page asked for from another machine needs your yes, and is kept to
  its own site. It comes back where you left it when the window is opened again.
- `leshy send report.pdf far` copies files and folders to another machine, or into a folder there with
  `far:/tmp`. `leshy fetch far:notes.md` copies them here. Both run `scp`, ask before replacing a file and never
  replace a folder. The palette has both too, as "send a file" and "fetch a file": pick the file, then the machine.
  The copy runs in the background, even with the window closed, and the bar shows how far it has got. A box opens when it needs
  an answer, such as a password. Click the line in the bar to watch it, and press Ctrl+C there to stop it. On Windows, a fetched file whose name Windows refuses
  is kept with `_` in place of what it can't use.
- `leshy read notes.md` prints a Markdown file, laid out to fit.
- `leshy install far` puts leshy on another machine that runs 64-bit Linux, or updates it there. It runs the public installer over ssh.
  Without leshy there, tabs on that machine are plain ssh and end with the window.
- `leshy ls` lists the sessions, and `leshy stop` ends them all.
- After an update, your shells move to the new leshy the next time you open it. `leshy --version` says which you have. On Windows, the installer puts the new one in place
  while the old one runs.

## Settings

`~/.config/leshy/init.lua` returns a table, all optional. Saving applies it, except `font` and
`decorations`, which need a new window, and `scrollback` and `shell`, which need a new tab. A mistake shows
in the bottom line, and the last working settings stay.

```lua
return {
  font = "CaskaydiaCove Nerd Font",
  font_size = machine == "framework" and 16 or 14,
  motion = true,
  opacity = 0.7,
  decorations = false,
  notifications = true,
  glass = false,
  tabs = "bottom",
  scrollback = 50000,
  shell = { "zsh", "-l" },
  hosts = { s1 = "laptop" },
  keys = {
    ["ctrl+shift+p"] = "pick",
    ["ctrl+0"] = false,
    ["ctrl+shift+g"] = function(pane)
      return { type = pane.remote and "uptime" or "git status" }
    end,
  },
}
```

- `tabs` is `bottom`, `left`, `right` or `machines`.
- `opacity` is how solid the background is, from 0 to 1. `Ctrl+Shift+O` switches between that and solid. On Linux it needs
  Wayland, and on Windows it needs `glass`.
- `decorations = true` brings back the title bar and border. Without them, move and resize the window with your desktop's
  own shortcuts, such as holding Meta and dragging with the left or right button on KDE. On Windows, leshy does the
  same with the Windows key. On X11 the title bar always stays.
- `notifications = false` stops leshy telling you that a tab wants you while its window isn't in front.
- `glass` blurs what is behind the window. It needs Windows 11, and does nothing elsewhere.
- `require("mine")` reads `mine.lua` from beside `init.lua`, and saving that applies it too.
- `machine` is this computer's name, and `system` is `windows` or `linux`.
- Actions: `palette`, `copy`, `paste`, `pick`, `zoom_in`, `zoom_out`, `zoom_reset`, `close`, `reopen`,
  `hide`, `new_tab`, `new_local_tab`, `previous_tab`, `next_tab`, `previous_machine`, `next_machine`,
  `next_waiting`, `other_pane`, `fullscreen`, `opacity`, `previous_screen`, `next_screen`, `center`,
  `center_wide`, `find`, `scroll_up`, `scroll_down`, `scroll_top`, `scroll_bottom`, `web_page`, `send`, `fetch`, or `{ type = "text" }`. A function gets
  `pane.name`, `pane.remote` and `pane.selection`, and returns an action or nothing.
