param([switch]$Built)
$ErrorActionPreference = 'Stop'
if (-not $Built) { & "$PSScriptRoot\build.ps1" }
$from = "$PSScriptRoot\target"
$to = "$env:LOCALAPPDATA\Programs\leshy"
New-Item -ItemType Directory -Force $to | Out-Null
Get-ChildItem $to -Filter 'old-*' | Remove-Item -ErrorAction SilentlyContinue
foreach ($name in 'vcruntime140.dll', 'leshy.exe', 'leshy-start.exe') {
    if ($name -like '*.dll' -and -not (Test-Path "$from\$name")) { continue }
    Copy-Item "$from\$name" "$to\new-$name" -Force
    if (Test-Path "$to\$name") { Rename-Item "$to\$name" "old-$([DateTime]::Now.Ticks)-$name" }
    Rename-Item "$to\new-$name" $name
}
Add-Type -Path "$PSScriptRoot\windows\dress.cs"
[Dress]::Shortcut("$([Environment]::GetFolderPath('Programs'))\leshy.lnk", "$to\leshy-start.exe", "$to\leshy.exe", 'leshy')
$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
$path = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
if (($path -split ';') -notcontains $to) {
    $key.SetValue('Path', (@($path.TrimEnd(';'), $to) | Where-Object { $_ }) -join ';', 'ExpandString')
    [Environment]::SetEnvironmentVariable('LESHY_INSTALLING', $null, 'User')
    Write-Host 'added leshy to your PATH, for terminals opened from now on'
}
$key.Close()
if (Test-Path "$HOME\.claude") {
    New-Item -ItemType Directory -Force "$HOME\.claude\skills\leshy" | Out-Null
    Copy-Item "$PSScriptRoot\skills\leshy\SKILL.md" "$HOME\.claude\skills\leshy\SKILL.md" -Force
    Write-Host 'told Claude Code how to use it, in ~\.claude\skills\leshy'
}
Write-Host "installed $to\leshy.exe, and leshy in the Start menu"
