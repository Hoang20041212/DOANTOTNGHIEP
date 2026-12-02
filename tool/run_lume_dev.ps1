param(
    [int]$ApiPort = 8002,
    [int]$WebPort = 7358,
    [int]$ReverbPort = 8080,
    [switch]$RebuildWeb,
    [switch]$SkipWebBuild,
    [switch]$DebugWeb
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$backendRoot = Join-Path $projectRoot 'backend'
$envPath = Join-Path $backendRoot '.env'
$phpPath = Join-Path $projectRoot '.tools\php84\php.exe'
$opcachePath = Join-Path $projectRoot '.tools\php84\ext\php_opcache.dll'
$flutterPath = (Get-Command flutter.bat -ErrorAction Stop).Source
$webBuildRoot = Join-Path $projectRoot 'build\web'
$webRouterPath = Join-Path $PSScriptRoot 'flutter_web_router.php'

if ($RebuildWeb -and $SkipWebBuild) {
    throw 'RebuildWeb and SkipWebBuild cannot be used together.'
}

if (-not (Test-Path -LiteralPath $envPath)) {
    throw "Missing backend environment file: $envPath"
}

function Read-EnvValue([string]$Name) {
    $line = Get-Content -LiteralPath $envPath |
        Where-Object { $_ -like "$Name=*" } |
        Select-Object -First 1
    if (-not $line) {
        throw "Missing $Name in backend/.env"
    }
    return $line.Substring($Name.Length + 1).Trim().Trim('"')
}

$reverbKey = Read-EnvValue 'REVERB_APP_KEY'
$apiLog = Join-Path $projectRoot '.backend.stdout.log'
$apiErrorLog = Join-Path $projectRoot '.backend.stderr.log'
$reverbLog = Join-Path $projectRoot '.reverb.stdout.log'
$reverbErrorLog = Join-Path $projectRoot '.reverb.stderr.log'
$queueLog = Join-Path $projectRoot '.queue.stdout.log'
$queueErrorLog = Join-Path $projectRoot '.queue.stderr.log'
$schedulerLog = Join-Path $projectRoot '.scheduler.stdout.log'
$schedulerErrorLog = Join-Path $projectRoot '.scheduler.stderr.log'
$webLog = Join-Path $projectRoot '.flutter-web.stdout.log'
$webErrorLog = Join-Path $projectRoot '.flutter-web.stderr.log'

$phpServerOptions = @(
    '-d', "zend_extension=$opcachePath",
    '-d', 'opcache.enable_cli=1',
    '-d', 'opcache.validate_timestamps=1',
    '-d', 'opcache.revalidate_freq=0',
    '-d', 'opcache.memory_consumption=128',
    '-d', 'opcache.max_accelerated_files=20000'
)

$api = Start-Process -FilePath $phpPath `
    -ArgumentList ($phpServerOptions + @('-S', "127.0.0.1:$ApiPort", '-t', 'public', 'public/index.php')) `
    -WorkingDirectory $backendRoot -WindowStyle Hidden `
    -RedirectStandardOutput $apiLog -RedirectStandardError $apiErrorLog -PassThru

$reverb = Start-Process -FilePath $phpPath `
    -ArgumentList 'artisan', 'reverb:start', '--host=127.0.0.1', "--port=$ReverbPort" `
    -WorkingDirectory $backendRoot -WindowStyle Hidden `
    -RedirectStandardOutput $reverbLog -RedirectStandardError $reverbErrorLog -PassThru

$queue = Start-Process -FilePath $phpPath `
    -ArgumentList 'artisan', 'queue:work', '--tries=3', '--timeout=30' `
    -WorkingDirectory $backendRoot -WindowStyle Hidden `
    -RedirectStandardOutput $queueLog -RedirectStandardError $queueErrorLog -PassThru

$scheduler = Start-Process -FilePath $phpPath `
    -ArgumentList 'artisan', 'schedule:work' `
    -WorkingDirectory $backendRoot -WindowStyle Hidden `
    -RedirectStandardOutput $schedulerLog -RedirectStandardError $schedulerErrorLog -PassThru

if ($DebugWeb) {
    $web = Start-Process -FilePath $flutterPath `
        -ArgumentList 'run', '-d', 'web-server', '--web-hostname=127.0.0.1', "--web-port=$WebPort", `
            "--dart-define=API_BASE_URL=http://127.0.0.1:$ApiPort/api/v1", `
            '--dart-define=WS_SCHEME=ws', '--dart-define=WS_HOST=127.0.0.1', `
            "--dart-define=WS_PORT=$ReverbPort", "--dart-define=WS_APP_KEY=$reverbKey" `
        -WorkingDirectory $projectRoot -WindowStyle Hidden `
        -RedirectStandardOutput $webLog -RedirectStandardError $webErrorLog -PassThru
} else {
    # Build by default so the launcher never serves a stale compiled application.
    # SkipWebBuild is an explicit opt-in for faster restarts of a known-good build.
    if (-not $SkipWebBuild) {
        & $flutterPath build web --release --no-web-resources-cdn "--output=$webBuildRoot" `
            "--dart-define=API_BASE_URL=http://127.0.0.1:$ApiPort/api/v1" `
            '--dart-define=WS_SCHEME=ws' '--dart-define=WS_HOST=127.0.0.1' `
            "--dart-define=WS_PORT=$ReverbPort" "--dart-define=WS_APP_KEY=$reverbKey"
        if ($LASTEXITCODE -ne 0) {
            throw "Flutter web build failed with exit code $LASTEXITCODE"
        }
    } elseif (-not (Test-Path -LiteralPath (Join-Path $webBuildRoot 'main.dart.js'))) {
        throw "SkipWebBuild was requested, but no web build exists at $webBuildRoot"
    }

    $web = Start-Process -FilePath $phpPath `
        -ArgumentList '-S', "127.0.0.1:$WebPort", '-t', $webBuildRoot, $webRouterPath `
        -WorkingDirectory $projectRoot -WindowStyle Hidden `
        -RedirectStandardOutput $webLog -RedirectStandardError $webErrorLog -PassThru
}

Write-Output ([pscustomobject]@{
    ApiPid = $api.Id
    ReverbPid = $reverb.Id
    QueueWorkerPid = $queue.Id
    SchedulerPid = $scheduler.Id
    WebPid = $web.Id
    WebMode = $(if ($DebugWeb) { 'debug' } else { 'release' })
    WebUrl = "http://127.0.0.1:$WebPort"
    ApiUrl = "http://127.0.0.1:$ApiPort/api/v1"
    ReverbUrl = "ws://127.0.0.1:$ReverbPort"
})
