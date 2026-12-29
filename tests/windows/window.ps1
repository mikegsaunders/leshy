$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$out = Join-Path (Resolve-Path "$here/../..") 'target/window'
$far = Join-Path $env:TEMP 'leshy-far'
New-Item -ItemType Directory -Force $out, $far | Out-Null
Remove-Item "$far/*" -Recurse -ErrorAction SilentlyContinue
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo "/out:$(Join-Path $far ssh.exe)" (Join-Path $here ssh.cs)
if ($LASTEXITCODE -ne 0) { throw "the stand-in for ssh did not build" }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$env:PATH = "$far;$env:PATH"
$env:STAND_IN_LOG = "$far/typed"
$env:STAND_IN_HOME = "$far/home"
New-Item -ItemType Directory -Force "$far/home/papers", "$far/down" | Out-Null
$failed = 0

function Check($what, $test) {
    foreach ($try in 1..40) {
        if (& $test) { Write-Host "ok $what"; return }
        Start-Sleep -Milliseconds 250
    }
    Write-Host "not ok $what"
    $script:failed++
}

function Shot($name) {
    $area = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $picture = New-Object System.Drawing.Bitmap $area.Width, $area.Height
    [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($area.Location, [System.Drawing.Point]::Empty, $area.Size)
    $picture.Save("$out/$name.png")
}

$leshy = Start-Process "$here/../../target/leshy.exe" 'ssh far' -NoNewWindow -PassThru -RedirectStandardError "$out/errors.txt" -RedirectStandardOutput "$out/said.txt"
Check 'a window opens' { $leshy.Refresh(); $leshy.MainWindowHandle -ne 0 }
Check 'the other machine is asked for a shell' { (Test-Path "$far/typed.asked") -and @(Get-Content "$far/typed.asked").Count -ge 2 }
Start-Sleep 2
$null = (New-Object -ComObject WScript.Shell).AppActivate($leshy.Id)
Start-Sleep -Milliseconds 500
[System.Windows.Forms.SendKeys]::SendWait('hello there')
Check 'typing reaches it' { (Test-Path "$far/typed") -and (Get-Content -Raw "$far/typed") -eq 'hello there' }
Start-Sleep 1
Shot 'typed'
Check 'it is still running' { -not $leshy.HasExited }
if (-not $leshy.HasExited) { Stop-Process -Id $leshy.Id }
Get-Content "$out/errors.txt", "$out/said.txt"

$program = (Resolve-Path "$here/../../target/leshy.exe").Path
$told = "$far/told"

function Open($name) {
    $window = Start-Process $program -NoNewWindow -PassThru -RedirectStandardError "$out/$name-errors.txt" -RedirectStandardOutput "$out/$name-said.txt"
    Check "$name opens" { $window.Refresh(); $window.MainWindowHandle -ne 0 }
    Start-Sleep 4
    $null = (New-Object -ComObject WScript.Shell).AppActivate($window.Id)
    Start-Sleep -Milliseconds 500
    $window
}

function Press($text) { [System.Windows.Forms.SendKeys]::SendWait($text); Start-Sleep -Milliseconds 300 }

function Holds($path, $text) { (Test-Path -LiteralPath $path) -and (Get-Content -Raw -LiteralPath $path).Trim() -eq $text }

Set-Content "$far/the plan.txt" plan
Set-Content "$far/home/papers/letter.txt" old
& "$env:ProgramFiles/Git/usr/bin/bash.exe" -c 'cd "$(/usr/bin/cygpath -u "$STAND_IN_HOME")" && echo odd > "12:30?.log"'
Push-Location "$far/down"
$null | & $program send "$far\the plan.txt" far
Check 'a file is sent from a drive' { Holds "$far/home/the plan.txt" 'plan' }
$null | & $program send "$far\the plan.txt" far:papers
Check 'and into a folder there' { Holds "$far/home/papers/the plan.txt" 'plan' }
$null | & $program fetch far:papers
Check 'a folder is fetched' { Holds "$far/down/papers/letter.txt" 'old' }
$null | & $program fetch far:papers/letter.txt "$far\down"
Check 'a file is fetched into a drive' { Holds "$far/down/letter.txt" 'old' }
Set-Content "$far/home/papers/letter.txt" new
'n' | & $program fetch far:papers/letter.txt
Check 'nothing is replaced without asking' { Holds "$far/down/letter.txt" 'old' }
'y' | & $program fetch far:papers/letter.txt
Check 'and is once agreed' { Holds "$far/down/letter.txt" 'new' }
$null | & $program fetch 'far:12:30?.log'
Check 'a name Windows refuses is changed' { Holds "$far/down/12_30_.log" 'odd' }
Check 'nothing is left behind' { -not (Get-ChildItem -Force "$far/down" -Filter '.leshy-fetch-*') }
Pop-Location
Get-Content "$far/typed.asked" | Select-Object -Last 4

$known = "$HOME/.ssh/config"
$ours = -not (Test-Path $known)
if ($ours) {
    New-Item -ItemType Directory -Force "$HOME/.ssh" | Out-Null
    Set-Content $known "Host far`n  HostName 10.0.0.1"
}
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class Seen {
    struct Spot { public int X, Y; }
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr window, ref Spot spot);
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern void mouse_event(uint what, uint x, uint y, uint data, UIntPtr extra);
    public static void Click(IntPtr window, int x, int y) {
        var spot = new Spot { X = x, Y = y };
        ClientToScreen(window, ref spot);
        SetCursorPos(spot.X, spot.Y);
        System.Threading.Thread.Sleep(300);
        mouse_event(2, 0, 0, 0, UIntPtr.Zero);
        mouse_event(4, 0, 0, 0, UIntPtr.Zero);
    }
    delegate bool Each(IntPtr window, IntPtr extra);
    [DllImport("user32.dll")] static extern bool EnumWindows(Each each, IntPtr extra);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr window, StringBuilder name, int most);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern int ExtractIconEx(string path, int index, IntPtr large, IntPtr small, int count);
    public static int Icons(string path) { return ExtractIconEx(path, -1, IntPtr.Zero, IntPtr.Zero, 0); }
    public static int Consoles() {
        int count = 0;
        EnumWindows((window, extra) => {
            var name = new StringBuilder(200);
            GetClassName(window, name, 200);
            var said = name.ToString();
            if (IsWindowVisible(window) && (said == "ConsoleWindowClass" || said == "CASCADIA_HOSTING_WINDOW_CLASS")) count++;
            return true;
        }, IntPtr.Zero);
        return count;
    }
}
'@
function Drawn { Get-Process leshy -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -notlike '*leshy.exe*' } }
$consoles = [Seen]::Consoles()
$control = Start-Process "$env:WINDIR/System32/ping.exe" '-n 30 127.0.0.1' -PassThru
Check 'a program of its own shows a console' { [Seen]::Consoles() -gt $consoles }
Stop-Process -Id $control.Id
Check 'which goes with it' { [Seen]::Consoles() -eq $consoles }
Remove-Item "$far/typed", "$far/typed.asked" -ErrorAction SilentlyContinue
$first = Start-Process $program 'ssh far' -PassThru
Check 'leshy opens from outside a terminal' { @(Drawn).Count -eq 1 }
Check 'and still knows what it was asked' { Test-Path "$far/typed.asked" }
Check 'the first one has gone' { $first.HasExited }
Start-Sleep 3
Check 'no console window is beside it' { [Seen]::Consoles() -eq $consoles }
Press 'straight in'
Check 'the keyboard is its own' { (Test-Path "$far/typed") -and (Get-Content -Raw "$far/typed") -eq 'straight in' }
Shot 'alone'
Drawn | Stop-Process
Check 'it closes' { @(Drawn).Count -eq 0 }

