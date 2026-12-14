# terminal-shot.ps1
# Captura limpia de una sesion de terminal: solo el contenido, sin barra de
# pestanas ni bordes de ventana. Usa Windows Terminal (perfil por defecto:
# Catppuccin Mocha + JetBrainsMono Nerd Font).
#
# Ejemplo:
#   powershell -NoProfile -ExecutionPolicy Bypass -File terminal-shot.ps1 `
#     -Command "docker ps","docker images" `
#     -Prompt "PS C:\Users\Nieves>" `
#     -OutFile capturas\terminal-docker.png
#
# Para WSL:
#   ... -Shell wsl -Command "uname -a","lsb_release -a" -OutFile capturas\wsl.png

[CmdletBinding()]
param(
    [string[]]$Command = @(),
    [string]$CommandFile = "",
    [ValidateSet("powershell", "wsl")]
    [string]$Shell = "powershell",
    [string]$Prompt = "",
    [string]$OutFile = "",
    [int]$Width = 1100,
    [int]$Height = 620,
    [int]$Padding = 14,
    [int]$TimeoutSeconds = 90,
    [switch]$KeepOpen,
    [switch]$Json
)

$ErrorActionPreference = "Stop"

function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $encoding)
}

function Get-Commands {
    if ($CommandFile) {
        if (-not (Test-Path -LiteralPath $CommandFile)) {
            throw "No existe el archivo de comandos: $CommandFile"
        }
        return @(Get-Content -LiteralPath $CommandFile -Encoding UTF8 | Where-Object { $_.Trim().Length -gt 0 })
    }
    return @($Command | Where-Object { $_.Trim().Length -gt 0 })
}

$commands = @(Get-Commands)
if (-not $commands -or $commands.Count -eq 0) {
    throw "Indica al menos un comando con -Command o -CommandFile."
}
# Permite pasar varios comandos en una sola cadena separada por saltos de linea.
if ($commands.Count -eq 1 -and $commands[0] -match "[\r\n]") {
    $commands = @($commands[0] -split "\r?\n|\r" | Where-Object { $_.Trim().Length -gt 0 })
}

if (-not $OutFile) {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $OutFile = Join-Path (Get-Location) "capturas\terminal-$stamp.png"
}
$OutFile = [System.IO.Path]::GetFullPath($OutFile)
$outDir = Split-Path -Parent $OutFile
if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

$tempDir = Join-Path $env:TEMP ("informe-shot-" + [Guid]::NewGuid().ToString("N").Substring(0, 10))
New-Item -ItemType Directory -Force -Path $tempDir | Out-Null
$commandsFile = Join-Path $tempDir "commands.b64"
$markerFile = Join-Path $tempDir "done.txt"
$rawShot = Join-Path $tempDir "raw.png"
$title = "informe-shot-" + [Guid]::NewGuid().ToString("N").Substring(0, 8)

# Comandos codificados en base64, uno por linea (evita problemas de comillas).
$lines = foreach ($cmd in $commands) {
    [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($cmd))
}
Write-Utf8NoBom -Path $commandsFile -Content (($lines -join "`n") + "`n")

# Prompt por defecto
if (-not $Prompt) {
    if ($Shell -eq "powershell") {
        $Prompt = "PS C:\Users\$env:USERNAME>"
    } else {
        $wslUser = "nieves"
        $wslHost = "ubuntu"
        try {
            $u = (& wsl.exe -e bash -lc "whoami" 2>$null | Select-Object -First 1)
            $h = (& wsl.exe -e bash -lc "hostname" 2>$null | Select-Object -First 1)
            if ($u) { $wslUser = $u.Trim() }
            if ($h) { $wslHost = $h.Trim() }
        } catch { }
        $Prompt = "${wslUser}@${wslHost}:~$"
    }
}

$sleepSeconds = if ($KeepOpen) { 300 } else { 8 }

