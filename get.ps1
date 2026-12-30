& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $from = if ($env:LESHY_FROM) { $env:LESHY_FROM } else { 'https://github.com/mikegsaunders/leshy/releases/latest/download' }
    $name = 'leshy-setup-x86_64.exe'
    if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'leshy: this download is for 64-bit Intel and AMD processors, in 64-bit PowerShell' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $work = Join-Path ([IO.Path]::GetTempPath()) "leshy-$([Guid]::NewGuid())"
    New-Item -ItemType Directory $work | Out-Null
    try {
        Invoke-WebRequest -UseBasicParsing "$from/$name" -OutFile "$work\$name"
        Invoke-WebRequest -UseBasicParsing "$from/$name.sha256" -OutFile "$work\sum"
        $wanted = ((Get-Content -Raw "$work\sum") -split '\s+')[0]
        if ((Get-FileHash -Algorithm SHA256 "$work\$name").Hash -ne $wanted) { throw 'leshy: the download does not match its checksum, so nothing was installed' }
        $setup = Start-Process "$work\$name" '/SILENT /SP- /NORESTART' -PassThru -Wait
        if ($setup.ExitCode -ne 0) { throw 'leshy: it could not be installed' }
        Write-Host 'installed leshy: open it from the Start menu, or run leshy in a new terminal'
    } finally {
        Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
    }
}