$window = Open 'powershell'
Press 'Set-Content $env:TEMP/leshy-far/told $PSVersionTable.PSVersion.Major~'
Start-Sleep 1
Shot 'first'
Check 'PowerShell runs what is typed' { (Test-Path $told) -and (Get-Content $told) -match '^[57]' }
Press '$kept = 42~'
Press 'Set-Content $env:TEMP/leshy-far/size $Host.UI.RawUI.WindowSize.Width~'
Press 'Set-Content $env:TEMP/leshy-far/prompt {(}prompt{)}~'
Check 'the prompt is the usual one' { (Test-Path "$far/prompt") -and (Get-Content -Raw "$far/prompt") -match '^PS C:.*> ?\s*$' }
Check 'the shell knows its width' { (Test-Path "$far/size") -and [int](Get-Content "$far/size") -gt 60 }
Press 'Set-Content $env:TEMP/leshy-far/socket $env:LESHY_SESSION~'
Press 'Test-Path env:LESHY_HIDDEN | Set-Content $env:TEMP/leshy-far/hidden~'
Check 'the shell is not told how leshy started' { (Test-Path "$far/hidden") -and (Get-Content "$far/hidden") -eq 'False' }
Check 'the shell knows its session' { (Test-Path "$far/socket") -and (Get-Content "$far/socket") -match '^[0-9]+$' }
Press 'Get-ChildItem C:/Windows | Select-Object -First 15~'
Start-Sleep 2
Shot 'powershell'
function Paper {
    $area = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $picture = New-Object System.Drawing.Bitmap $area.Width, $area.Height
    [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($area.Location, [System.Drawing.Point]::Empty, $area.Size)
    $count = 0
    for ($x = 0; $x -lt $area.Width; $x += 10) { for ($y = 0; $y -lt $area.Height; $y += 10) { if (($picture.GetPixel($x, $y).ToArgb() -band 0xFFFFFF) -eq 0x0A1E24) { $count++ } } }
    $picture.Dispose()
    $count
}
$behind = New-Object System.Windows.Forms.Form -Property @{ BackColor = 'Magenta'; FormBorderStyle = 'None'; WindowState = 'Maximized'; ShowInTaskbar = $false }
$behind.Show()
$behind.Refresh()
[System.Windows.Forms.Application]::DoEvents()
$null = (New-Object -ComObject WScript.Shell).AppActivate($window.Id)
Start-Sleep 1
$settings = "$env:APPDATA/leshy"
New-Item -ItemType Directory -Force $settings | Out-Null
$solid = Paper
Write-Host "paper before glass: $solid"
Check 'the background is solid to begin with' { (Paper) -gt 1000 }
Set-Content "$settings/init.lua" 'return { glass = system == "windows" }'
Check 'glass lets what is behind show through' { (Paper) -lt 50 }
Start-Sleep 1
Shot 'glass'
Press '^ '
Start-Sleep 2
Shot 'glass-palette'
Press '{ESC}'
Set-Content "$settings/init.lua" 'return {}'
Check 'and turning it off makes it solid again' { (Paper) -gt 1000 }
Remove-Item "$settings/init.lua"
$behind.Close()
[System.Windows.Forms.Application]::DoEvents()
$null = (New-Object -ComObject WScript.Shell).AppActivate($window.Id)
Start-Sleep 1
Press 'Set-Location C:/Windows/System32~'
Start-Sleep 1
Press '^{]}'
Start-Sleep 4
Press 'Set-Content $env:TEMP/leshy-far/folder $PWD.Path~'
Check 'a new tab opens in the folder of the last' { (Test-Path "$far/folder") -and (Get-Content "$far/folder") -eq 'C:\Windows\System32' }
Press 'exit~'
Start-Sleep 2
if ($ours) {
    Remove-Item "$far/home/the plan.txt" -ErrorAction SilentlyContinue
    Press 'Set-Location $env:TEMP/leshy-far~'
    Start-Sleep 1
    Press '^ '
    Start-Sleep 1
    Press 'send a file~'
    Start-Sleep 1
    Shot 'files'
    Press 'the plan'
    Press '~'
    Start-Sleep 1
    Press 'far~'
    Check 'the palette sends a file' { Holds "$far/home/the plan.txt" 'plan' }
    Start-Sleep 1
    Shot 'sent'
    Press '~'
    Start-Sleep 2
    Press '^ '
    Start-Sleep 1
    Press 'fetch a file~'
    Start-Sleep 1
    Press 'far~'
    Start-Sleep 3
    Shot 'there'
    Press 'papers~'
    Start-Sleep 3
    Press 'letter~'
    Check 'the palette fetches a file' { Holds "$far/letter.txt" 'new' }
    Start-Sleep 1
    Press '~'
    Start-Sleep 2
    Remove-Item $known
}
function Paint($name, $colour) {
    $picture = New-Object System.Drawing.Bitmap 200, 150
    [System.Drawing.Graphics]::FromImage($picture).Clear([System.Drawing.Color]::FromName($colour))
    $picture.Save("$far/$name")
    $picture.Dispose()
}
function Shows($colour) {
    $wanted = [System.Drawing.Color]::FromName($colour).ToArgb()
    $area = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $picture = New-Object System.Drawing.Bitmap $area.Width, $area.Height
    [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($area.Location, [System.Drawing.Point]::Empty, $area.Size)
    $count = 0
    for ($x = 0; $x -lt $area.Width; $x += 10) { for ($y = 0; $y -lt $area.Height; $y += 10) { if ($picture.GetPixel($x, $y).ToArgb() -eq $wanted) { $count++ } } }
    $picture.Dispose()
    $count -gt 200
}
Press 'Set-Location $env:TEMP/leshy-far~'
Paint 'side one.png' 'Magenta'
Set-Content "$far/show.ps1" 'leshy show "side one.png"'
Set-Content "$far/lay.ps1" 'leshy beside "leshy read notes.md"'
Set-Content "$far/say.ps1" 'cmd /c "leshy beside --read > said.txt"'
Press './show.ps1~'
Check 'a picture is shown beside' { Shows 'Magenta' }
Shot 'picture'
Paint 'side one.png' 'Lime'
Check 'and changes when the file does' { Shows 'Lime' }
Press 'leshy beside --close~'
Check 'and closes' { -not (Shows 'Lime') }
Set-Content -Encoding utf8 "$far/notes.md" "# Trees`n`n- oak`n- ash`n`nThe end."
Press 'Clear-Host~'
Press 'leshy read notes.md~'
Start-Sleep 2
Shot 'read'
Press './lay.ps1~'
Start-Sleep 3
Press './say.ps1~'
Check 'a Markdown file is laid out' { (Test-Path "$far/said.txt") -and (Get-Content -Raw -Encoding utf8 "$far/said.txt") -match "Trees[\s\S]*$([char]0x2022) oak[\s\S]*The end" }
if (Test-Path "$far/said.txt") { Get-Content -Encoding utf8 "$far/said.txt" }
Press 'leshy beside --close~'
Remove-Item "$far/said.txt" -ErrorAction SilentlyContinue
Press 'Clear-Host~'
Press 'echo notes.md~'
Start-Sleep 1
$window.Refresh()
[Seen]::Click($window.MainWindowHandle, 40, 30)
Start-Sleep 4
Shot 'clicked'
Check 'a clicked Markdown file opens beside' { @(Get-CimInstance Win32_Process -Filter "Name = 'leshy.exe'" | Where-Object { $_.CommandLine -match 'read.*--stay.*notes.md' }).Count -eq 1 }
Press '%w'
Start-Sleep 1
Press 'leshy prepare "Set-Content $env:TEMP/leshy-far/asked yes" --why testing~'
Start-Sleep 3
Shot 'prepared'
Check 'a prepared command waits to be agreed' { -not (Test-Path "$far/asked") }
Press '~'
Check 'and then runs' { (Test-Path "$far/asked") -and (Get-Content "$far/asked") -eq 'yes' }
Start-Sleep 2
Check 'the session is listed' { (& $program ls | Out-String).Trim().Length -gt 0 }
& $program ls
$null = $window.CloseMainWindow()
Check 'the window closes' { $window.HasExited }
Start-Sleep 2
function Update($name) {
    Rename-Item $program "$name.exe"
    Copy-Item (Join-Path (Split-Path $program) "$name.exe") $program
    (Get-Item $program).LastWriteTime = Get-Date
}
function Servers { @(Get-CimInstance Win32_Process -Filter "Name = 'leshy.exe'" | Where-Object { $_.CommandLine -match ' server' }) }
Remove-Item "$far/kept" -ErrorAction SilentlyContinue
Check 'one server holds the shells' { @(Servers).Count -eq 1 }
Update 'older'
$window = Open 'updated'
Check 'a new build takes over' { @(Servers | Where-Object { $_.CommandLine -match 'server.* after ' }).Count -eq 1 }
Press 'Set-Content $env:TEMP/leshy-far/kept $kept~'
Check 'the shell outlives the update' { Holds "$far/kept" '42' }
Press 'Set-Content $env:TEMP/leshy-far/size $Host.UI.RawUI.WindowSize.Width~'
Press 'Get-ChildItem C:/Windows | Select-Object -First 15~'
Start-Sleep 2
Shot 'updated'
Press 'Set-Location C:/Windows/System32~'
Start-Sleep 1
Press '^{]}'
Start-Sleep 4
Remove-Item "$far/folder" -ErrorAction SilentlyContinue
Press 'Set-Content $env:TEMP/leshy-far/folder $PWD.Path~'
Check 'it still tells its folder' { Holds "$far/folder" 'C:\Windows\System32' }
Press '$newer = 7~'
$null = $window.CloseMainWindow()
Check 'the updated window closes' { $window.HasExited }
Start-Sleep 2
Remove-Item "$far/kept" -ErrorAction SilentlyContinue
Update 'old'
$window = Open 'twice'
Press 'Set-Content $env:TEMP/leshy-far/kept $newer~'
Check 'a second update keeps the newer shell' { Holds "$far/kept" '7' }
Shot 'twice'
Press 'exit~'
Start-Sleep 2
Press 'Set-Content $env:TEMP/leshy-far/kept $kept~'
Check 'and the older one' { Holds "$far/kept" '42' }
Check 'each build keeps only its own shells' { @(Servers).Count -eq 2 }
$null = $window.CloseMainWindow()
Check 'the second updated window closes' { $window.HasExited }
Start-Sleep 2
Remove-Item "$far/kept" -ErrorAction SilentlyContinue
$window = Open 'again'
Press 'Set-Content $env:TEMP/leshy-far/kept $kept~'
Check 'the shell outlives the window' { (Test-Path "$far/kept") -and (Get-Content "$far/kept") -eq '42' }
Shot 'again'
Press 'exit~'
Check 'the last shell to end closes the window' { $window.HasExited }
if (-not $window.HasExited) { Stop-Process -Id $window.Id }
& $program stop
Check 'nothing is left when it stops' { -not (Get-Process leshy -ErrorAction SilentlyContinue) }
$from = Resolve-Path "$here/../.."
& "$from/install.ps1" -Built
$home_of_it = "$env:LOCALAPPDATA/Programs/leshy"
$shortcut = "$([Environment]::GetFolderPath('Programs'))/leshy.lnk"
Check 'leshy has its icon' { [Seen]::Icons("$home_of_it/leshy.exe") -eq 1 -and [Seen]::Icons("$home_of_it/leshy-start.exe") -ge 1 }
Check 'and is on the PATH' { ([Environment]::GetEnvironmentVariable('Path', 'User') -split ';') -contains "$env:LOCALAPPDATA\Programs\leshy" }
$most = $consoles = [Seen]::Consoles()
Start-Process $shortcut
foreach ($look in 1..100) { $most = [Math]::Max($most, [Seen]::Consoles()); Start-Sleep -Milliseconds 30 }
Check 'the Start menu opens it' { @(Drawn).Count -eq 1 }
Check 'without a console at any moment' { $most -eq $consoles }
Start-Sleep 3
Remove-Item $told, "$far/kept" -ErrorAction SilentlyContinue
Press '$kept = 43~'
Press 'Set-Content $env:TEMP/leshy-far/told $PWD.Path~'
Check 'in the home folder' { Holds $told $HOME }
Shot 'installed'
$null = @(Drawn)[0].CloseMainWindow()
Check 'its window closes' { @(Drawn).Count -eq 0 }
(Get-Item "$from/target/leshy.exe").LastWriteTime = Get-Date
& "$from/install.ps1" -Built
Start-Process $shortcut
Check 'it opens after an update' { @(Drawn).Count -eq 1 }
Start-Sleep 4
Press 'Set-Content $env:TEMP/leshy-far/kept $kept~'
Check 'with the same shell' { Holds "$far/kept" '43' }
Check 'in the new build' { @(Servers | Where-Object { $_.CommandLine -match 'server.* after ' }).Count -eq 1 }
Check 'and is on the PATH once' { @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ -like '*Programs\leshy' }).Count -eq 1 }
Drawn | Stop-Process
& "$home_of_it/leshy.exe" stop
Check 'nothing is left of it when it stops' { -not (Get-Process leshy -ErrorAction SilentlyContinue) }
Get-Content "$out/powershell-errors.txt", "$out/powershell-said.txt", "$out/again-errors.txt", "$out/again-said.txt"
exit $failed
