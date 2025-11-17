# Travel Management System - Kubernetes Deployment Script
# This script automates the deployment process

param(
    [Parameter(Mandatory=$true)]
    [string]$DockerHubUsername,
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipLocalTest,
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipBuild
)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Travel Management System K8s Deployment" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Function to check if a command exists
function Test-Command {
    param($Command)
    try {
        if (Get-Command $Command -ErrorAction Stop) {
            return $true
        }
    } catch {
        return $false
    }
}

# Check prerequisites
Write-Host "Checking prerequisites..." -ForegroundColor Yellow
if (-not (Test-Command docker)) {
    Write-Host "ERROR: Docker is not installed or not in PATH" -ForegroundColor Red
    exit 1
}

if (-not (Test-Command kubectl)) {
    Write-Host "ERROR: kubectl is not installed or not in PATH" -ForegroundColor Red
    exit 1
}

# Test Docker connection
docker ps > $null 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Docker Desktop is not running. Please start Docker Desktop and try again." -ForegroundColor Red
    exit 1
}

Write-Host "✓ Docker is running" -ForegroundColor Green

# Test Kubernetes connection
kubectl cluster-info > $null 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Kubernetes is not running. Enable Kubernetes in Docker Desktop settings." -ForegroundColor Red
    exit 1
}

Write-Host "✓ Kubernetes is running" -ForegroundColor Green
Write-Host ""

# Step 1: Local Testing (Optional)
if (-not $SkipLocalTest) {
    Write-Host "Step 1: Testing locally with MySQL..." -ForegroundColor Yellow
    
    # Start MySQL
    Write-Host "Starting MySQL container..." -ForegroundColor Cyan
    docker run --name mysql-travel -e MYSQL_ROOT_PASSWORD=root -e MYSQL_DATABASE=travelmanagement -p 3306:3306 -d mysql:8.0
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Note: MySQL container might already exist. Trying to start existing container..." -ForegroundColor Yellow
        docker start mysql-travel
    }
    
    Write-Host "Waiting for MySQL to be ready (30 seconds)..." -ForegroundColor Cyan
    Start-Sleep -Seconds 30
    
    # Build application
    if (-not $SkipBuild) {
        Write-Host "Building application..." -ForegroundColor Cyan
        if (Test-Path "./mvnw.cmd") {
            ./mvnw.cmd clean package -DskipTests
        } else {
            mvn clean package -DskipTests
        }
        
        if ($LASTEXITCODE -ne 0) {
            Write-Host "ERROR: Build failed" -ForegroundColor Red
            docker stop mysql-travel
            docker rm mysql-travel
            exit 1
        }
        Write-Host "✓ Build successful" -ForegroundColor Green
    }
    
    # Test application
    Write-Host "Starting application for testing..." -ForegroundColor Cyan
    $app = Start-Process java -ArgumentList "-jar", "target/travelmanagement.jar" -PassThru -NoNewWindow
    
    Write-Host "Waiting for application to start (45 seconds)..." -ForegroundColor Cyan
    Start-Sleep -Seconds 45
    
    # Test health endpoint
    try {
        $response = Invoke-WebRequest -Uri "http://localhost:8081/actuator/health" -TimeoutSec 5
        Write-Host "✓ Application is healthy: $($response.StatusCode)" -ForegroundColor Green
    } catch {
        Write-Host "WARNING: Health check failed. Check application logs." -ForegroundColor Yellow
    }
    
    # Stop application
    Write-Host "Stopping test application..." -ForegroundColor Cyan
    Stop-Process -Id $app.Id -Force
    
    # Cleanup MySQL
    Write-Host "Cleaning up MySQL container..." -ForegroundColor Cyan
    docker stop mysql-travel
    docker rm mysql-travel
    
    Write-Host "✓ Local testing completed" -ForegroundColor Green
    Write-Host ""
} else {
    Write-Host "Step 1: Skipping local testing" -ForegroundColor Yellow
    Write-Host ""
}

# Step 2: Build and Push Docker Image
Write-Host "Step 2: Building and pushing Docker image..." -ForegroundColor Yellow

$imageName = "${DockerHubUsername}/travel-backend:latest"

Write-Host "Building Docker image: $imageName" -ForegroundColor Cyan
docker build -t $imageName .

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Docker build failed" -ForegroundColor Red
    exit 1
}

Write-Host "✓ Docker image built successfully" -ForegroundColor Green

Write-Host "Pushing to Docker Hub..." -ForegroundColor Cyan
docker push $imageName

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Docker push failed. Make sure you're logged in with 'docker login'" -ForegroundColor Red
    exit 1
}

Write-Host "✓ Docker image pushed successfully" -ForegroundColor Green
Write-Host ""

# Step 3: Update Kubernetes manifests
Write-Host "Step 3: Updating Kubernetes manifests..." -ForegroundColor Yellow

$deploymentFile = "k8s/backend-deployment.yaml"
$content = Get-Content $deploymentFile -Raw
$content = $content -replace '<YOUR_DOCKERHUB_USERNAME>', $DockerHubUsername
Set-Content $deploymentFile -Value $content

Write-Host "✓ Kubernetes manifests updated" -ForegroundColor Green
Write-Host ""

# Step 4: Deploy to Kubernetes
Write-Host "Step 4: Deploying to Kubernetes..." -ForegroundColor Yellow

Write-Host "Deploying MySQL..." -ForegroundColor Cyan
kubectl apply -f k8s/mysql-secret.yaml
kubectl apply -f k8s/mysql-pvc.yaml
kubectl apply -f k8s/mysql-deployment.yaml
kubectl apply -f k8s/mysql-service.yaml

Write-Host "Waiting for MySQL to be ready (60 seconds)..." -ForegroundColor Cyan
Start-Sleep -Seconds 60

Write-Host "Deploying Travel Backend..." -ForegroundColor Cyan
kubectl apply -f k8s/backend-deployment.yaml
kubectl apply -f k8s/backend-service.yaml

Write-Host "Waiting for backend to be ready (60 seconds)..." -ForegroundColor Cyan
Start-Sleep -Seconds 60

Write-Host "✓ Deployment completed" -ForegroundColor Green
Write-Host ""

# Step 5: Display status
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Deployment Status" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

Write-Host "`nDeployments:" -ForegroundColor Yellow
kubectl get deployments

Write-Host "`nPods:" -ForegroundColor Yellow
kubectl get pods

Write-Host "`nServices:" -ForegroundColor Yellow
kubectl get services

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Access your application at: http://localhost:8081" -ForegroundColor Green
Write-Host "Health check: http://localhost:8081/actuator/health" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "To view logs, run:" -ForegroundColor Yellow
Write-Host "  kubectl logs -l app=travel-backend --tail=100" -ForegroundColor White
Write-Host ""

Write-Host "To scale the deployment, run:" -ForegroundColor Yellow
Write-Host "  kubectl scale deployment travel-backend --replicas=<number>" -ForegroundColor White
Write-Host ""

Write-Host "Deployment script completed successfully!" -ForegroundColor Green
