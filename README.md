# komorebi-i3

i3-style tiling on Windows: [komorebi](https://github.com/LGUG2Z/komorebi) (v0.1.41) with an
[AutoHotkey v2](https://www.autohotkey.com/) script that ports the `bindsym` lines of an i3 config,
a top bar in place of i3bar + i3blocks, and a LaTeX math input mode ported from an m17n input method.

## Install

```powershell
git clone https://github.com/wecacuee/komorebi-i3.git
cd komorebi-i3
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Without git, download the repo as a ZIP (Code > Download ZIP), unzip it, and run the same command in the unzipped folder.

`install.ps1`:

1. Installs komorebi and AutoHotkey v2 with winget, if they're missing. komorebi only comes as an all-users installer, so Windows asks for admin approval once. AutoHotkey installs for your account only and needs no admin. Pass `-SkipDependencies` to skip this step.
2. Copies `komorebi.json` and `komorebi.bar.json` to `%USERPROFILE%`. Any different file already there is backed up as `*.bak-<date>`. It also copies `komorebi.ahk` and `latex-input.ahk` to `%USERPROFILE%\komorebi-i3\`.
3. Adds one **komorebi-i3** shortcut to the Start menu and to login (`shell:startup`), then starts it. It runs `komorebi.ahk`, which starts komorebi and `latex-input.ahk` if they aren't running. Win+Shift+e stops all three; open Start > komorebi-i3 to start them again. Pass `-NoStart` to not start anything now.
4. Turns on the screen lock: the blank screensaver starts after 10 idle minutes and locks the screen, and Windows asks for your password when the PC wakes from sleep. Change the delay with `-LockMinutes 5`, or pass `-LockMinutes 0` to leave these settings alone. These are per-user settings, so no admin is needed.
5. Removes the i3 shortcuts that the earlier PowerToys version put into Keyboard Manager.

Running it again updates the installed files.

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```

This stops komorebi and both scripts, removes the Start menu and login shortcuts and `%USERPROFILE%\komorebi-i3`, restores the `komorebi.json` / `komorebi.bar.json` you had before (or deletes them), and restores your screensaver settings. Sign-in after sleep stays on.

- `-KeepConfig` leaves the komorebi config files in place.
- `-RemoveDependencies` also uninstalls komorebi (admin approval) and AutoHotkey.

## Files

| File | Purpose |
|---|---|
| `komorebi.json` | layout and window rules (i3 `workspace_layout`, `for_window`, colours) |
| `komorebi.bar.json` | top bar (i3bar + i3blocks) |
| `komorebi.ahk` | keybindings and modes (`bindsym`, `mode`) |
| `latex-input.ahk` | `$mod+i` input mode: LaTeX math, Hindi, English. Generated from the `.mim` |
| `mim2ahk.py` | regenerates `latex-input.ahk`: `python3 mim2ahk.py` |
| `m17n/bslash-math-latex.mim` | the m17n math input method (LGPL 2.1+, from m17n-contrib) |
| `install.ps1`, `uninstall.ps1` | install / uninstall |

## Keybindings ($mod = Win)

| Keys | i3 | komorebi |
|---|---|---|
| Win+Enter | `exec $term` | Windows Terminal |
| Win+Shift+q | `kill` | `close` |
| Win+d / Win+Shift+d | i3-dmenu-desktop / dmenu_run | Start search / Run dialog |
| Win+h/j/k/l, arrows | `focus` | `focus`. In a stack, j/k step through it first (like i3 stacking). Win+l only with `DisableLockWorkstation=1`, otherwise Win+L locks: use Win+Right |
| Win+Shift+h/j/k/l, arrows | `move` | `move`. A window in a stack is unstacked first |
| Win+Ctrl+h/j/k/l | — | extra: add the window to the neighbouring stack |
| Win+b / Win+v | `split h` / `split v` | new windows tile; next one opens right / below |
| Win+f | `fullscreen toggle` | `toggle-monocle` |
| Win+s / Win+w | `layout stacking` / `tabbed` | `stack-all`; new windows join the stack |
| Win+e | `layout toggle split` | `unstack-all`; new windows tile |
| Win+Shift+Space | `floating toggle` | `toggle-float` |
| Win+Space | `focus mode_toggle` | `toggle-workspace-layer` (tiling ↔ floating) |
| Win+1…0 / Win+Shift+1…0 | `workspace N` / `move container to workspace N` | `focus-` / `send-to-named-workspace N` |
| Win+Shift+c / r / e | reload / restart / exit | the same. Exit asks first, then stops komorebi and both scripts |
| Win+x | `exec i3lock` | lock the screen; see [Screen lock](#screen-lock) |
| Win+r | resize mode | h/l width, j/k height, arrows too; Esc/Enter leaves |
| Win+t | pass-through mode | all hotkeys off until Win+t again |
| Win+i | ibus mode | see [Input mode](#input-mode-latex-math-hindi) |
| Win+PrintScreen | `flameshot gui` | flameshot if installed, otherwise Snipping Tool |
| Win+left-drag | `floating_modifier` | moves the window |

## Input mode: LaTeX math, Hindi

Replaces `bindsym $mod+i mode "h: hindi; t: latex; esc: english"` and its ibus engines.

| Keys | Effect |
|---|---|
| Win+i, then t | math input on ("TeX" shows top right): `\alpha` → α, `\to` → →, `\setR` → ℝ, `x^2` → x², `a_n` → aₙ, `\bbR` → ℝ |
| Win+i, then h | Hindi keyboard, math input off |
| Win+i, then Esc / Enter | English (US) keyboard, math input off |

How it compares with the m17n method:

- **When text is replaced.** A sequence that can't grow any longer (`\alpha`, `^2`, `\setR`) is replaced as soon as you type it, as in m17n. A sequence that is the start of a longer one (`\in` → `\int`, `\infty`; `\int` → `\inters`) waits until you type space, Enter, Tab, punctuation or another `\`. That character is kept: `\in ` gives `∈ `. m17n also accepts any other key here; AutoHotkey can't.
- **Duplicates.** The `.mim` defines `\le`, `\in`, `\circ`, `\bar` and `\prime` twice; the later copies come from the generated alphabet blocks (`\le` = "e", `\in` = "𝑛"). The first, mathematical meaning is kept.
- **No candidate list or preedit underline.** What you type appears normally and is then replaced.
- **Hindi.** Windows has no ITRANS layout, so `h` switches to the built-in Hindi Traditional (InScript) keyboard. Add it under Settings > Time & language > Language & region (no admin needed).
- **Changing the table.** Edit `m17n/bslash-math-latex.mim`, run `python3 mim2ahk.py`, then run `install.ps1` again.

## Screen lock

Replaces i3lock + xautolock. Win+x locks; the blank screensaver (after `-LockMinutes`, default 10) and sleep lock too.

- **Locking allowed** (no `DisableLockWorkstation`): Windows locks by itself. Win+x is the same as Win+L, and `install.ps1` turns on "On resume, display logon screen" for the screensaver and sign-in after sleep.
- **Locking turned off by an admin** (`DisableLockWorkstation=1`, in HKLM or HKCU): Windows then refuses to lock in any way. Instead `komorebi.ahk` disconnects your session, which is what Switch user does: the sign-in screen appears and asks for your password, PIN or Windows Hello, and your apps keep running. It does this on Win+x, when the screensaver starts, when the display turns off and when the PC goes to sleep. This only works while `komorebi.ahk` is running, and it doesn't work if the admin also turned off fast user switching. To check, press Ctrl+Alt+Del: if **Switch user** is in the menu, it works.
  - **Known issue:** after you sign back in, the cursor may be invisible (the mouse still works). Press **Ctrl+Alt+Del, then Esc** to bring it back. This is a Windows bug with reconnecting a session. Reloading the cursors, pointer trails, switching to another desktop and resetting the graphics driver (Win+Ctrl+Shift+B) don't fix it, and a script can't do what Ctrl+Alt+Del does.

Change the timeout in Settings > Personalization > Lock screen > Screen saver.

## Differences from i3

- **Stacking is the default.** `window_container_behaviour: Append` is komorebi's version of `workspace_layout stacking`. Stacks are shown as tabs (the stackbar), not as i3's vertical list of titles.
- **No container tree,** so `focus parent` / `focus child` (Win+a / Win+c) are left unbound. Win+b/v can only place the next window when a neighbour exists in that direction.
- **Win+L means focus right** only if an admin has set `DisableLockWorkstation=1`. Otherwise Windows takes Win+L to lock the screen before AutoHotkey sees it; use Win+Right.
- **Things Windows already does:** media, volume and brightness keys, the battery warning, autostart (`dex`).
- **Bar.** There is no volume or timer widget; the tray icons stand in for volume, and the CPU widget replaces load average.
- **Not ported:** the `workspace-1.json` layout restore and touchpad `xinput` settings.
- **More monitors:** add a second `monitors` entry in `komorebi.json` with workspaces whose names are not already used.
- **Focus follows mouse:** install [masir](https://github.com/LGUG2Z/masir) and start with `komorebic start --bar --masir`.
