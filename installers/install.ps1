<#
.SYNOPSIS
    Envapor installer for Windows.

.DESCRIPTION
    Downloads the matching Envapor release, verifies its checksum, installs
    envapor.exe under %LOCALAPPDATA%\Envapor\bin, and adds that directory to the
    user PATH.

.EXAMPLE
    irm https://raw.githubusercontent.com/automazeio/envapor/main/installers/install.ps1 | iex

.NOTES
    Environment overrides:
      ENVAPOR_VERSION  Release tag to install (e.g. v1.2.3). Defaults to latest.
      ENVAPOR_REPO     GitHub owner/repo to download from. Defaults to
                       automazeio/envapor (override for testing forks).
      ENVAPOR_REQUIRE_SIGNATURE
                       Set to 1 to refuse installing unless the release's
                       ML-DSA-65 signature is present and verified (needs an
                       openssl 3.5+ on PATH, e.g. from Git for Windows).
#>
#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

$Repo = if ($env:ENVAPOR_REPO) { $env:ENVAPOR_REPO } else { 'automazeio/envapor' }
$Binary = 'envapor'

function Info($message) { Write-Host "envapor: $message" }
function Fail($message) { Write-Error "envapor: $message"; exit 1 }

$DefaultRepo = 'automazeio/envapor'
$RequireSignature = $env:ENVAPOR_REQUIRE_SIGNATURE -eq '1'

