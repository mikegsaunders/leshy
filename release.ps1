$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $version = [regex]::Match((Get-Content -Raw package.blood), '(?m)^    version: "(.*)"').Groups[1].Value
    if ((& target/leshy.exe --version) -ne "leshy $version") { throw 'leshy --version and package.blood disagree' }
    if (-not (Test-Path target/vcruntime140.dll)) { throw 'the C runtime that goes with it was not found' }
    $maker = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
    if (-not (Test-Path $maker)) { throw 'Inno Setup 6 is needed, from https://jrsoftware.org' }
    $out = "$PWD\target\release"
    $from = "$PWD\target\setup"
    Remove-Item -Recurse -Force $out, $from -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force "$out\winget", "$from\licences" | Out-Null
    Copy-Item target/leshy.exe, target/leshy-start.exe, target/vcruntime140.dll, windows/leshy.ico, skills/leshy/SKILL.md $from
    Copy-Item LICENSE "$from\licences\leshy-LICENSE"
    $blood = Split-Path (Split-Path (Get-Command blood).Source)
    foreach ($name in 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'UNICODE-LICENSE.txt') {
        $file = Get-ChildItem $blood -Recurse -Filter $name | Select-Object -First 1
        if (-not $file) { throw "$name was not found with Blood" }
        Copy-Item $file.FullName "$from\licences\blood-$name"
    }
    & $maker /Qp "/DVersion=$version" "/DFrom=$from" "/DOut=$out" windows\setup.iss
    if ($LASTEXITCODE -ne 0) { throw 'the installer did not build' }
    $sum = (Get-FileHash "$out\leshy-setup-x86_64.exe").Hash
    [IO.File]::WriteAllText("$out\leshy-setup-x86_64.exe.sha256", "$($sum.ToLower())  leshy-setup-x86_64.exe`n")
    $place = "https://github.com/mikegsaunders/leshy/releases/download/v$version"
    foreach ($file in Get-ChildItem windows/winget) {
        $text = [IO.File]::ReadAllText($file.FullName).Replace('{version}', $version).Replace('{from}', $place).Replace('{sum}', $sum)
        [IO.File]::WriteAllText("$out\winget\$($file.Name)", $text)
    }
    Copy-Item get.ps1 $out
    Write-Host "made leshy $version for Windows in $out"
} finally { Pop-Location }
