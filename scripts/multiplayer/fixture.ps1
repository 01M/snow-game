# Copy test drivers through Rojo only for the duration of a Studio test.
param(
    [Parameter(Mandatory)][ValidateSet("house", "lobby")][string]$Place,
    [Parameter(Mandatory)][ValidateSet("Install", "Remove")][string]$Action
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$files = foreach ($kind in "server", "client") {
    $file = "CrewCheck.$kind.luau"
    $source = Join-Path $PSScriptRoot $file
    $target = Join-Path $root "src/$Place/$kind/$file"
    if (Test-Path -LiteralPath $target) {
        if ($Action -eq "Install") { throw "Already present: $target" }
        if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash) {
            throw "Changed since install, leaving in place: $target"
        }
    }
    [pscustomobject]@{ Source = $source; Target = $target }
}
foreach ($item in $files) {
    if ($Action -eq "Install") {
        [IO.File]::Copy($item.Source, $item.Target, $false)
    } elseif (Test-Path -LiteralPath $item.Target -PathType Leaf) {
        Remove-Item -LiteralPath $item.Target
    }
}
Write-Output "$Action complete for $Place. Wait for Rojo to sync."
