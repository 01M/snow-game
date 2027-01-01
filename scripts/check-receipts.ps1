# Run the actual shop callbacks in a local Luau VM, with no Roblox connection.
param([string]$Luau = "luau")
$ErrorActionPreference = "Stop"
$cli = (Get-Command -Name $Luau -CommandType Application -ErrorAction Stop).Source
$root = Split-Path -Parent $PSScriptRoot
$files = [ordered]@{
    SaveStore    = "src/shared/server/SaveStore.luau"
    SaveSchema   = "src/shared/server/SaveSchema.luau"
    Shop         = "src/shared/replicated/Shop/init.luau"
    ShopGui      = "src/shared/replicated/Shop/Gui.luau"
    ShopDelivery = "src/shared/server/ShopDelivery.luau"
    PlayerData   = "src/house/server/SnowGame/PlayerData.luau"
    House        = "src/house/server/SnowGame/ShopServer.server.luau"
    Lobby        = "src/lobby/server/ShopServer.server.luau"
}
# The sources are wrapped as functions, never rewritten. Each case supplies its own services.
$source = [Text.StringBuilder]::new()
[void]$source.AppendLine("local code = {}")
foreach ($entry in $files.GetEnumerator()) {
    [void]$source.AppendLine("code.$($entry.Key) = function(game, workspace, script, require, Enum, task, os, warn)")
    [void]$source.AppendLine([IO.File]::ReadAllText((Join-Path $root $entry.Value)))
    [void]$source.AppendLine("end")
}
# The Windows CLI also resolves require() via the absolute path. Bundle the fixtures with the modules.
[void]$source.AppendLine("local run = (function()")
[void]$source.AppendLine([IO.File]::ReadAllText((Join-Path $root "scripts/receipt-fixtures.luau")))
[void]$source.AppendLine("end)()")
[void]$source.AppendLine("run(code)")

$directory = Join-Path $root ".luau-lsp"
New-Item -ItemType Directory -Force -Path $directory | Out-Null
$case = Join-Path $directory ("receipt-fixture-" + [guid]::NewGuid().ToString("N") + ".luau")
try {
    [IO.File]::WriteAllText($case, $source.ToString(), [Text.UTF8Encoding]::new($false))
    # Keep non-ASCII parent directories out of the filename passed to the Windows Luau CLI.
    Push-Location -LiteralPath $root
    try {
        & $cli (Resolve-Path -LiteralPath $case -Relative)
        if ($LASTEXITCODE -ne 0) { throw "Receipt fixture failed ($LASTEXITCODE)" }
    } finally {
        Pop-Location
    }
} finally {
    if (Test-Path -LiteralPath $case -PathType Leaf) { Remove-Item -LiteralPath $case }
}
