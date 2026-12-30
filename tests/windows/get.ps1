$ErrorActionPreference = 'Stop'
$from = Resolve-Path "$PSScriptRoot/../../target/release"
$to = "$env:LOCALAPPDATA\Programs\leshy"
$bad = Join-Path $env:TEMP 'leshy-bad'
$shortcut = "$([Environment]::GetFolderPath('Programs'))\leshy.lnk"
$skill = "$HOME\.claude\skills\leshy\SKILL.md"
$failed = 0
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Check($what, $test) {
    foreach ($try in 1..40) {
        if (& $test) { Write-Host "ok $what"; return }
        Start-Sleep -Milliseconds 250
    }
    Write-Host "not ok $what"
    $script:failed++
}
function Get-It($port) {
    $env:LESHY_FROM = "http://127.0.0.1:$port"
    $said = & powershell.exe -NoProfile -Command "try { Invoke-RestMethod `$env:LESHY_FROM/get.ps1 | Invoke-Expression } catch { `$_.Exception.Message; exit 1 }" 2>&1
    $script:worked = $LASTEXITCODE -eq 0
    $script:said = "$said"
    Write-Host $script:said
}
function Path-Now {
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment')
    [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    $key.Close()
}
function Listed { @(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' | Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -eq 'leshy' }) }
function Left {
    Get-Process *leshy* -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "still running: $($_.Name) $($_.Path)" }
    Get-ChildItem -Recurse $to -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "still there: $($_.FullName)" }
}
function Within-A-Minute($words, $name) {
    $it = Start-Process winget $words -PassThru -NoNewWindow
    $null = $it.Handle
    if ($it.WaitForExit(60000)) { $script:code = $it.ExitCode; return }
    $area = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $picture = New-Object System.Drawing.Bitmap $area.Width, $area.Height
    [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($area.Location, [System.Drawing.Point]::Empty, $area.Size)
    $picture.Save("$PSScriptRoot/../../target/window/$name.png")
    Get-Process | Where-Object MainWindowTitle | ForEach-Object { Write-Host "waiting beside: $($_.Name) '$($_.MainWindowTitle)'" }
    $it.Kill($true)
    $script:code = -1
}
function Gone { -not (Test-Path "$to\leshy.exe") -and -not (Test-Path $shortcut) -and @(Listed).Count -eq 0 -and -not (Get-Process leshy -ErrorAction SilentlyContinue) }
Get-Process leshy -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 1
Remove-Item -Recurse -Force $to, $bad -ErrorAction SilentlyContinue
Remove-Item $shortcut -ErrorAction SilentlyContinue
$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
$key.SetValue('Path', '%USERPROFILE%\bin;C:\My Tools', 'ExpandString')
$key.Close()
New-Item -ItemType Directory -Force $bad, "$HOME\.claude" | Out-Null
Copy-Item "$from/*" $bad -Recurse
Add-Content "$bad/leshy-setup-x86_64.exe" 'x'
$sites = @(
    (Start-Process python "-m http.server 8123 --bind 127.0.0.1 --directory `"$from`"" -PassThru -WindowStyle Hidden),
    (Start-Process python "-m http.server 8124 --bind 127.0.0.1 --directory `"$bad`"" -PassThru -WindowStyle Hidden)
)
try {
    Start-Sleep 3
    Get-It 8124
    Check 'a changed download is refused' { -not $worked -and $said -match 'checksum' -and -not (Test-Path "$to\leshy.exe") }
    Get-It 8123
    Check 'the download installs' { $worked -and (& "$to\leshy.exe" --version) -match '^leshy \d' }
    Check 'it is in the Start menu' { Test-Path $shortcut }
    Check 'it is on the PATH, after what was there' { (Path-Now) -eq "%USERPROFILE%\bin;C:\My Tools;$to" }
    Check 'Claude is told how to use it' { Test-Path $skill }
    Check 'Windows lists it as installed' { @(Listed).Count -eq 1 }
    Start-Process $shortcut
    Start-Sleep 4
    $first = @(Get-Process leshy | ForEach-Object Id)
    $runtime = @(Get-Process leshy | Select-Object -First 1 | ForEach-Object Modules | Where-Object ModuleName -eq 'VCRUNTIME140.dll')
    Check 'it uses the runtime it came with' { $runtime.Count -eq 1 -and $runtime[0].FileName -eq "$to\vcruntime140.dll" }
    Get-It 8123
    Check 'it installs again while it runs' { $worked -and (& "$to\leshy.exe" --version) -match '^leshy \d' }
    Check 'and what was running still is' { $first.Count -ge 2 -and @(Get-Process -Id $first -ErrorAction SilentlyContinue).Count -eq $first.Count }
    Check 'it is on the PATH once' { (Path-Now) -eq "%USERPROFILE%\bin;C:\My Tools;$to" }
    Check 'nothing is left in the temporary folder' { -not (Get-ChildItem $env:TEMP -Filter 'leshy-*-*-*-*-*') }
    Start-Process "$to\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait
    Check 'it uninstalls while it runs' { Gone }
    Left
    Check 'and leaves nothing of its own' { -not (Test-Path $to) -and -not (Test-Path $skill) }
    Check 'and the PATH as it was' { (Path-Now) -eq '%USERPROFILE%\bin;C:\My Tools' }

    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Install-Module Microsoft.WinGet.Client -Force -Scope CurrentUser
        Repair-WinGetPackageManager
        $env:PATH += ";$env:LOCALAPPDATA\Microsoft\WindowsApps"
    }
    winget --version
    winget validate --manifest "$from\winget" --disable-interactivity
    $code = $LASTEXITCODE
    Check 'winget accepts its files' { $script:code -eq 0 }
    $near = "$bad\near"
    New-Item -ItemType Directory $near | Out-Null
    foreach ($file in Get-ChildItem "$from\winget") {
        [IO.File]::WriteAllText("$near\$($file.Name)", ([IO.File]::ReadAllText($file.FullName) -replace 'https://github.com/\S+/releases/download/v[^/]+', 'http://127.0.0.1:8123'))
    }
    winget settings --enable LocalManifestFiles
    Within-A-Minute "install --manifest `"$near`" --silent --accept-package-agreements --accept-source-agreements --disable-interactivity" 'winget'
    if ($code -eq -1) {
        Get-Process leshy-setup*, *leshy*mikeg*, consent -ErrorAction SilentlyContinue | Stop-Process -Force
        $env:SEE_MASK_NOZONECHECKS = '1'
        Within-A-Minute "install --manifest `"$near`" --silent --accept-package-agreements --accept-source-agreements --disable-interactivity" 'winget-again'
    }
    Check 'winget installs it' { $script:code -eq 0 -and (Test-Path "$to\leshy.exe") -and (Test-Path $shortcut) }
    Start-Process $shortcut
    Start-Sleep 3
    Within-A-Minute "uninstall --manifest `"$near`" --silent --accept-source-agreements --disable-interactivity" 'winget-uninstall'
    Left
    Check 'and uninstalls it' { $script:code -eq 0 -and (Gone) }
} finally {
    Get-Process leshy -ErrorAction SilentlyContinue | Stop-Process -Force
    $sites | Stop-Process
}
exit $failed
