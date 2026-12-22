[CmdletBinding()]
param(
    [string]$Engine = 'C:\Program Files\Epic Games\UE_5.5',
    [string]$Blender = 'C:\Program Files\Blender Foundation\Blender 4.3\blender.exe',
    [Parameter(Mandatory=$true)][string]$Godot,
    [switch]$PreviewOnly,
    [switch]$PackageAndroid
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $root 'LevelMe.uproject'
$editor = Join-Path $Engine 'Engine\Binaries\Win64\UnrealEditor.exe'
$build = Join-Path $Engine 'Engine\Build\BatchFiles\Build.bat'
$uat = Join-Path $Engine 'Engine\Build\BatchFiles\RunUAT.bat'
function Invoke-StudyTool([string]$Program, [string[]]$Params) {
    & $Program @Params
    if ($LASTEXITCODE -ne 0) { throw "$Program failed ($LASTEXITCODE)" }
}
if ($PreviewOnly -and $PackageAndroid) { throw 'Choose preview or packaging.' }
if ($PackageAndroid) {
    foreach ($map in 'Sanctum','CrimsonEyes','NightPredator') {
        if (!(Test-Path "$root\Content\ST01\$map.umap")) { throw "Missing map $map" }
    }
    Invoke-StudyTool $uat @("BuildCookRun","-project=$project","-platform=Android",
        "-cookflavor=ASTC","-clientconfig=Development","-build","-cook","-stage",
        "-pak","-package","-archive","-archivedirectory=$root\Saved\Android")
    return
}
foreach ($exe in $Blender,$Godot) {
    if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Missing $exe" }
}
$toolArgs = @('-3', "$PSScriptRoot\setup.py", '--blender', $Blender, '--godot', $Godot, '--preview')
if (!$PreviewOnly) {
    if (!(Test-Path $editor)) { throw "Missing $editor" }
    if (Test-Path "$root\Content\ST01") { throw 'Use a clean checkout to generate maps.' }
    Invoke-StudyTool $build @('LevelMeEditor','Win64','Development',"-Project=$project",'-WaitMutex')
    $toolArgs += @('--editor', $editor)
}
Invoke-StudyTool 'py' $toolArgs
