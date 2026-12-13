# set-client.ps1 - choose the client (server + API key) of this Windows admin app and build it.
#
# The server and the key are written to config\env.json (git-ignored, never committed)
# as API_BASE_URL and API_KEY, the same two names in the Android app and the
# Windows app. Nothing in the code has to be opened or changed.
#
# Usage (PowerShell, from this project's folder):
#   .\set-client.ps1 -Client wiffak -Server https://wiffak.softel.dz/api -ApiKey XXXX
#        saves the client in clients\wiffak.json, writes config\env.json, then builds
#   .\set-client.ps1 -Client wiffak
#        next time: reuses the saved server and key of wiffak, then builds
#   .\set-client.ps1 -Server https://wiffak.softel.dz/api -ApiKey XXXX
#        same without saving a client name
#   .\set-client.ps1 -Client wiffak -NoBuild     only switch the config, no build
#   .\set-client.ps1                             show the current config and the saved clients
#
# The build is the Windows release folder:
#   build\windows\x64\runner\Release.
# With -Client, a copy is also kept in build\clients\<client>\ so the builds of several
# clients do not overwrite each other.
param(
    [string]$Client,
    [string]$Server,
    [string]$ApiKey,
    [switch]$NoBuild,
    [switch]$SkipCheck
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$EnvFile    = 'config\env.json'
$ClientsDir = 'clients'
$Utf8NoBom  = New-Object System.Text.UTF8Encoding($false)   # flutter reads the JSON; no BOM

function Read-Config([string]$path) {
    if (-not (Test-Path $path)) { return $null }
    return Get-Content $path -Raw | ConvertFrom-Json
}

function Write-Config([string]$path, [string]$server, [string]$key) {
    $dir = Split-Path $path -Parent
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $json = [ordered]@{ API_BASE_URL = $server; API_KEY = $key } | ConvertTo-Json
    [System.IO.File]::WriteAllText((Join-Path (Get-Location) $path), $json + "`n", $Utf8NoBom)
}

function Hide-Key([string]$key) {
    if ($key.Length -le 8) { return '****' }
    return $key.Substring(0, 4) + '...' + $key.Substring($key.Length - 4)
}

# --- No argument: show what is configured -----------------------------------
if (-not $Client -and -not $Server -and -not $ApiKey) {
    $cur = Read-Config $EnvFile
    if ($cur) {
        Write-Host "Current ${EnvFile}:"
        Write-Host "  API_BASE_URL = $($cur.API_BASE_URL)"
        Write-Host "  API_KEY      = $(Hide-Key "$($cur.API_KEY)")"
    } else {
        Write-Host "$EnvFile does not exist yet."
    }
    if (Test-Path $ClientsDir) {
        Write-Host "`nSaved clients:"
        Get-ChildItem $ClientsDir -Filter '*.json' | ForEach-Object {
            $c = Read-Config $_.FullName
            Write-Host ("  {0,-15} {1}" -f $_.BaseName, $c.API_BASE_URL)
        }
    }
    Write-Host "`nExample: .\set-client.ps1 -Client wiffak -Server https://wiffak.softel.dz/api -ApiKey XXXX"
    exit 0
}

if ($Client -and $Client -notmatch '^[A-Za-z0-9_-]+$') {
    Write-Error "Client name '$Client': use only letters, digits, - and _."
}
$clientFile = if ($Client) { Join-Path $ClientsDir "$Client.json" } else { $null }

# --- Server and key: from the arguments, else from the saved client --------
if (-not $Server -or -not $ApiKey) {
    $saved = if ($clientFile) { Read-Config $clientFile } else { $null }
    if (-not $saved -and $Client) {
        Write-Error "Client '$Client' is not saved yet. Give it once with -Server and -ApiKey."
    }
    if (-not $saved) { Write-Error 'Give both -Server and -ApiKey (or -Client <name> of a saved client).' }
    if (-not $Server) { $Server = "$($saved.API_BASE_URL)" }
    if (-not $ApiKey) { $ApiKey = "$($saved.API_KEY)" }
}

$Server = $Server.Trim().TrimEnd('/')
$ApiKey = $ApiKey.Trim()
if ($Server -notmatch '^https?://[^/\s]+') {
    Write-Error "Server '$Server' must start with https:// (or http:// for a local server)."
}
if ($Server -notmatch '/api$') {
    $Server = "$Server/api"
    Write-Host "Server has no /api at the end: using $Server"
}
if (-not $ApiKey -or $ApiKey -match '^(your-api-key-here|PASTE_THE_SAME_KEY_FROM_LARAVEL_ENV_HERE)$') {
    Write-Error 'ApiKey is empty: use the APP_API_KEY of this client''s Laravel .env.'
}

# --- Check the server accepts this key (GET /test needs the API key) --------
if (-not $SkipCheck) {
    try {
        $r = Invoke-WebRequest -Uri "$Server/test?check=$(Get-Random)" -Headers @{ 'X-API-KEY' = $ApiKey; 'Accept' = 'application/json' } -UseBasicParsing -TimeoutSec 20
        Write-Host "Server check OK ($($r.StatusCode)): $Server accepts this API key."
    } catch {
        $code = $null
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        if ($code -eq 401 -or $code -eq 403) {
            Write-Error "The server $Server refused this API key (HTTP $code). Check APP_API_KEY in that client's .env. (Use -SkipCheck to build anyway.)"
        }
        Write-Warning "Could not check $Server ($($_.Exception.Message)). Continuing; the app will use it anyway."
    }
}

# --- Save ------------------------------------------------------------------
Write-Config $EnvFile $Server $ApiKey
Write-Host "$EnvFile -> API_BASE_URL = $Server, API_KEY = $(Hide-Key $ApiKey)"
if ($clientFile) {
    Write-Config $clientFile $Server $ApiKey
    Write-Host "Saved as client '$Client' ($clientFile, git-ignored)."
}

if ($NoBuild) { exit 0 }

# --- Build -----------------------------------------------------------------
flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
flutter build windows --release "--dart-define-from-file=$EnvFile"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$rel = 'build\windows\x64\runner\Release'
Write-Host "App folder: $((Resolve-Path $rel).Path)  (keep the whole folder: .exe, .dll files and data\)"
if ($Client) {
    $outDir = Join-Path 'build\clients' $Client
    if (Test-Path $outDir) { Remove-Item $outDir -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
    Copy-Item "$rel\*" $outDir -Recurse -Force
    Write-Host "Copy for ${Client}: $((Resolve-Path $outDir).Path)"
}