# ML-DSA-65 public key that signs checksums.txt (keys/release-mldsa65.pub.pem).
# Embedded rather than downloaded so it cannot be swapped together with the
# release files. Keep the two in sync (CI checks this).
$ReleasePubKey = @'
-----BEGIN PUBLIC KEY-----
MIIHsjALBglghkgBZQMEAxIDggehABneT78/1hVurvjsQqSossihbqR0nLIVOLiI
f8EamOKaFwZi0n+e8z3P4TPPuU8zkMX+EZm0/cRfGSx/92w0VRcZtf04XxoZ5IWN
b/Wt1QQjK7xhSmDajn2hXaNVwCEVn5rfP9UC3Nz9Z8DEwwQgREkHs3Z5Yg6iO+Am
4qvuqIBuimm9frmpcUq0NvI5PN5jo7mvo7cpp2kUUksYtbJWsghiNTtNZb2eEBzl
pOXYT9CJvtZSLn9pUPznzGvLEj5fz/AdJhuDlwavdDKjByMSRDg13mvPWjhp8LbR
QsD99DdmLL5JjHrclZSP2oOAVDeHuibd6fL3ytza4CYABRArB/SWFfUDhIb+xfaA
g44WK10GKPuwzFbDQ6yMI2VhpyAJMKV3HFqxNlr0YFVhnRCtvVqVorqdlHz2H9kC
geYv90DApztJ8k5uscmqu+IK3B7t9krzUZUeFxvn9lrro8J7orCVh5UyAbjHFhIH
Z3AEraRI92jsgV60uZcXMEf8kUiRsn6h1szifG6EQI876e+vaJz9cZ/69T/hkT1D
UX0/efNEn7psyT1Ijm23huSq9mC0212ZDsUF4pdZtb0Vbsu0wP0eRsY0qBVAjgLn
66ZTijWAyXyZG3TTwkDnjHciWNXsDLFZMm5hO9EwROnNzoqOmpfocOUlBELAfgg/
BHksMOOqwdl2J4dXKk7vpl0oELOBzWInEu2rhAHiEIcHh2nnSS2HvzXUV2UMbrmk
wR8Nl9g2c+rFJor2Whgvu39QWLZpaHSZcehmAVmImtJIgrhfmMKEEYrVF2Ya1Xv5
1S0HPu4ZRQQroMZFrEn/rno1pJopCSDfuCIfcCoxNmjwm4vT5qSz8pbrFZXcTmI6
5+/xgQ//ENe09q/1q4hKw6HBOoppm8mwbSlEjKOJnM477+4IVPy4LgMp2VyKjuw/
qcTD+xrwD842iXPvTSopR9nsjsbYb0TkAQ1o5iLC8vwAH5cesLxw4GMVi8ykpxHt
1ujvpEB+B5+EKzqgkG8DEJNWqBZXpUDFotYRf3icS3r/WNzxRduNz3dTgKf1kQHp
9xnvoH0vHZaQayq+ytndbfaIGA2xNoOTs+QP3y/vyrLEPFD5skWApZMpiN9cuh/8
H5V8uondf7WIjaSbFjYvjKSeY8dnwsNZUwhvF4gIZfneo4c+IQylWFIxg5w4qMEp
5eRU7Yn3RZJ5CPbCOt4kJI5ZPFyWyC98aKz1u2ZRvTc7g9/eIGGj96+TXTrhU7UE
7BjvntMv7yLzQBteraqOLc7ovffStbMi6lvONKAM19nyvqvx1j34RiotoeoctPIK
1vzclAXxJ/haV6qLvZO9Jag6Xcypx25iCgNVdoZsOR0oCbkV3tPJk1XpHunNBew5
46mp3Em16kf3LgCYPOgaXT/ECGk1dRwftpC94jaxcZb4H1Nlq77Ho0NTNdpCg2Rf
l5dN6mfCBMeH8wJKtqyUKMFXfBsxo944PmBKNk33R0+PEecswXHbbyewb2p7hpvo
RDkb3qHkuw+ISyfdsqJSCEa/2Ew6F8w7MDpGCLLb/htvz30FUgZGRVuuAaoqulj6
E1kgGftcF2ZUpovnYLqQ3XJGyxXpBCtDeDrcMEJPkcyi9g546dU10tDqAE56XgpZ
nvtCG+wHmzuQ/OJ1EraJGofnoKgcb8xiJO4+8Bqz1lxuV+1baCCvyLMy+oZXuEoR
MNx87Jz+P5MhcKzL9pO7me8fJnj2H/Dmr3QxWa0EZlwSJrs2ph6ADEBPvaZ3neGw
jTmUqCb+b8ZBCVwFsebQq2RjXgoBaegKcSJ2ZyY4pJhXamxvT8IWjQtt0IzNQ6mf
8pQOXX70I9EN9cHprKebAhqR0OaEeU2yZPco33HmX/XobuMt+A154OlPeg/ANWhl
0xcitrdut/Y/Vox74z68rtG0wqrjLGTF2EJLBBJh3ull3ca/WcRG8yQ3nbc7UfFf
iwZ8JuNn6K3ofnxYidfNwkjRJYOlkOFtvtVLzdaLg70tgwaFPu/Bey24TfvwVtx9
vTv1y1kDUZMtwZz6zMb0c0dVlljYHaesce67ELHwcSAw6XIw37oTXV9IRAHczPfJ
le1umLBvHxsgaxPAxxmERZx5TP9nkKFSp4LrEwvaEtiuHqOli71boaZJYDlF2e/3
iKvo/5aIT6j1yME2IzKmVlgPRmqmUe2fdkKRS+Befaz+3AAcELURQXXjV1NHDurQ
RLNeBJDU4HlLiISeZbVtWfQ0KgtUxyQNu56ubwWTODCZ6uCenvw4FYTV4NFQCFhR
cVWTiq3xxtbAUlJ82B+4nxUSftWMk0qT2w97r3kSBd1Gq7VxtsXCwR4nASTgjro7
MI+SVqUP/ZiQ+rXQks4tP1Vjoe8FB9biOuMcSq2AxXcc2V6PixDPNlcoT+qgTjVs
zqUA59JHknEhFGq++H02zncserojZNasHpfa9piNUBOVCorE0rVd0ZbMLrsJM9Ng
vbo7xVxMLRhGIxJorbfGoaYHj4Aeh0+p1mV/qx9wtSuZuf+9gwfuwEqxS8kEHVuM
Vl45gF0C8hfnzDflpfeFOkoZ4/HHP3AXD5J03B1iaqsSuzmZ0ssZwQILc2py4hX7
fHXFNQHt
-----END PUBLIC KEY-----
'@

function Skip-Signature($reason) {
    if ($RequireSignature) { Fail "$reason (ENVAPOR_REQUIRE_SIGNATURE=1)" }
    Info "$reason; relying on the SHA-256 checksum"
}