if ($Shell -eq "powershell") {
    $scriptPath = Join-Path $tempDir "run.ps1"
    $promptB64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Prompt))
    $script = @"
`$ErrorActionPreference = 'Continue'
`$Host.UI.RawUI.WindowTitle = '$title'
Clear-Host
`$prompt = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('$promptB64'))
`$marker = '$markerFile'
`$commandsFile = '$commandsFile'

function Write-Prompt {
    `$sigil = '>'
    `$prefix = `$prompt
    if (`$prompt -match '^(.*?)([>#`$])\s*`$') {
        `$prefix = `$Matches[1]
        `$sigil = `$Matches[2]
    }
    Write-Host -NoNewline `$prefix -ForegroundColor Blue
    Write-Host -NoNewline (`$sigil + ' ') -ForegroundColor Green
}

Get-Content -LiteralPath `$commandsFile -Encoding UTF8 | ForEach-Object {
    if (-not `$_.Trim()) { return }
    `$cmd = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(`$_))
    Write-Prompt
    Write-Host `$cmd
    try {
        Invoke-Expression `$cmd
    } catch {
        Write-Host `$_.Exception.Message -ForegroundColor Red
    }
}

Write-Host -NoNewline ([char]27 + '[?25l')
Set-Content -LiteralPath `$marker -Value 'done' -Encoding ASCII
Start-Sleep -Seconds $sleepSeconds
Write-Host -NoNewline ([char]27 + '[?25h')
"@
    Write-Utf8NoBom -Path $scriptPath -Content $script
    $wtArgs = @(
        "-w", "-1", "--focus", "new-tab",
        "--title", $title,
        "--suppressApplicationTitle",
        "-p", "Windows PowerShell",
        "powershell.exe", "-NoLogo", "-NoProfile", "-NoExit",
        "-ExecutionPolicy", "Bypass", "-File", $scriptPath
    )
} else {
    $scriptPath = Join-Path $tempDir "run.zsh"
    $wslScript = (& wsl.exe wslpath -a -u ($scriptPath -replace "\\", "/") 2>$null | Select-Object -First 1)
    $wslCommands = (& wsl.exe wslpath -a -u ($commandsFile -replace "\\", "/") 2>$null | Select-Object -First 1)
    $wslMarker = (& wsl.exe wslpath -a -u ($markerFile -replace "\\", "/") 2>$null | Select-Object -First 1)
    if (-not $wslScript -or -not $wslCommands -or -not $wslMarker) {
        throw "No se pudo convertir las rutas temporales a WSL. Comprueba que WSL esta instalado."
    }
    $script = @"
#!/usr/bin/env zsh
clear
printf '\033]0;$title\007'
marker='$wslMarker'
commands_file='$wslCommands'
source ~/.zshrc >/dev/null 2>&1 || true
PURPLE_SEP=">"
PROMPT='`$(purple_prompt)
%F{#C084FC}> %f'
clear
while IFS= read -r line; do
    [ -z "`$line" ] && continue
    cmd=`$(printf '%s' "`$line" | base64 -d)
    print -P -- "`$PROMPT"
    print -r -- "`$cmd"
    eval "`$cmd"
done < "`$commands_file"
printf '\033[?25l'
printf 'done\n' > "`$marker"
sleep $sleepSeconds
printf '\033[?25h'
"@
    Write-Utf8NoBom -Path $scriptPath -Content $script
    $wtArgs = @(
        "-w", "-1", "--focus", "new-tab",
        "--title", $title,
        "--suppressApplicationTitle",
        "-p", "Ubuntu",
        "wsl.exe", "-e", "zsh", $wslScript
    )
}

# ---------------------------------------------------------------------------
# Win32: localizar la ventana, ajustar tamano y capturar solo el area cliente
# ---------------------------------------------------------------------------

Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public class InformeWin32
{
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    public static extern bool GetClientRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    public static extern bool ClientToScreen(IntPtr hWnd, ref POINT lpPoint);

    [DllImport("user32.dll")]
    public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("kernel32.dll")]
    public static extern uint GetCurrentThreadId();

    [DllImport("user32.dll")]
    public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    [DllImport("user32.dll")]
    public static extern bool BringWindowToTop(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern IntPtr SetFocus(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdcBlt, uint nFlags);

    [DllImport("user32.dll")]
    public static extern bool SetProcessDPIAware();

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }

    public const uint SWP_NOZORDER = 0x0004;
    public const uint SWP_NOMOVE = 0x0002;
    public const uint SWP_NOSIZE = 0x0001;
    public const int SW_RESTORE = 9;
    public const uint WM_CLOSE = 0x0010;
    public const uint PW_CLIENTONLY = 0x0001;
    public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    public static readonly IntPtr HWND_NOTOPMOST = new IntPtr(-2);

    public static void ForceForeground(IntPtr hWnd)
    {
        uint pid;
        uint foregroundThread = GetWindowThreadProcessId(GetForegroundWindow(), out pid);
        uint targetThread = GetWindowThreadProcessId(hWnd, out pid);
        if (foregroundThread != targetThread)
        {
            AttachThreadInput(foregroundThread, targetThread, true);
        }
        ShowWindow(hWnd, SW_RESTORE);
        SetWindowPos(hWnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE);
        BringWindowToTop(hWnd);
        SetForegroundWindow(hWnd);
        SetFocus(hWnd);
        if (foregroundThread != targetThread)
        {
            AttachThreadInput(foregroundThread, targetThread, false);
        }
    }

    public static void SetTopmost(IntPtr hWnd, bool topmost)
    {
        SetWindowPos(hWnd, topmost ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE);
    }

    public static IntPtr FindWindow(string title)
    {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam)
        {
            if (!IsWindowVisible(hWnd)) return true;
            StringBuilder sb = new StringBuilder(1024);
            GetWindowText(hWnd, sb, sb.Capacity);
            string text = sb.ToString();
            if (text == title || text.Contains(title))
            {
                found = hWnd;
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }
}
"@ -ReferencedAssemblies System.Drawing

try { [InformeWin32]::SetProcessDPIAware() | Out-Null } catch { }

try {
    Add-Type -AssemblyName UIAutomationClient
    Add-Type -AssemblyName UIAutomationTypes
} catch { }

$wt = Get-Command wt.exe -ErrorAction SilentlyContinue
if (-not $wt) {
    throw "No se encontro Windows Terminal (wt.exe). Instalalo o usa la skill capturas-pantalla para una captura manual."
}

Start-Process -FilePath $wt.Source -ArgumentList $wtArgs | Out-Null

$deadline = (Get-Date).AddSeconds(25)
$hwnd = [IntPtr]::Zero
while ((Get-Date) -lt $deadline) {
    $hwnd = [InformeWin32]::FindWindow($title)
    if ($hwnd -ne [IntPtr]::Zero) { break }
    Start-Sleep -Milliseconds 400
}
if ($hwnd -eq [IntPtr]::Zero) {
    throw "No se encontro la ventana de Windows Terminal con titulo '$title'."
}

# Ajustar al tamano de cliente deseado y colocar en una posicion estable.
[InformeWin32]::ShowWindow($hwnd, [InformeWin32]::SW_RESTORE) | Out-Null
Start-Sleep -Milliseconds 400

$wr = New-Object InformeWin32+RECT
$cr = New-Object InformeWin32+RECT
[InformeWin32]::GetWindowRect($hwnd, [ref]$wr) | Out-Null
[InformeWin32]::GetClientRect($hwnd, [ref]$cr) | Out-Null
$borderW = ($wr.Right - $wr.Left) - ($cr.Right - $cr.Left)
$borderH = ($wr.Bottom - $wr.Top) - ($cr.Bottom - $cr.Top)
[InformeWin32]::SetWindowPos($hwnd, [IntPtr]::Zero, 80, 60, $Width + $borderW, $Height + $borderH, [InformeWin32]::SWP_NOZORDER) | Out-Null
[InformeWin32]::ForceForeground($hwnd)
Start-Sleep -Milliseconds 500

# Esperar a que el script termine los comandos.
$markerDeadline = (Get-Date).AddSeconds($TimeoutSeconds)
while ((Get-Date) -lt $markerDeadline -and -not (Test-Path -LiteralPath $markerFile)) {
    Start-Sleep -Milliseconds 300
}
if (-not (Test-Path -LiteralPath $markerFile)) {
    Write-Warning "Timeout esperando a que terminen los comandos; se captura el estado actual."
}
Start-Sleep -Milliseconds 900

# Capturar area cliente (sin barra de pestanas).
[InformeWin32]::GetClientRect($hwnd, [ref]$cr) | Out-Null
$pt = New-Object InformeWin32+POINT
$pt.X = 0
$pt.Y = 0
[InformeWin32]::ClientToScreen($hwnd, [ref]$pt) | Out-Null
$clientW = $cr.Right - $cr.Left
$clientH = $cr.Bottom - $cr.Top
if ($clientW -le 0 -or $clientH -le 0) {
    throw "La ventana no tiene un area cliente valida."
}

# Localizar el control del terminal con UI Automation. Su rectangulo excluye
# la barra de pestanas y el marco de la ventana, incluso en modo focus.
$captureX = $pt.X
$captureY = $pt.Y
$captureW = $clientW
$captureH = $clientH
$uia = $false
try {
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)
    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ClassNameProperty, "TermControl"
    )
    $term = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
    if ($term) {
        $rect = $term.Current.BoundingRectangle
        if ($rect.Width -gt 100 -and $rect.Height -gt 80) {
            $captureX = [int][Math]::Round($rect.X)
            $captureY = [int][Math]::Round($rect.Y)
            $captureW = [int][Math]::Round($rect.Width)
            $captureH = [int][Math]::Round($rect.Height)
            $uia = $true
        }
    }
} catch { }

# Respaldo: recortar la franja superior de la ventana si no hay UI Automation.
$cropTop = 0
if (-not $uia) {
    $cropTop = [int](30 * ($clientW / 1100.0))
}

$method = "screen"
$bmp = $null

if ($uia) {
    # El rectangulo de UI Automation ya es el area de texto del terminal.
    [InformeWin32]::ForceForeground($hwnd)
    Start-Sleep -Milliseconds 500
    $bmp = New-Object System.Drawing.Bitmap($captureW, $captureH)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($captureX, $captureY, 0, 0, $bmp.Size)
    $g.Dispose()
    $method = "uia-screen"
} else {
    # Respaldo 1: PrintWindow del area cliente, recortando la franja superior.
    $bmp = New-Object System.Drawing.Bitmap($clientW, $clientH)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $g.GetHdc()
    $printed = [InformeWin32]::PrintWindow($hwnd, $hdc, [InformeWin32]::PW_CLIENTONLY)
    $g.ReleaseHdc($hdc)
    $g.Dispose()

    if ($printed) {
        $bright = 0
        for ($y = 0; $y -lt $bmp.Height; $y += 8) {
            for ($x = 0; $x -lt $bmp.Width; $x += 8) {
                $p = $bmp.GetPixel($x, $y)
                if (($p.R + $p.G + $p.B) -gt 250) { $bright++ }
            }
        }
        if ($bright -lt 10) { $printed = $false }
    }

    if ($printed) {
        $method = "printwindow"
    } else {
        [InformeWin32]::ForceForeground($hwnd)
        Start-Sleep -Milliseconds 700
        $bmp.Dispose()
        $bmp = New-Object System.Drawing.Bitmap($clientW, $clientH)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size)
        $g.Dispose()
        $method = "screen"
    }

    if ($cropTop -gt 0 -and $cropTop -lt $bmp.Height - 40) {
        $cropRect = New-Object System.Drawing.Rectangle(0, $cropTop, $bmp.Width, $bmp.Height - $cropTop)
        $cropped = $bmp.Clone($cropRect, $bmp.PixelFormat)
        $bmp.Dispose()
        $bmp = $cropped
    }
}

