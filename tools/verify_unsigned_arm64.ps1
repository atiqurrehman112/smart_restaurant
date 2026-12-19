# Offline only. Get the expected APK digest from the approved run summary.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Apk,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-fA-F]{64}$')][string]$ExpectedSha256,
    [string]$BuildTools = 'C:\Android\Sdk\build-tools\36.0.0'
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$file = Get-Item -LiteralPath $Apk
if ($file.Length -gt 100MB -or $file.Length -eq 0) { throw 'Unexpected APK size.' }
if ((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -ne $ExpectedSha256) {
    throw 'APK SHA-256 mismatch.'
}

$windowsHost = $env:OS -eq 'Windows_NT'
$aapt = if ($windowsHost) { 'aapt.exe' } else { 'aapt' }
$signer = if ($windowsHost) { 'apksigner.bat' } else { 'apksigner' }
$info = & (Join-Path $BuildTools $aapt) dump badging $file.FullName
if ($LASTEXITCODE -ne 0 -or !($info -match "^package: name='com\.smartrestaurant\.smart_restaurant' versionCode='12' versionName='1\.1\.1'") -or
    $info -match '^application-debuggable' -or !($info -match "^native-code:\s+'arm64-v8a'\s*$")) {
    throw 'Unexpected Android package, version, debug flag or ABI.'
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($file.FullName)
try {
    $names = $archive.Entries.FullName
    if ($names -match '^META-INF/[^/]+\.(RSA|DSA|EC|SF)$|^lib/(?!arm64-v8a/)|\.(p12|jks|keystore|pem)$|(^|/)\.env($|\.)|service[-_]?account.*\.json$' -or
        $names -notcontains 'lib/arm64-v8a/libapp.so' -or $names -notcontains 'lib/arm64-v8a/libflutter.so') {
        throw 'Unexpected APK entries or missing Flutter ARM64 libraries.'
    }
} finally {
    $archive.Dispose()
}

# Reject v2/v3 signature blocks even when the embedded signature is invalid.
if ([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($file.FullName)).Contains('APK Sig Block 42')) {
    throw 'Already contains an APK signing block.'
}
# Only accept the expected unsigned result, never a missing tool or arbitrary failure.
$ErrorActionPreference = 'Continue'
$result = & (Join-Path $BuildTools $signer) verify --verbose $file.FullName 2>&1
$exitCode = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
if ($exitCode -ne 1 -or "$result" -notmatch 'DOES NOT VERIFY' -or
    "$result" -notmatch 'Missing META-INF/MANIFEST.MF|No (?:JAR |APK Signature Scheme v[0-9.]+ )?signatures?') {
    throw 'Could not confirm the expected unsigned APK state.'
}
$info | Where-Object { $_ -match '^package:|^native-code:' }
Write-Output "Verified unsigned ARM64 APK, $($file.Length) bytes, SHA-256 $ExpectedSha256"
# Do not leak apksigner's expected nonzero exit into the Actions pwsh wrapper.
exit 0
