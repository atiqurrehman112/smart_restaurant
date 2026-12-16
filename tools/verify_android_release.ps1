# Offline verification. ExpectedSigner is a PUBLIC certificate fingerprint.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Apk,
    [Parameter(Mandatory)][string]$ExpectedSigner,
    [Parameter(Mandatory)][ValidateSet('arm64-v8a','armeabi-v7a','x86_64','Universal')]
    [string]$Abi,
    [string]$BuildTools = 'C:\Android\Sdk\build-tools\36.0.0'
)

$ErrorActionPreference = 'Stop'
$expected = $ExpectedSigner -replace '[:\s]', ''
if ($expected -notmatch '^[0-9a-f]{64}$') { throw 'Supply the public SHA-256 signer fingerprint from keytool.' }
$file = Get-Item -LiteralPath $Apk
$signature = & "$BuildTools\apksigner.bat" verify --verbose --print-certs $file.FullName
if ($LASTEXITCODE -ne 0) { throw 'APK signature verification failed.' }
$signers = @($signature | Select-String '^Signer #\d+ certificate SHA-256 digest: ([0-9a-f]{64})$')
if ($signers.Count -ne 1 -or $signers[0].Matches[0].Groups[1].Value -ne $expected) {
    throw 'Unexpected signing certificate.'
}

$info = & "$BuildTools\aapt.exe" dump badging $file.FullName
if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect APK.' }
if ($info -match '^application-debuggable' -or $signature -match 'certificate DN: .*CN=Android Debug') {
    throw 'Debug builds and debug certificates cannot be distributed.'
}
if (!($info -match "^package: name='com\.smartrestaurant\.smart_restaurant' versionCode='10' versionName='1\.0\.0'")) {
    throw 'Unexpected application ID or version.'
}
$wanted = if ($Abi -eq 'Universal') { 'arm64-v8a','armeabi-v7a','x86_64' } else { $Abi }
$native = $info -match '^native-code:'
if (!$native) { throw 'Missing native libraries.' }
$actual = (($native -replace "^native-code:\s*|'", '') -split '\s+') | Where-Object { $_ }
if (Compare-Object @($wanted) @($actual)) { throw 'Unexpected APK architecture.' }

[pscustomobject]@{
    File = $file.FullName
    Bytes = $file.Length
    Architectures = $actual -join ', '
    SignerSHA256 = $expected
    FileSHA256 = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
}
