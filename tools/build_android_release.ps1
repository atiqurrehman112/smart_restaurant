# Run in a private local PowerShell console from a reviewed checkout.
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Universal', 'Arm64', 'Split', 'Bundle')]
    [string]$Target,
    [switch]$Plan
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$kind = if ($Target -eq 'Bundle') { 'appbundle' } else { 'apk' }
$arguments = @(
    'build', $kind, '--release', '--no-pub', '--tree-shake-icons',
    '--build-name=1.1.0', '--build-number=11',
    '--dart-define=FIREBASE_ENV=production',
    '--dart-define=BACKEND=vercel',
    '--dart-define=API_URL=https://smart-restaurant-api-theta.vercel.app',
    '--dart-define=QR_WEB_BASE_URL=https://smart-restaurant-cfc8a.web.app'
)
if ($Target -in 'Arm64', 'Split') { $arguments += '--split-per-abi' }
if ($Target -eq 'Arm64') { $arguments += '--target-platform=android-arm64' }

if ($Plan) {
    Write-Output "flutter $($arguments -join ' ')"
    return
}

$store = Join-Path $HOME '.smart-restaurant\signing\release.p12'
if (!(Test-Path -LiteralPath $store -PathType Leaf)) {
    throw 'Missing owner release.p12. See docs/DEPLOYMENT_GUIDE.md.'
}
if (Test-Path Env:SMART_RESTAURANT_SIGNING_PASSWORD) {
    throw 'Start a clean shell without inherited signing credentials.'
}
$flutter = (Get-Command flutter.bat -CommandType Application).Source
$oldOptions = $env:GRADLE_OPTS
$secret = Read-Host 'Local release keystore password' -AsSecureString
if (!$secret.Length) { throw 'Cancelled. No password supplied.' }

Push-Location $root
try {
    # Keep local sideload APKs on the same version code as the AAB.
    $env:GRADLE_OPTS = "$oldOptions -Dorg.gradle.daemon=false -Dorg.gradle.configuration-cache=false -Dorg.gradle.project.force-version-code-ignoring-abi=true"
    $env:SMART_RESTAURANT_SIGNING_PASSWORD = [Net.NetworkCredential]::new('', $secret).Password
    & $flutter @arguments
    if ($LASTEXITCODE -ne 0) { throw 'Release failed. Ignore any old outputs.' }
} finally {
    Remove-Item Env:SMART_RESTAURANT_SIGNING_PASSWORD -ErrorAction SilentlyContinue
    $secret.Dispose()
    $env:GRADLE_OPTS = $oldOptions
    Pop-Location
}
