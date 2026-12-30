& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $from = if ($env:LESHY_FROM) { $env:LESHY_FROM } else { 'https://github.com/mikegsaunders/leshy/releases/latest/download' }
    $name = 'leshy-windows-x86_64.zip'
    if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'leshy: this download is for 64-bit Intel and AMD processors, in 64-bit PowerShell' }
    $check = Add-Type -PassThru -Name Processor -Namespace LeshySetup -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint feature);'
    if (-not $check::IsProcessorFeaturePresent(40)) { throw 'leshy: this processor is too old for this download, as it has no AVX2' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $work = Join-Path ([IO.Path]::GetTempPath()) "leshy-$([Guid]::NewGuid())"
    New-Item -ItemType Directory $work | Out-Null
    try {
        Invoke-WebRequest -UseBasicParsing "$from/$name" -OutFile "$work\$name"
        Invoke-WebRequest -UseBasicParsing "$from/$name.sha256" -OutFile "$work\sum"
        $wanted = ((Get-Content -Raw "$work\sum") -split '\s+')[0]
        if ((Get-FileHash -Algorithm SHA256 "$work\$name").Hash -ne $wanted) { throw 'leshy: the download does not match its checksum, so nothing was installed' }
        Expand-Archive "$work\$name" "$work\new"
        & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$work\new\leshy\install.ps1" -Built
        if ($LASTEXITCODE -ne 0) { throw 'leshy: it could not be installed' }
    } finally {
        Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
    }
}
