; komorebi.ahk -- i3-style keybindings for komorebi (AutoHotkey v2)
;
; Translated from ~/.config/i3/config.  $mod = Win (Mod4), as in i3.
; AutoHotkey is used instead of whkd because it can override reserved
; Win+key shortcuts (Win+D, Win+E, Win+R, Win+V, Win+arrows, ...) and it
; supports i3-style modes (resize, pass-through).
;
; install.ps1 copies this to %USERPROFILE%\komorebi-i3\. This script is the
; one entry point (the "komorebi-i3" Start menu and login shortcut): it starts
; komorebi and latex-input.ahk if they aren't running, and $mod+Shift+e stops
; all three.

#Requires AutoHotkey v2.0
#SingleInstance Force
#UseHook true
InstallKeybdHook()
A_MenuMaskKey := "vkE8"          ; stop a lone Win press from opening Start

; ---------------------------------------------------------------- settings
TERMINAL   := "wt.exe"           ; i3-sensible-terminal
; Win+L = focus right only when an admin has set DisableLockWorkstation=1;
; otherwise Windows takes Win+L to lock. Win+x locks in both cases (see
; LockScreen below).
; Default for new windows on every workspace. Must match
; "window_container_behaviour" in komorebi.json.
DEFAULT_BEHAVIOUR := "Append"    ; Append = i3 "workspace_layout stacking"

; ----------------------------------------------------------------- helpers
K(args) {
    RunWait("komorebic.exe " args, , "Hide")
}

KQuery(what) {
    tmp := A_Temp "\komorebic-query.txt"
    RunWait(A_ComSpec ' /c komorebic.exe query ' what ' > "' tmp '" 2>nul', , "Hide")
    try return Trim(FileRead(tmp), " `t`r`n")
    return ""
}

