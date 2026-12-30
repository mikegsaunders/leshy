$ErrorActionPreference = 'Stop'
$from = Resolve-Path "$PSScriptRoot/../../target/release"
$to = "$env:LOCALAPPDATA\Programs\leshy"
$bad = Join-Path $env:TEMP 'leshy-bad'
$failed = 0
function Check($what, $worked) {
    if ($worked) { Write-Host "ok $what" } else { Write-Host "not ok $what"; $script:failed++ }
}
function Get-It($port) {
    $env:LESHY_FROM = "http://127.0.0.1:$port"
    $said = & powershell.exe -NoProfile -Command "try { Invoke-RestMethod `$env:LESHY_FROM/get.ps1 | Invoke-Expression } catch { `$_.Exception.Message; exit 1 }" 2>&1
    Write-Host ($said | Out-String)
    [pscustomobject]@{ Worked = $LASTEXITCODE -eq 0; Said = "$said" }
}
Remove-Item -Recurse -Force $to, $bad -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $bad | Out-Null
Copy-Item "$from/*" $bad
Add-Content "$bad/leshy-windows-x86_64.zip" 'x'
$sites = @(
    (Start-Process python "-m http.server 8123 --bind 127.0.0.1 --directory `"$from`"" -PassThru -WindowStyle Hidden),
    (Start-Process python "-m http.server 8124 --bind 127.0.0.1 --directory `"$bad`"" -PassThru -WindowStyle Hidden)
)
try {
    Start-Sleep 3
    $said = Get-It 8124
    Check 'a changed download is refused' (-not $said.Worked -and $said.Said -match 'checksum' -and -not (Test-Path "$to\leshy.exe"))
    $said = Get-It 8123
    Check 'the download installs' ($said.Worked -and (& "$to\leshy.exe" --version) -match '^leshy \d')
    Start-Process "$to\leshy.exe"
    Start-Sleep 4
    $runtime = @(Get-Process leshy | Select-Object -First 1 | ForEach-Object Modules | Where-Object ModuleName -eq 'VCRUNTIME140.dll')
    Check 'it uses the runtime it came with' ($runtime.Count -eq 1 -and $runtime[0].FileName -eq "$to\vcruntime140.dll")
    $said = Get-It 8123
    Check 'it installs again while it runs' $said.Worked
    Check 'nothing is left in the temporary folder' (-not (Get-ChildItem $env:TEMP -Filter 'leshy-*-*-*-*-*'))
} finally {
    Get-Process leshy -ErrorAction SilentlyContinue | Stop-Process -Force
    $sites | Stop-Process
}
exit $failed
