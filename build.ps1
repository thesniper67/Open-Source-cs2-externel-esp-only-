[CmdletBinding()]
param([switch]$SkipTests)
$ErrorActionPreference = 'Stop'
$compilerPath = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $compilerPath)) { throw 'The 64-bit .NET Framework C# compiler is missing.' }
$outputPath = Join-Path $PSScriptRoot 'bin'
New-Item -ItemType Directory -Path $outputPath -Force | Out-Null
$commonArguments = @('/nologo', '/langversion:5', '/platform:x64', '/optimize+', '/warn:4', '/warnaserror+', '/checked+', '/r:System.dll', '/r:System.Core.dll', '/r:System.Drawing.dll', '/r:System.Windows.Forms.dll', '/r:System.Web.Extensions.dll')
$sources = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'src') -Filter '*.cs' | ForEach-Object FullName)
& $compilerPath @commonArguments '/target:winexe' "/win32manifest:$(Join-Path $PSScriptRoot 'app.manifest')" "/out:$(Join-Path $outputPath 'Cs2External.exe')" @sources
if ($LASTEXITCODE -ne 0) { throw "Application compilation failed ($LASTEXITCODE)." }
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'offsets.json') -Destination (Join-Path $outputPath 'offsets.json') -Force
if (-not $SkipTests) {
    & $compilerPath @commonArguments '/target:exe' '/main:Cs2External.Tests' "/out:$(Join-Path $outputPath 'Tests.exe')" @sources (Join-Path $PSScriptRoot 'tests\Tests.cs')
    if ($LASTEXITCODE -ne 0) { throw "Test compilation failed ($LASTEXITCODE)." }
    & (Join-Path $outputPath 'Tests.exe') (Join-Path $outputPath 'offsets.json')
    if ($LASTEXITCODE -ne 0) { throw "Tests failed ($LASTEXITCODE)." }
}
Write-Host "Built $(Join-Path $outputPath 'Cs2External.exe')"
