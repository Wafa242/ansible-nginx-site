$ErrorActionPreference = "Stop"

$sshDirectory = Join-Path $PSScriptRoot ".ssh"
$privateKey = Join-Path $sshDirectory "id_ed25519"
$publicKey = "$privateKey.pub"

if (-not (Get-Command ssh-keygen -ErrorAction SilentlyContinue)) {
    throw "ssh-keygen is required. Install the Windows OpenSSH Client feature."
}

New-Item -ItemType Directory -Force -Path $sshDirectory | Out-Null
if (-not (Test-Path $privateKey)) {
    $arguments = '-q -t ed25519 -N "" -f "' + $privateKey + '"'
    $result = Start-Process -FilePath (Get-Command ssh-keygen).Source `
        -ArgumentList $arguments `
        -NoNewWindow -Wait -PassThru
    if ($result.ExitCode -ne 0) {
        throw "Failed to create the local SSH key (exit code $($result.ExitCode))."
    }
}

if (-not (Test-Path $publicKey)) {
    throw "The public key was not created at $publicKey."
}

Write-Output "Local SSH key ready in docker/.ssh/"
