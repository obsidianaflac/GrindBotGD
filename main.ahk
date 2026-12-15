; ============================================================
; GD Grind Macro - AutoHotkey v2
; Hotkeys:
;   F2 = copia "X, Y, 0xRRGGBB" bajo el cursor (calibracion)
;   F8 = inicio / pausa inmediata
; Config: config.ini (misma carpeta)
; ============================================================
#Requires AutoHotkey v2.0
#SingleInstance Force

SendMode "Event"
SetMouseDelay 30
SetKeyDelay 50, 50
CoordMode "Mouse", "Client"
CoordMode "Pixel", "Client"

; ---------------- Estado global ----------------
; OJO: AHK v2 no distingue mayusculas. P y p son la misma variable.
global CFG := A_ScriptDir "\config.ini"
global Running := false      ; F8
global ErrorFlag := false    ; modal ERROR detectado
global InHandler := false    ; manejando el error
global P := Map()            ; puntos {x,y}
global R := Map()            ; regiones {x1,y1,x2,y2}
global Col := Map()          ; colores
global GameWin := ""
global ActionDelay := 1000
global ErrorCooldown := 20000
global RefreshWait := 5000
global ScrollDur := 5000
global ScrollStep := 60
global ScrollNotches := 2
global ErrorPoll := 250
global LevelLoadTimeout := 20000
global LevelCompleteTimeout := 90000
global UiTimeout := 10000
global ColorVar := 40
global UseEscForBack := 1
global ClickDemonFace := 0
global ErrorVar := 10        ; tolerancia estricta modal ERROR
global LCVar := 20           ; tolerancia estricta Level Complete
global ErrorHits := 0        ; confirmaciones seguidas
global Fails := 0            ; fallos seguidos sin ciclo completo
global MaxFails := 3         ; tras N fallos seguidos pausa
global Streak := 0           ; problemas seguidos (para espera creciente)
global CooldownMax := 300000 ; tope de espera creciente (ms)
global LogFile := A_ScriptDir "\gd_macro.log"

LoadConfig()
Hotkey "F2", Calibrate
Hotkey "F8", ToggleRun
Hotkey "F3", Diag
SetTimer CheckError, ErrorPoll
ToolTip "GD Grind Macro listo. F8 = inicio/pausa, F2 = calibrar"
SetTimer () => ToolTip(), -3000
MainLoop()
return

; ============================================================
; CONFIG
; ============================================================
CfgStr(sec, key) {
    global CFG
    try
        return Trim(IniRead(CFG, sec, key))
    catch {
        MsgBox "Falta [" sec "] " key " en config.ini", "Error de config", 16
        ExitApp
    }
}

CfgInt(sec, key) => Integer(CfgStr(sec, key))

CfgPt(key) {
    a := StrSplit(CfgStr("Points", key), ",")
    return {x: Integer(Trim(a[1])), y: Integer(Trim(a[2]))}
}

CfgRect(key) {
    a := StrSplit(CfgStr("Regions", key), ",")
    return {x1: Integer(Trim(a[1])), y1: Integer(Trim(a[2]))
        , x2: Integer(Trim(a[3])), y2: Integer(Trim(a[4]))}
}