# Checks checksums.txt against the release's ML-DSA-65 signature when one
# exists and an openssl with ML-DSA support (3.5+) is on PATH. Otherwise it
# falls back to the checksum alone, unless ENVAPOR_REQUIRE_SIGNATURE=1.
function Test-ReleaseSignature($base, $dir, $sumsPath) {
    if ($Repo -ne $DefaultRepo) { Skip-Signature "not checking the signature of a fork ($Repo)"; return }
    $sigPath = Join-Path $dir 'checksums.txt.mldsa65.sig'
    try {
        Invoke-WebRequest -Uri "$base/checksums.txt.mldsa65.sig" -OutFile $sigPath -UseBasicParsing
    } catch {
        Skip-Signature "release $version has no ML-DSA signature"; return
    }
    $openssl = Get-Command openssl -ErrorAction SilentlyContinue
    $supported = $false
    if ($openssl) {
        $algs = & $openssl.Source list -signature-algorithms 2>$null
        $supported = [bool]($algs | Select-String -SimpleMatch 'ML-DSA-65')
    }
    if (-not $supported) { Skip-Signature 'openssl 3.5+ not found, cannot check the ML-DSA signature'; return }
    $keyPath = Join-Path $dir 'release-mldsa65.pub.pem'
    Set-Content -Path $keyPath -Value $ReleasePubKey -Encoding ascii
    & $openssl.Source pkeyutl -verify -pubin -inkey $keyPath -rawin -in $sumsPath -sigfile $sigPath *> $null
    if ($LASTEXITCODE -ne 0) { Fail 'ML-DSA signature check FAILED for checksums.txt; not installing' }
    Info 'verified ML-DSA-65 signature of checksums.txt'
}

$osArch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture
switch ($osArch) {
    'X64'   { $arch = 'amd64' }
    'Arm64' { $arch = 'arm64' }
    default { Fail "unsupported architecture: $osArch" }
}

$version = $env:ENVAPOR_VERSION
if (-not $version) {
    Info 'resolving latest release'
    # Resolve the latest tag via the releases/latest redirect rather than the
    # rate-limited GitHub API.
    $resp = Invoke-WebRequest -Uri "https://github.com/$Repo/releases/latest" -UseBasicParsing
    $final = if ($resp.BaseResponse.PSObject.Properties.Name -contains 'ResponseUri') {
        $resp.BaseResponse.ResponseUri.AbsoluteUri            # Windows PowerShell 5.1
    } elseif ($resp.BaseResponse.RequestMessage) {
        $resp.BaseResponse.RequestMessage.RequestUri.AbsoluteUri  # PowerShell 7+
    }
    if ($final -match '/tag/(.+?)/?$') { $version = $Matches[1] }
}
if (-not $version) { Fail 'could not determine release version' }
$number = $version.TrimStart('v')

$asset = "${Binary}_${number}_windows_${arch}.zip"
$base = "https://github.com/$Repo/releases/download/$version"

$tmp = Join-Path $env:TEMP ('envapor-' + [System.Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $zipPath = Join-Path $tmp $asset
    $sumsPath = Join-Path $tmp 'checksums.txt'

    Info "downloading $asset"
    Invoke-WebRequest -Uri "$base/$asset" -OutFile $zipPath -UseBasicParsing
    Invoke-WebRequest -Uri "$base/checksums.txt" -OutFile $sumsPath -UseBasicParsing

    Test-ReleaseSignature $base $tmp $sumsPath

    Info 'verifying checksum'
    $expected = Get-Content $sumsPath | ForEach-Object {
        $parts = $_ -split '\s+'
        if ($parts.Length -ge 2 -and $parts[1] -eq $asset) { $parts[0] }
    } | Select-Object -First 1
    if (-not $expected) { Fail "checksum for $asset not found in checksums.txt" }
    $actual = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLower()
    if ($actual -ne $expected.ToLower()) { Fail "checksum mismatch for $asset" }

    Expand-Archive -Path $zipPath -DestinationPath $tmp -Force
    $exe = Join-Path $tmp "$Binary.exe"
    if (-not (Test-Path $exe)) { Fail "binary $Binary.exe not found in archive" }

    $installDir = Join-Path $env:LOCALAPPDATA 'Envapor\bin'
    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
    Copy-Item -Path $exe -Destination (Join-Path $installDir "$Binary.exe") -Force
    Info "installed $Binary $version to $installDir\$Binary.exe"

    # Install the git-envapor shim so `git envapor <command>` works. Windows
    # symlinks need extra privileges, so copy the executable instead.
    Copy-Item -Path $exe -Destination (Join-Path $installDir "git-$Binary.exe") -Force
    Info "enabled 'git envapor'"

    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $userPath) { $userPath = '' }
    $entries = $userPath -split ';' | Where-Object { $_ -ne '' }
    if ($entries -notcontains $installDir) {
        $newPath = if ($userPath -eq '') { $installDir } else { "$userPath;$installDir" }
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        Info "added $installDir to your user PATH"
        Info 'open a new terminal for the PATH change to take effect'
    }
} finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
