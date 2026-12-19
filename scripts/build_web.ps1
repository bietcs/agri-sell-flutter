param(
    [string]$ApiBaseUrl = "",
    [string]$BaseHref = "/",
    [switch]$Clean
)

$ErrorActionPreference = "Stop"

if ($Clean) {
    flutter clean
}

flutter pub get

$argsList = @("build", "web", "--release", "--base-href=$BaseHref")
if ($ApiBaseUrl -ne "") {
    $argsList += "--dart-define=API_BASE_URL=$ApiBaseUrl"
}

Write-Host "Running: flutter $($argsList -join ' ')"
& flutter @argsList
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

if ($ApiBaseUrl -ne "") {
    $escaped = $ApiBaseUrl.Replace('\', '\\').Replace('"', '\"')
    $configContent = @"
// Runtime API configuration for Web deployments.
window.APP_CONFIG = {
  apiBaseUrl: "$escaped",
};
"@
    Set-Content -Path "build\web\config.js" -Value $configContent -Encoding UTF8
}

Write-Host "Web build complete at build\web"
