# Linux x86-64 runner only. Fetch release assets directly, without API lookups.
param([Parameter(Mandatory)][string] $Destination)

$ErrorActionPreference = "Stop"
$manifest = Get-Content -LiteralPath "$PSScriptRoot/../rokit.toml"
New-Item -ItemType Directory -Path $Destination -Force | Out-Null

function Install-ReleaseTool($Name, $Repository, $TagPrefix, $Archive, $Checksum) {
    $pattern = '^\s*' + [regex]::Escape($Name) + '\s*=\s*"' + [regex]::Escape($Repository) + '@([0-9.]+)"\s*$'
    $pin = @($manifest | Select-String -Pattern $pattern)
    if ($pin.Count -ne 1) { throw "Expected a single $Repository version in rokit.toml" }
    $version = $pin[0].Matches[0].Groups[1].Value
    $file = $Archive -f $version
    $url = "https://github.com/$Repository/releases/download/$TagPrefix$version/$file"
    $zip = Join-Path $Destination $file
    Write-Host "Installing $Name $version"
    Invoke-WebRequest -Uri $url -OutFile $zip -TimeoutSec 90 -MaximumRetryCount 2
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $Checksum) {
        throw "Checksum mismatch for $file. Verify the matching release on GitHub."
    }

    $bundle = [System.IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $binary = @($bundle.Entries | Where-Object { $_.Name -ceq $Name })
        if ($binary.Count -ne 1) { throw "Expected a single $Name binary in $file" }
        $target = Join-Path $Destination $Name
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($binary[0], $target, $true)
        if ($IsLinux) {
            chmod 755 $target
            if ($LASTEXITCODE -ne 0) { throw "Cannot set permissions for $Name" }
        }
    } finally {
        $bundle.Dispose()
    }
}

Install-ReleaseTool rojo rojo-rbx/rojo 'v' 'rojo-{0}-linux-x86_64.zip' '4d451aa970f3c5f2bd28382fab7998c4e4e15c2090ba5dbd59b807d6eeacd863'
Install-ReleaseTool stylua JohnnyMorganz/StyLua 'v' 'stylua-linux-x86_64.zip' '0614b17b21f02f8ac6f39723c5a2f1920c3421ecefa4e5a79e0e7a871d821849'
Install-ReleaseTool selene Kampfkarren/selene '' 'selene-{0}-linux.zip' '713a9c35758e51ca008a00f6fdc2bdfe36504a04212f06e63013fa5a6fe41168'
Install-ReleaseTool luau-lsp JohnnyMorganz/luau-lsp '' 'luau-lsp-linux-x86_64.zip' '8da6ed202c577bca5907ba40d43eb8f50c8807f427a866622c8831fdc11418c2'
