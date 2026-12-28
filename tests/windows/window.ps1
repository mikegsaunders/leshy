$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$out = Join-Path (Resolve-Path "$here/../..") 'target/window'
$far = Join-Path $env:TEMP 'leshy-far'
New-Item -ItemType Directory -Force $out, $far | Out-Null
Remove-Item "$far/*" -ErrorAction SilentlyContinue
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo "/out:$(Join-Path $far ssh.exe)" (Join-Path $here ssh.cs)
if ($LASTEXITCODE -ne 0) { throw "the stand-in for ssh did not build" }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$env:PATH = "$far;$env:PATH"
$env:STAND_IN_LOG = "$far/typed"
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

$leshy = Start-Process "$here/../../target/leshy.exe" 'ssh far' -PassThru -RedirectStandardError "$out/errors.txt" -RedirectStandardOutput "$out/said.txt"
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
exit $failed