LoadConfig() {
    global CFG, P, R, Col
    global GameWin, ActionDelay, ErrorCooldown, RefreshWait
    global ScrollDur, ScrollStep, ScrollNotches, ErrorPoll
    global LevelLoadTimeout, LevelCompleteTimeout, UiTimeout
    global ColorVar, UseEscForBack, ClickDemonFace, ErrorVar, MaxFails, CooldownMax, LCVar

    if !FileExist(CFG) {
        MsgBox "No existe config.ini junto a main.ahk", "Error", 16
        ExitApp
    }
    GameWin := CfgStr("General", "GameWindow")
    ActionDelay := CfgInt("General", "ActionDelayMs")
    ErrorCooldown := CfgInt("General", "ErrorCooldownMs")
    RefreshWait := CfgInt("General", "RefreshWaitMs")
    ScrollDur := CfgInt("General", "ScrollDurationMs")
    ScrollStep := CfgInt("General", "ScrollStepMs")
    ScrollNotches := CfgInt("General", "ScrollNotches")
    ErrorPoll := CfgInt("General", "ErrorPollMs")
    LevelLoadTimeout := CfgInt("General", "LevelLoadTimeoutMs")
    LevelCompleteTimeout := CfgInt("General", "LevelCompleteTimeoutMs")
    UiTimeout := CfgInt("General", "UiTimeoutMs")
    ColorVar := CfgInt("General", "ColorVariation")
    UseEscForBack := CfgInt("General", "UseEscForBack")
    ClickDemonFace := CfgInt("General", "ClickDemonFace")
    ErrorVar := Integer(IniRead(CFG, "General", "ErrorVariation", "10"))
    MaxFails := Integer(IniRead(CFG, "General", "MaxConsecutiveFails", "8"))
    LCVar := Integer(IniRead(CFG, "General", "LevelCompleteVariation", "20"))
    CooldownMax := Integer(IniRead(CFG, "General", "CooldownMaxMs", "300000"))

    for k in ["Level1Button", "Level2Button", "PlayButton", "LikeMenuButton"
            , "RateMenuButton", "ThumbUp", "Stars10", "DemonFace"
            , "SubmitButton", "CompleteMenuButton", "BackArrow"
            , "RefreshButton", "ListScrollPoint", "ErrorOkButton"]
        P[k] := CfgPt(k)

    for k in ["ListHeader", "PlayArea", "DemonFaceArea", "LevelComplete"
            , "ErrorBg", "ErrorOk", "ListArrow"]
        R[k] := CfgRect(k)

    for k in ["ListHeader", "PlayGreen", "DemonRed", "LevelCompleteGreen"
            , "ErrorBg", "OkGreen", "ListArrowPink"]
        Col[k] := Integer(CfgStr("Colors", k))
}

; ============================================================
; HOTKEYS
; ============================================================
Calibrate(*) {
    MouseGetPos &x, &y
    c := Integer(PixelGetColor(x, y))
    rr := (c >> 16) & 0xFF
    gg := (c >> 8) & 0xFF
    bb := c & 0xFF
    txt := Format("{}, {}, 0x{:06X}", x, y, c & 0xFFFFFF)
    A_Clipboard := txt
    ToolTip "Copiado: " txt "`nRGB(" rr ", " gg ", " bb ")"
    SetTimer () => ToolTip(), -2500
}

ToggleRun(*) {
    global Running, ErrorFlag
    Running := !Running
    ErrorFlag := false
    ToolTip Running ? "RUN" : "PAUSA"
    SetTimer () => ToolTip(), -1500
}

; ============================================================
; VIGILANTE GLOBAL DEL MODAL ERROR
; ============================================================
CheckError() {
    global Running, InHandler, ErrorFlag, GameWin, ErrorVar, ErrorHits
    if !Running || InHandler || ErrorFlag
        return
    if !WinActive(GameWin) {
        ErrorHits := 0
        return
    }
    if FindColor("ErrorBg", "ErrorBg", ErrorVar) && FindColor("ErrorOk", "OkGreen", ErrorVar)
        ErrorHits += 1
    else
        ErrorHits := 0
    ; exige 2 lecturas seguidas
    if ErrorHits >= 2 {
        ErrorHits := 0
        ErrorFlag := true
        ToolTip "ERROR detectado"
        SetTimer () => ToolTip(), -1500
    }
}

; F3 = diagnostico: muestra que detecta ahora mismo
Diag(*) {
    global ErrorVar
    t := "Lista: " (IsList() ? "SI" : "no")
    t .= "`nPlayGreen: " (FindColor("PlayArea", "PlayGreen") ? "SI" : "no")
    t .= "`nErrorBg: " (FindColor("ErrorBg", "ErrorBg", ErrorVar) ? "SI" : "no")
    t .= "`nErrorOk: " (FindColor("ErrorOk", "OkGreen", ErrorVar) ? "SI" : "no")
    ToolTip t
    SetTimer () => ToolTip(), -4000
}

