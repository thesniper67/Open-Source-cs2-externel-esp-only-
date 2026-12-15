[CmdletBinding()]
param(
    [string]$Ref = 'main',
    [string]$DumpDirectory
)
$ErrorActionPreference = 'Stop'

function Read-JsonFile([string]$Path) {
    $file = Get-Item -LiteralPath $Path
    if ($file.Length -gt 524288) { throw "JSON file exceeds 512 KiB: $Path" }
    return Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
}

function Require-Number($Value, [string]$Name, [long]$Minimum, [long]$Maximum) {
    if (($Value -isnot [int] -and $Value -isnot [long]) -or $Value -lt $Minimum -or $Value -gt $Maximum) {
        throw "Missing, non-integer, or out-of-range value: $Name"
    }
    return [long]$Value
}

if ($DumpDirectory) {
    $globalData = Read-JsonFile (Join-Path $DumpDirectory 'offsets.json')
    $schemaData = Read-JsonFile (Join-Path $DumpDirectory 'client_dll.json')
    $infoData = Read-JsonFile (Join-Path $DumpDirectory 'info.json')
    $commit = 'local-dump'
}
else {
    Add-Type -AssemblyName System.Net.Http
    $http = New-Object System.Net.Http.HttpClient
    $http.Timeout = [TimeSpan]::FromSeconds(20)
    $http.MaxResponseContentBufferSize = 524288
    $http.DefaultRequestHeaders.UserAgent.ParseAdd('Cs2External-OffsetUpdater/1.0')
    try {
        $encodedRef = [Uri]::EscapeDataString($Ref)
        $commitData = $http.GetStringAsync("https://api.github.com/repos/a2x/cs2-dumper/commits/$encodedRef").GetAwaiter().GetResult() | ConvertFrom-Json
        $commit = $commitData.sha
        if ($commit -notmatch '^[0-9a-f]{40}$') { throw 'GitHub did not return a valid commit hash.' }
        $base = "https://raw.githubusercontent.com/a2x/cs2-dumper/$commit/output"
        $globalData = $http.GetStringAsync("$base/offsets.json").GetAwaiter().GetResult() | ConvertFrom-Json
        $schemaData = $http.GetStringAsync("$base/client_dll.json").GetAwaiter().GetResult() | ConvertFrom-Json
        $infoData = $http.GetStringAsync("$base/info.json").GetAwaiter().GetResult() | ConvertFrom-Json
    }
    finally { $http.Dispose() }
}

$document = [ordered]@{
    source = [ordered]@{
        repository = 'https://github.com/a2x/cs2-dumper'
        commit = $commit
        build = Require-Number $infoData.build_number 'build_number' 1 1000000000
        dumpedAt = $infoData.timestamp
    }
    client = [ordered]@{}
    engine = [ordered]@{ dwBuildNumber = Require-Number $globalData.'engine2.dll'.dwBuildNumber 'dwBuildNumber' 1 1073741823 }
    fields = [ordered]@{}
}
foreach ($name in @('dwEntityList', 'dwLocalPlayerController', 'dwLocalPlayerPawn', 'dwViewMatrix')) {
    $document.client[$name] = Require-Number $globalData.'client.dll'.$name $name 1 1073741823
}
$fieldClasses = [ordered]@{
    m_hPlayerPawn = 'CCSPlayerController'
    m_iszPlayerName = 'CBasePlayerController'
    m_iHealth = 'C_BaseEntity'
    m_lifeState = 'C_BaseEntity'
    m_iTeamNum = 'C_BaseEntity'
    m_pGameSceneNode = 'C_BaseEntity'
    m_vecAbsOrigin = 'CGameSceneNode'
    m_bDormant = 'CGameSceneNode'
    m_vecViewOffset = 'C_BaseModelEntity'
}
foreach ($name in $fieldClasses.Keys) {
    $className = $fieldClasses[$name]
    $document.fields[$name] = Require-Number $schemaData.'client.dll'.classes.$className.fields.$name $name 1 65536
}
$json = $document | ConvertTo-Json -Depth 6

function Write-Atomic([string]$Path, [string]$Content) {
    $temporaryPath = $Path + '.new'
    [IO.File]::WriteAllText($temporaryPath, $Content + [Environment]::NewLine, (New-Object Text.UTF8Encoding($false)))
    if (Test-Path -LiteralPath $Path) {
        [IO.File]::Replace($temporaryPath, $Path, (Join-Path (Split-Path -Parent $Path) 'offsets.previous.json'))
    }
    else { [IO.File]::Move($temporaryPath, $Path) }
}
Write-Atomic (Join-Path $PSScriptRoot 'offsets.json') $json
$binaryDirectory = Join-Path $PSScriptRoot 'bin'
if (Test-Path -LiteralPath $binaryDirectory -PathType Container) { Write-Atomic (Join-Path $binaryDirectory 'offsets.json') $json }
Write-Host "Updated offsets for build $($document.source.build) from $commit. Restart Cs2External.exe."
