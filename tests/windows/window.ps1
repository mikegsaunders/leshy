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
Check 'the shell knows its session' { (Test-Path "$far/socket") -and (Get-Content "$far/socket") -match '^[0-9]+$' }
Press 'Get-ChildItem C:/Windows | Select-Object -First 15~'
Start-Sleep 2
Shot 'powershell'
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
$window = Open 'again'
Press 'Set-Content $env:TEMP/leshy-far/kept $kept~'
Check 'the shell outlives the window' { (Test-Path "$far/kept") -and (Get-Content "$far/kept") -eq '42' }
Shot 'again'
Press 'exit~'
Check 'the last shell to end closes the window' { $window.HasExited }
if (-not $window.HasExited) { Stop-Process -Id $window.Id }
& $program stop
Check 'nothing is left when it stops' { -not (Get-Process leshy -ErrorAction SilentlyContinue) }
Get-Content "$out/powershell-errors.txt", "$out/powershell-said.txt", "$out/again-errors.txt", "$out/again-said.txt"
exit $failed
