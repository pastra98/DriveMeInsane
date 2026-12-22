param(
    [string]$GodotExe = "",
    [switch]$WebOnly,
    [switch]$SkipZip
)

$ErrorActionPreference = "Stop"

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$ProjectPath = Join-Path $RepoRoot "src"
$OutRoot = Join-Path (Split-Path $RepoRoot -Parent) "dmi_binaries"
$WebOutDir = Join-Path $OutRoot "web"
$WinOutDir = Join-Path $OutRoot "win"

# Locate Godot console executable
if ([string]::IsNullOrWhiteSpace($GodotExe)) {
    $LocalConsole = Join-Path (Split-Path $RepoRoot -Parent) "latest_binary\Godot_v4.8-stable_win64_console.exe"
    if (Test-Path $LocalConsole) {
        $GodotExe = $LocalConsole
    } else {
        $Cmd = Get-Command "godot" -ErrorAction SilentlyContinue
        if ($null -ne $Cmd) {
            $GodotExe = $Cmd.Source
        }
    }
}

if ([string]::IsNullOrWhiteSpace($GodotExe) -or -not (Test-Path $GodotExe)) {
    Write-Error "Could not find Godot executable. Pass -GodotExe <path> or place Godot_v4.8-stable_win64_console.exe in ..\latest_binary\."
    exit 1
}

# Detect Godot version and matching export templates folder
$VersionRaw = (& $GodotExe --version 2>&1 | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($VersionRaw)) {
    Write-Error "Failed to query Godot version from: $GodotExe"
    exit 1
}

# Godot --version prints e.g. "4.8.stable.official.xxxxxxxxx"; template folders use "4.8.stable"
$VersionParts = $VersionRaw.Split(".")
if ($VersionParts.Length -ge 3) {
    $TemplateFolderName = "{0}.{1}.{2}" -f $VersionParts[0], $VersionParts[1], $VersionParts[2]
} else {
    $TemplateFolderName = $VersionRaw
}

$TemplatesRoot = Join-Path $env:APPDATA "Godot\export_templates"
$TemplateDir = Join-Path $TemplatesRoot $TemplateFolderName

if (-not (Test-Path $TemplateDir) -or (Get-ChildItem $TemplateDir -ErrorAction SilentlyContinue | Measure-Object).Count -eq 0) {
    Write-Host ""
    Write-Host "ERROR: Godot export templates not found for $TemplateFolderName" -ForegroundColor Red
    Write-Host "Expected directory: $TemplateDir"
    Write-Host ""
    Write-Host "To install them:"
    Write-Host "  1. Open this project in Godot ($VersionRaw)."
    Write-Host "  2. Click Editor -> Manage Export Templates..."
    Write-Host "  3. Click 'Download and Install', then wait for it to finish."
    Write-Host "  4. Re-run .\helper_scripts\export_itch.ps1"
    Write-Host ""
    exit 1
}

Write-Host "Using Godot: $GodotExe ($VersionRaw)"
Write-Host "Using templates: $TemplateDir"

# Prepare clean Web output directory
if (Test-Path $WebOutDir) {
    Remove-Item -Path (Join-Path $WebOutDir "*") -Recurse -Force
} else {
    New-Item -ItemType Directory -Path $WebOutDir -Force | Out-Null
}

Write-Host "Exporting Web release build..."
$WebHtmlPath = Join-Path $WebOutDir "index.html"
& $GodotExe --headless --path $ProjectPath --export-release "Web" $WebHtmlPath
if ($LASTEXITCODE -ne 0) {
    Write-Error "Web export failed with exit code $LASTEXITCODE."
    exit $LASTEXITCODE
}

if (-not (Test-Path $WebHtmlPath) -or -not (Test-Path (Join-Path $WebOutDir "index.pck"))) {
    Write-Error "Web export finished but index.html or index.pck is missing in $WebOutDir."
    exit 1
}

if (-not $SkipZip) {
    $WebZipPath = Join-Path $OutRoot "DriveMeInsane-web.zip"
    if (Test-Path $WebZipPath) { Remove-Item $WebZipPath -Force }
    Compress-Archive -Path (Join-Path $WebOutDir "*") -DestinationPath $WebZipPath -Force
    Write-Host "Created Web archive: $WebZipPath" -ForegroundColor Green
}

if (-not $WebOnly) {
    if (Test-Path $WinOutDir) {
        Remove-Item -Path (Join-Path $WinOutDir "*") -Recurse -Force
    } else {
        New-Item -ItemType Directory -Path $WinOutDir -Force | Out-Null
    }

    Write-Host "Exporting Windows Desktop release build..."
    $WinExePath = Join-Path $WinOutDir "DriveMeInsane.exe"
    & $GodotExe --headless --path $ProjectPath --export-release "Windows Desktop" $WinExePath
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Windows Desktop export failed with exit code $LASTEXITCODE."
        exit $LASTEXITCODE
    }

    if (-not (Test-Path $WinExePath)) {
        Write-Error "Windows export finished but DriveMeInsane.exe is missing in $WinOutDir."
        exit 1
    }

    if (-not $SkipZip) {
        $WinZipPath = Join-Path $OutRoot "DriveMeInsane-win.zip"
        if (Test-Path $WinZipPath) { Remove-Item $WinZipPath -Force }
        Compress-Archive -Path (Join-Path $WinOutDir "*") -DestinationPath $WinZipPath -Force
        Write-Host "Created Windows archive: $WinZipPath" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host "Export complete! Output directory: $OutRoot" -ForegroundColor Cyan
