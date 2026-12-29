$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    New-Item -ItemType Directory -Force target | Out-Null
    & blood build @args leshy.main -o target/leshy.exe
    if ($LASTEXITCODE -ne 0) { throw 'leshy did not build' }
    Add-Type -Path windows/dress.cs
    [Dress]::WithIcon("$PSScriptRoot\target\leshy.exe", "$PSScriptRoot\windows\leshy.ico")
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /win32icon:windows\leshy.ico /out:target\leshy-start.exe windows\start.cs
    if ($LASTEXITCODE -ne 0) { throw 'the Start menu version did not build' }
} finally { Pop-Location }