; ============================================================
; BUCLE PRINCIPAL
; ============================================================
MainLoop() {
    global Running, Fails, Streak
    while true {
        if !Running {
            Sleep 100
            continue
        }
        try {
            RunCycle()
            Fails := 0
            Streak := 0
            Log("ciclo OK")
        } catch Error as e {
            HandleFailure(e)
        }
    }
}

; Cualquier fallo: registra, intenta volver a la lista y sigue.
; Solo pausa si falla MaxFails veces seguidas.
HandleFailure(e) {
    global Fails, MaxFails
    if e.Message = "STOP"
        return
    try {
        if e.Message = "MODAL" {
            Log("modal ERROR detectado")
            HandleErrorModal()
            return
        }
        Fails += 1
        Log("fallo " Fails "/" MaxFails ": " e.Message)
        if Fails >= MaxFails {
            Fail(e)
            return
        }
        Recover()
    } catch Error as e2 {
        if e2.Message = "STOP"
            return
        if e2.Message = "MODAL" {
            try
                HandleErrorModal()
            return
        }
        Fail(e2)
    }
}

; Vuelve a la lista de niveles desde cualquier pantalla
Recover() {
    global ErrorVar, ErrorCooldown, RefreshWait
    Loop 6 {
        if IsList() {
            Log("recuperado: lista visible, enfriando")
            Cooldown()
            ClickPt("RefreshButton")
            Wait(RefreshWait)
            return
        }
        if FindColor("ErrorBg", "ErrorBg", ErrorVar) && FindColor("ErrorOk", "OkGreen", ErrorVar) {
            HandleErrorModal()
            return
        }
        Press("{Esc}")
        Wait(1500)
    }
    throw Error("RECOVER: no pude volver a la lista")
}

; Espera que se duplica en cada problema seguido: 20s, 40s, 80s... hasta CooldownMax
Cooldown() {
    global ErrorCooldown, CooldownMax, Streak
    ms := Min(ErrorCooldown * (2 ** Streak), CooldownMax)
    Streak += 1
    Log("enfriando " Round(ms / 1000) " s (racha " Streak ")")
    Wait(ms)
}

Log(msg) {
    global LogFile
    try FileAppend FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " msg "`n", LogFile
}

Fail(e) {
    global Running, Fails
    Running := false
    Fails := 0
    Log("PAUSA: " e.Message)
    SoundBeep 600, 300
    ToolTip "Pausado: " e.Message "`nVolver a la lista y F8 para reanudar"
    SetTimer () => ToolTip(), -6000
}

RunCycle() {
    global RefreshWait
    ProcessLevel("Level1Button")
    ProcessLevel("Level2Button")
    ClickPt("RefreshButton")
    Wait(RefreshWait)
    ScrollList("WheelDown")
    ScrollList("WheelUp")
}

ProcessLevel(listBtn) {
    global UiTimeout, LevelLoadTimeout, LevelCompleteTimeout, ClickDemonFace, LCVar
    ; 1) lista -> abrir nivel
    WaitList(UiTimeout, "lista de niveles")
    ClickPt(listBtn)
    ; 2) esperar pantalla del nivel (boton Play verde)
    WaitFor("PlayArea", "PlayGreen", LevelLoadTimeout, "pantalla del nivel")
    ; 3) Like
    ClickPt("LikeMenuButton")
    ClickPt("ThumbUp")
    ; 4) Rate Stars -> Demon (10) -> Submit
    ClickPt("RateMenuButton")
    SelectDemon()
    if ClickDemonFace
        ClickPt("DemonFace")
    ClickPt("SubmitButton")
    ; 5) jugar
    ClickPt("PlayButton")
    ; 6) Level Complete -> menu
    WaitFor("LevelComplete", "LevelCompleteGreen", LevelCompleteTimeout, "Level Complete", LCVar)
    Delay()
    ClickPt("CompleteMenuButton")
    WaitFor("PlayArea", "PlayGreen", UiTimeout, "volver a pantalla del nivel")
    ; 7) volver a la lista
    GoBack()
}

