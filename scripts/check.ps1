# Run the same read-only source checks locally and on GitHub Actions.
$ErrorActionPreference = "Stop"
Push-Location (Split-Path $PSScriptRoot)
try {
    Write-Host "StyLua"
    stylua --check src
    if ($LASTEXITCODE -ne 0) { throw "Formatting check failed. Run stylua src." }

    Write-Host "Selene"
    selene src
    if ($LASTEXITCODE -ne 0) { throw "Selene found errors or warnings." }

    Write-Host "Luau analysis for Lobby and House"
    & "$PSScriptRoot/analyze.ps1"
    if ($LASTEXITCODE -ne 0) { throw "Luau analysis failed." }

    $build = ".luau-lsp/build"
    New-Item -ItemType Directory -Force -Path $build | Out-Null
    foreach ($place in "lobby", "house") {
        Write-Host "Building $place"
        rojo build "$place.project.json" -o "$build/$place.rbxlx"
        if ($LASTEXITCODE -ne 0) { throw "Rojo failed to build $place." }
    }
} finally {
    Pop-Location
}