$bmp.Save($rawShot, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

[InformeWin32]::SetTopmost($hwnd, $false) | Out-Null
if (-not $KeepOpen) {
    [InformeWin32]::PostMessage($hwnd, [InformeWin32]::WM_CLOSE, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
}

# ---------------------------------------------------------------------------
# Recortar el espacio vacio inferior/superior y anadir margen
# ---------------------------------------------------------------------------

$src = New-Object System.Drawing.Bitmap($rawShot)
$bg = $src.GetPixel(20, $src.Height - 5)
$threshold = 14

# Ignorar el borde izquierdo y la barra de desplazamiento de la derecha.
$scanLeft = 5
$scanRight = $src.Width - 14
if ($scanRight -le $scanLeft) { $scanRight = $src.Width - 1 }

function Test-RowHasContent {
    param([System.Drawing.Bitmap]$Bitmap, [int]$Y)
    for ($x = $scanLeft; $x -lt $scanRight; $x += 2) {
        $p = $Bitmap.GetPixel($x, $Y)
        if ([Math]::Abs($p.R - $bg.R) -gt $threshold -or
            [Math]::Abs($p.G - $bg.G) -gt $threshold -or
            [Math]::Abs($p.B - $bg.B) -gt $threshold) {
            return $true
        }
    }
    return $false
}

$top = 0
$bottom = $src.Height - 1
$step = 2
$foundTop = $false
for ($y = 0; $y -lt $src.Height; $y += $step) {
    if (Test-RowHasContent -Bitmap $src -Y $y) { $top = $y; $foundTop = $true; break }
}
$foundBottom = $false
for ($y = $src.Height - 1; $y -ge 0; $y -= $step) {
    if (Test-RowHasContent -Bitmap $src -Y $y) { $bottom = $y; $foundBottom = $true; break }
}
if (-not $foundTop) { $top = 0 }
if (-not $foundBottom) { $bottom = $src.Height - 1 }

$top = [Math]::Max(0, $top - 2)
$bottom = [Math]::Min($src.Height - 1, $bottom + 2)
$cropH = $bottom - $top + 1
$cropW = $src.Width - 12
$cropRect = New-Object System.Drawing.Rectangle(2, $top, $cropW, $cropH)
$content = $src.Clone($cropRect, $src.PixelFormat)
$src.Dispose()

# Lienzo final con margen alrededor, usando el color de fondo del terminal.
$finalBmp = New-Object System.Drawing.Bitmap(($content.Width + 2 * $Padding), ($content.Height + 2 * $Padding))
$g = [System.Drawing.Graphics]::FromImage($finalBmp)
$g.Clear($bg)
$g.DrawImage($content, $Padding, $Padding, $content.Width, $content.Height)
$g.Dispose()
$content.Dispose()
$finalBmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$finalBmp.Dispose()

$bytes = (Get-Item -LiteralPath $OutFile).Length
$final = New-Object System.Drawing.Bitmap($OutFile)
$finalW = $final.Width
$finalH = $final.Height
$final.Dispose()

if ($bytes -lt 5000) {
    Write-Warning "La captura pesa menos de 5 KB; revisa que el terminal tenga contenido visible."
}

if ($Json) {
    [pscustomobject]@{
        path = $OutFile
        width = $finalW
        height = $finalH
        bytes = $bytes
        title = $title
        shell = $Shell
        commandCount = $commands.Count
        method = $method
        status = "ok"
    } | ConvertTo-Json -Compress
} else {
    Write-Host ("OK {0} {1}x{2} {3} KB" -f $OutFile, $finalW, $finalH, [Math]::Round($bytes / 1KB))
}

Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
