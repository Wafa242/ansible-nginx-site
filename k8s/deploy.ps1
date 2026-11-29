$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sshDirectory = Join-Path $repoRoot "docker\.ssh"
$privateKey = Join-Path $sshDirectory "id_ed25519"
$publicKey = "$privateKey.pub"
$context = kubectl config current-context

if ($LASTEXITCODE -ne 0) {
    throw "No Kubernetes context is selected. Start Minikube and select its context first."
}

if ($context.Trim() -ne "minikube") {
    throw "This local image-loading script expects the 'minikube' context; current context is '$($context.Trim())'."
}

kubectl get nodes
if ($LASTEXITCODE -ne 0) {
    throw "The Kubernetes cluster is not reachable. Start it with 'minikube start'."
}

if (-not (Get-Command ssh-keygen -ErrorAction SilentlyContinue)) {
    throw "ssh-keygen is required. Install the Windows OpenSSH Client feature."
}

New-Item -ItemType Directory -Force -Path $sshDirectory | Out-Null
if (-not (Test-Path $privateKey)) {
    $arguments = '-q -t ed25519 -N "" -f "' + $privateKey + '"'
    $result = Start-Process -FilePath (Get-Command ssh-keygen).Source `
        -ArgumentList $arguments -NoNewWindow -Wait -PassThru
    if ($result.ExitCode -ne 0) {
        throw "Failed to create the local SSH key (exit code $($result.ExitCode))."
    }
}

if (-not (Test-Path $publicKey)) {
    throw "The public key was not created at $publicKey."
}

$targetTag = "ansible-nginx-target:local"
$controllerTag = "ansible-nginx-controller:local"
$dockerDirectory = Join-Path $repoRoot "docker"

docker build -f (Join-Path $dockerDirectory "Dockerfile") -t $targetTag $dockerDirectory
if ($LASTEXITCODE -ne 0) {
    throw "Failed to build the Nginx target image."
}

docker build -f (Join-Path $dockerDirectory "Controller.Dockerfile") -t $controllerTag $repoRoot
if ($LASTEXITCODE -ne 0) {
    throw "Failed to build the Ansible controller image."
}

minikube image load $targetTag
if ($LASTEXITCODE -ne 0) {
    throw "Failed to load the Nginx target image into Minikube."
}

minikube image load $controllerTag
if ($LASTEXITCODE -ne 0) {
    throw "Failed to load the Ansible controller image into Minikube."
}

kubectl create secret generic ansible-ssh-key `
    --from-file="id_ed25519=$privateKey" `
    --from-file="id_ed25519.pub=$publicKey" `
    --dry-run=client -o yaml | kubectl apply -f -
if ($LASTEXITCODE -ne 0) {
    throw "Failed to create the Kubernetes SSH key secret."
}

kubectl apply -f (Join-Path $PSScriptRoot "target.yaml")
if ($LASTEXITCODE -ne 0) {
    throw "Failed to apply the Nginx target Deployment and Service."
}

kubectl rollout status deployment/nginx-target --timeout=180s
if ($LASTEXITCODE -ne 0) {
    throw "The Nginx target did not become ready."
}

kubectl delete job ansible-deploy --ignore-not-found
if ($LASTEXITCODE -ne 0) {
    throw "Failed to remove the previous Ansible Job."
}

kubectl apply -f (Join-Path $PSScriptRoot "ansible-job.yaml")
if ($LASTEXITCODE -ne 0) {
    throw "Failed to create the Ansible deployment Job."
}

kubectl wait --for=condition=complete job/ansible-deploy --timeout=300s
if ($LASTEXITCODE -ne 0) {
    kubectl logs job/ansible-deploy
    throw "The Ansible deployment Job failed."
}

kubectl logs job/ansible-deploy
if ($LASTEXITCODE -ne 0) {
    throw "Failed to read the Ansible Job logs."
}

Write-Output "Deployment complete. Inspect workloads with 'k9s' and port-forward the site with 'kubectl port-forward service/nginx-target 8080:80'."