global Mode := ""
SetMode(name) {
    global Mode := name
    if (name = "")
        ToolTip()
    else
        ToolTip(" " name " ", A_ScreenWidth // 2 - 60, 0)
}

; komorebi can only toggle a workspace's new-window behaviour, not set it,
; so keep track of each workspace's current setting here.
global WsBehaviour := Map()
SetBehaviour(want) {
    ws := KQuery("focused-workspace-name")
    cur := WsBehaviour.Has(ws) ? WsBehaviour[ws] : DEFAULT_BEHAVIOUR
    if (cur != want) {
        K("toggle-workspace-window-container-behaviour")
        WsBehaviour[ws] := want
    }
}

; i3 "stacking": up/down moves through the windows of a stack and only
; leaves it at the ends. left/right always moves to the next container.
FocusDir(dir) {
    if ((dir = "up" || dir = "down") && KQuery("focused-container-kind") = "Stack") {
        cyc  := (dir = "down") ? "next" : "previous"
        back := (dir = "down") ? "previous" : "next"
        before := Integer("0" KQuery("focused-window-index"))
        K("cycle-stack " cyc)
        after := Integer("0" KQuery("focused-window-index"))
        if ((dir = "down") ? after > before : after < before)
            return
        K("cycle-stack " back)   ; we wrapped around the stack: undo, leave it
    }
    K("focus " dir)
}

; i3 "move": a window inside a stack is pulled out of the stack first.
MoveDir(dir) {
    if (KQuery("focused-container-kind") = "Stack")
        K("unstack")
    K("move " dir)
}

; ------------------------------------------------------ start / stop all
LATEX_SCRIPT := A_ScriptDir "\latex-input.ahk"

LatexWindow() {
    DetectHiddenWindows(true)
    SetTitleMatchMode(2)
    return WinExist(LATEX_SCRIPT " ahk_class AutoHotkey")
}

StartAll() {
    if !ProcessExist("komorebi.exe")
        Run("komorebic.exe start --bar", , "Hide")
    if (FileExist(LATEX_SCRIPT) && !LatexWindow())
        Run('"' A_AhkPath '" "' LATEX_SCRIPT '"')
}

StopAll() {
    K("stop --bar")
    if (hwnd := LatexWindow())
        WinClose(hwnd)
    ExitApp()
}

StartAll()

; ------------------------------------------------------------ lock screen
; i3lock + xautolock. With DisableLockWorkstation=1, Windows won't lock at all:
; not with LockWorkStation, nor after the screensaver or sleep. Disconnecting
; the session (what "Switch user" does) still works: it shows the sign-in
; screen, needs the password, and keeps every app running. While locking is
; blocked, this script does that when the screensaver starts, the display
; turns off, or the PC goes to sleep. Otherwise Windows locks by itself.
LOCK_POLICY := "Software\Microsoft\Windows\CurrentVersion\Policies\System"

LockBlocked() {
    for root in ["HKLM", "HKCU"]
        if RegRead(root "\" LOCK_POLICY, "DisableLockWorkstation", 0)
            return true
    return false
}

LockScreen() {
    if (!LockBlocked() && DllCall("LockWorkStation"))
        return
    ; WTS_CURRENT_SERVER_HANDLE, WTS_CURRENT_SESSION, don't wait
    if !DllCall("wtsapi32\WTSDisconnectSession", "Ptr", 0, "UInt", 0xFFFFFFFF, "Int", false)
        MsgBox("Could not lock or disconnect the session (error " A_LastError ").", "komorebi", "Icon!")
}

LockIfWindowsWont() {
    if LockBlocked()
        LockScreen()
}

global SaverWasRunning := false
CheckScreenSaver() {
    global SaverWasRunning
    running := 0
    DllCall("SystemParametersInfo", "UInt", 0x72, "UInt", 0, "Int*", &running, "UInt", 0)  ; SPI_GETSCREENSAVERRUNNING
    if (running && !SaverWasRunning)
        LockIfWindowsWont()
    SaverWasRunning := running
}
SetTimer(CheckScreenSaver, 2000)

OnPowerBroadcast(wParam, lParam, *) {
    if (wParam = 4)                                              ; PBT_APMSUSPEND
        LockIfWindowsWont()
    else if (wParam = 0x8013 && NumGet(lParam, 20, "UInt") = 0)  ; display turned off
        LockIfWindowsWont()
}
DisplayStateGuid := Buffer(16)
DllCall("ole32\CLSIDFromString", "WStr", "{6FE69556-704A-47A0-8F24-C28D936FDA47}",
        "Ptr", DisplayStateGuid)                                 ; GUID_CONSOLE_DISPLAY_STATE
DllCall("RegisterPowerSettingNotification", "Ptr", A_ScriptHwnd, "Ptr", DisplayStateGuid, "UInt", 0)
OnMessage(0x218, OnPowerBroadcast)                               ; WM_POWERBROADCAST

; Known issue: after signing back in from a disconnect, the cursor can stay
; invisible (the mouse still works). Ctrl+Alt+Del, then Esc brings it back.
; Reloading cursors, pointer trails/shadow and switching to a second desktop
; don't; only the secure desktop does, and scripts can't switch to that.


; $mod+i (Hindi / LaTeX / English input mode) lives in latex-input.ahk.

; ======================================================= normal mode
#HotIf Mode = ""

#Enter::Run(TERMINAL)                         ; exec $term
#+q::K("close")                               ; kill
#d::Send("^{Esc}")                            ; i3-dmenu-desktop -> Start search
#+d::ComObject("Shell.Application").FileRun() ; dmenu_run -> Run dialog

; focus
#h::FocusDir("left")
#j::FocusDir("down")
#k::FocusDir("up")
#l::FocusDir("right")
#Left::FocusDir("left")
#Down::FocusDir("down")
#Up::FocusDir("up")
#Right::FocusDir("right")

; move
#+h::MoveDir("left")
#+j::MoveDir("down")
#+k::MoveDir("up")
#+l::MoveDir("right")
#+Left::MoveDir("left")
#+Down::MoveDir("down")
#+Up::MoveDir("up")
#+Right::MoveDir("right")

; Extra (not in i3): merge the focused window into the neighbour's stack.
#^h::K("stack left")
#^j::K("stack down")
#^k::K("stack up")
#^l::K("stack right")

; split h / split v: new windows tile (instead of stacking), and the next
; one opens to the right / below when the layout allows it.
#b::(SetBehaviour("Create"), K("preselect-direction right"))
#v::(SetBehaviour("Create"), K("preselect-direction down"))

#f::K("toggle-monocle")                       ; fullscreen toggle

; layout stacking / tabbed: stack the workspace; new windows join the stack
#s::(K("stack-all"), SetBehaviour("Append"))
#w::(K("stack-all"), SetBehaviour("Append"))
; layout toggle split: undo the stack; new windows tile
#e::(K("unstack-all"), SetBehaviour("Create"))

#+Space::K("toggle-float")                    ; floating toggle
#Space::K("toggle-workspace-layer")           ; focus mode_toggle
; $mod+a / $mod+c (focus parent/child): komorebi has no container tree.

; workspaces 1..10 (named, so they behave like i3's global workspaces)
HotIf((*) => Mode = "")
Loop 10 {
    n := A_Index, key := Mod(n, 10)
    Hotkey("#" key,  ((w, *) => K("focus-named-workspace " w)).Bind(n))
    Hotkey("#+" key, ((w, *) => K("send-to-named-workspace " w)).Bind(n))
}
HotIf()

#+c::(K("reload-configuration"), Reload())    ; reload
#+r:: {                                       ; restart
    K("stop --bar")
    K("start --bar")
    Reload()
}
#+e:: {                                       ; exit
    if MsgBox("You pressed the exit shortcut. Do you really want to exit komorebi?",
              "komorebi", "YesNo Icon! Default2") = "Yes"
        StopAll()           ; start again from the "komorebi-i3" Start menu entry
}
#x::LockScreen()                              ; exec i3lock

#r::SetMode("resize")
#PrintScreen:: {                              ; flameshot gui
    try Run("flameshot gui")
    catch
        Run("ms-screenclip:")
}

; floating_modifier: Win + left-drag moves the window under the cursor
#LButton:: {
    CoordMode("Mouse", "Screen")
    MouseGetPos(&mx, &my, &hwnd)
    WinGetPos(&wx, &wy, , , hwnd)
    while GetKeyState("LButton", "P") {
        MouseGetPos(&nx, &ny)
        try WinMove(wx + nx - mx, wy + ny - my, , , hwnd)
        Sleep(10)
    }
}

; ======================================================= resize mode
#HotIf Mode = "resize"
h::K("resize-axis horizontal decrease")      ; shrink width
j::K("resize-axis vertical increase")        ; grow height
k::K("resize-axis vertical decrease")        ; shrink height
l::K("resize-axis horizontal increase")      ; grow width
Left::K("resize-axis horizontal decrease")
Down::K("resize-axis vertical increase")
Up::K("resize-axis vertical decrease")
Right::K("resize-axis horizontal increase")
Enter::SetMode("")
Escape::SetMode("")

#HotIf

; ================================================ pass-through ($mod+t)
; Turns off every other hotkey (e.g. for VNC/RDP); $mod+t again to leave.
#SuspendExempt
#t:: {
    Suspend(-1)
    SetMode(A_IsSuspended ? "pass-through" : "")
}
#SuspendExempt False