; clic en 10 con reintentos si GD pierde el clic
SelectDemon() {
    Loop 3 {
        ClickPt("Stars10")
        try {
            WaitFor("DemonFaceArea", "DemonRed", 3000, "cara Demon")
            return
        } catch Error as e {
            if e.Message != "TIMEOUT: cara Demon"
                throw e
        }
    }
    throw Error("TIMEOUT: cara Demon")
}

GoBack() {
    global UseEscForBack
    if UseEscForBack
        Press("{Esc}")
    else
        ClickPt("BackArrow")
    ; respaldo: si no aparece la lista, clic en flecha verde
    try {
        WaitList(4000, "lista")
    } catch Error as e {
        if e.Message = "MODAL" || e.Message = "STOP"
            throw e
        ClickPt("BackArrow")
    }
}

ScrollList(dir) {
    global P, ScrollDur, ScrollNotches, ScrollStep
    pt := P["ListScrollPoint"]
    Guard()
    EnsureGame()
    MouseMove pt.x, pt.y, 0
    end := A_TickCount + ScrollDur
    while A_TickCount < end {
        Guard()
        Send "{" dir " " ScrollNotches "}"
        Wait(ScrollStep)
    }
    Delay()
}

; ============================================================
; MANEJO DE ERROR "Level download failed"
; ============================================================
HandleErrorModal() {
    global ErrorFlag, InHandler, ErrorCooldown, RefreshWait
    InHandler := true
    try {
        ClickPt("ErrorOkButton")
        ; Esc solo si NO estamos ya en la lista (Esc en lista sale al menu)
        if !IsList()
            Press("{Esc}")
        Cooldown()
        ClickPt("RefreshButton")
        Wait(RefreshWait)
    } finally {
        InHandler := false
        ErrorFlag := false
    }
}

; ============================================================
; PRIMITIVAS
; ============================================================
Guard() {
    global Running, ErrorFlag, InHandler
    if !Running
        throw Error("STOP")
    if ErrorFlag && !InHandler
        throw Error("MODAL")
}

Wait(ms) {
    end := A_TickCount + ms
    while A_TickCount < end {
        Guard()
        Sleep 25
    }
    Guard()
}

Delay() {
    global ActionDelay
    Wait(ActionDelay)
}

EnsureGame() {
    global Running, GameWin
    if !WinExist(GameWin) {
        Running := false
        ToolTip "No encuentro la ventana de GD"
        throw Error("STOP")
    }
    if !WinActive(GameWin) {
        WinActivate GameWin
        if !WinWaitActive(GameWin, , 2) {
            Running := false
            throw Error("STOP")
        }
    }
}

ClickPt(name) {
    global P
    Guard()
    EnsureGame()
    pt := P[name]
    MouseMove pt.x, pt.y, 0
    Sleep 80
    Click "Down"
    Sleep 60
    Click "Up"
    Delay()
}

Press(keys) {
    Guard()
    EnsureGame()
    Send keys
    Delay()
}

FindColor(regionName, colorName, var := -1) {
    global R, Col, ColorVar
    rc := R[regionName]
    if var < 0
        var := ColorVar
    try
        return PixelSearch(&fx, &fy, rc.x1, rc.y1, rc.x2, rc.y2, Col[colorName], var)
    catch
        return false
}

; Lista de niveles = banner verde Y flecha rosa de pagina.
; El banner solo confunde con Level Complete y la pantalla del nivel.
IsList() => FindColor("ListHeader", "ListHeader") && FindColor("ListArrow", "ListArrowPink")

WaitList(timeoutMs, what) {
    end := A_TickCount + timeoutMs
    while A_TickCount < end {
        Guard()
        if IsList()
            return true
        Sleep 100
    }
    throw Error("TIMEOUT: " what)
}

WaitFor(regionName, colorName, timeoutMs, what, var := -1) {
    end := A_TickCount + timeoutMs
    while A_TickCount < end {
        Guard()
        if FindColor(regionName, colorName, var)
            return true
        Sleep 100
    }
    throw Error("TIMEOUT: " what)
}
