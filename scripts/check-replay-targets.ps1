#requires -Version 7.0
# Offline checks for the closed-test copy. This script never runs game code or contacts Roblox.
param(
    [Parameter(Mandatory)][long]$GameId,
    [Parameter(Mandatory)][long]$LobbyPlaceId,
    [Parameter(Mandatory)][long]$HousePlaceId
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$production = @(10769386775, 91608833946402, 77433112786408)
$expected = @($GameId, $LobbyPlaceId, $HousePlaceId)
foreach ($id in $expected) {
    if ($id -lt 1 -or $id -gt 9007199254740991 -or $id -in $production) {
        throw 'Supply positive, exact test IDs outside the production experience and both production places.'
    }
}
if (($expected | Sort-Object -Unique).Count -ne 3) { throw 'Supply three distinct test IDs.' }

function Test-ReplayProject([string]$place, [long]$id) {
    $file = "$place.project.json"
    $project = Get-Content -Raw -LiteralPath (Join-Path $root $file) | ConvertFrom-Json -AsHashtable
    $ids = $project.servePlaceIds
    if ($project.name -cne "snow-$place" -or $ids -isnot [array] -or $ids.Count -ne 1 -or
        $ids[0] -isnot [long] -or $ids[0] -ne $id) {
        throw "$file must serve only the expected $place place ($id)."
    }
    if ($project.tree.ServerScriptService.'$path' -cne "src/$place/server" -or
        $project.tree.ReplicatedStorage.'$path' -cne "src/$place/replicated" -or
        $project.tree.ReplicatedFirst.Shared.'$path' -cne 'src/shared/first') {
        throw "Unexpected Rojo source roots in $file."
    }
}

# Deliberately narrow checks for this revision. Review a changed routing pattern before proceeding.
function Test-ReplayLines([string]$file, [string[]]$statements) {
    $lines = Get-Content -LiteralPath (Join-Path $root $file) | ForEach-Object { ($_ -replace '--.*$', '').Trim() }
    foreach ($statement in $statements) {
        if (@($lines -ceq $statement).Count -ne 1) { throw "Expected one '$statement' in $file." }
    }
}

Test-ReplayProject 'lobby' $LobbyPlaceId
Test-ReplayProject 'house' $HousePlaceId
Test-ReplayLines 'src/lobby/replicated/Lobby/Maps.luau' @('Id = "House",', "PlaceId = $HousePlaceId,")
Test-ReplayLines 'src/shared/first/Arrival.client.luau' "local house = game.PlaceId == $HousePlaceId"
Test-ReplayLines 'src/lobby/server/LobbyServer.server.luau' 'TeleportService:TeleportAsync(map.PlaceId, group, options)'
Test-ReplayLines 'src/house/server/SnowGame/CrewReplay.luau' @(
    "if join.SourceGameId ~= game.GameId or join.SourcePlaceId ~= $LobbyPlaceId then"
    'if join.SourceGameId ~= game.GameId or join.SourcePlaceId ~= game.PlaceId then'
)
Test-ReplayLines 'src/house/server/SnowGame/MatchServer.server.luau' @(
    "local LOBBY_PLACE_ID = $LobbyPlaceId"
    'local lobbyTarget = { PlaceId = LOBBY_PLACE_ID }'
    'PlaceId = game.PlaceId,'
    'TeleportService:TeleportAsync(target.PlaceId, players, options)'
)

$forbidden = $production -join '|'
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root 'src') -File -Recurse) {
    if ($file.Name -like 'CrewCheck.*') { throw "Remove the Studio fixture $($file.Name)." }
    if ($file.Extension -in '.luau', '.lua', '.json') {
        $source = [IO.File]::ReadAllText($file.FullName).Replace('_', '')
        if ($source -match $forbidden) { throw "Production ID in $($file.FullName)." }
    }
}
Write-Output "PASS local route literals for Lobby $LobbyPlaceId and House $HousePlaceId."
Write-Output "Verify GameId $GameId on BOTH servers. Offline checks cannot prove place membership, builds, save isolation or travel."
