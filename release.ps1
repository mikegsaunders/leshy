$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $version = [regex]::Match((Get-Content -Raw package.blood), '(?m)^    version: "(.*)"').Groups[1].Value
    if ((& target/leshy.exe --version) -ne "leshy $version") { throw 'leshy --version and package.blood disagree' }
    if (-not (Test-Path target/vcruntime140.dll)) { throw 'the C runtime that goes with it was not found' }
    $out = 'target/release'
    Remove-Item -Recurse -Force $out -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force "$out/leshy/target", "$out/leshy/windows", "$out/leshy/skills/leshy", "$out/leshy/licences" | Out-Null
    Copy-Item target/leshy.exe, target/leshy-start.exe, target/vcruntime140.dll "$out/leshy/target"
    Copy-Item windows/dress.cs, windows/leshy.ico "$out/leshy/windows"
    Copy-Item skills/leshy/SKILL.md "$out/leshy/skills/leshy"
    Copy-Item install.ps1, README.md, LICENSE "$out/leshy"
    $blood = Split-Path (Split-Path (Get-Command blood).Source)
    foreach ($name in 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'UNICODE-LICENSE.txt') {
        $file = Get-ChildItem $blood -Recurse -Filter $name | Select-Object -First 1
        if (-not $file) { throw "$name was not found with Blood" }
        Copy-Item $file.FullName "$out/leshy/licences/blood-$name"
    }
    $zip = "$out/leshy-windows-x86_64.zip"
    Compress-Archive "$out/leshy" $zip
    [IO.File]::WriteAllText("$PWD/$zip.sha256", "$((Get-FileHash $zip).Hash.ToLower())  leshy-windows-x86_64.zip`n")
    Copy-Item get.ps1 $out
    Remove-Item -Recurse -Force "$out/leshy"
    Write-Host "made leshy $version for Windows in $out"
} finally { Pop-Location }
