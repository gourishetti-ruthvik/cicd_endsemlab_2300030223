# Travel Management System - Kubernetes Deployment Guide

## Prerequisites
- Docker Desktop with Kubernetes enabled
- Docker Hub account
- Maven installed (or use the provided mvnw wrapper)
- MySQL running locally for testing

## Step-by-Step Deployment Process

### Step 1: Start Docker Desktop
1. Open Docker Desktop
2. Ensure Kubernetes is enabled: Settings → Kubernetes → Enable Kubernetes
3. Wait for Kubernetes to start (green indicator in bottom-left)

### Step 2: Local Testing with MySQL

#### 2.1 Start MySQL Container
```powershell
docker run --name mysql-travel -e MYSQL_ROOT_PASSWORD=root -e MYSQL_DATABASE=travelmanagement -p 3306:3306 -d mysql:8.0
```

#### 2.2 Wait for MySQL to be ready (about 30 seconds)
```powershell
docker logs mysql-travel
```
Look for: "mysqld: ready for connections"

#### 2.3 Build the application
```powershell
./mvnw clean package -DskipTests
```

#### 2.4 Run the application locally
```powershell
java -jar target/travelmanagement.jar
```

#### 2.5 Test the application
Open browser or use curl:
```powershell
curl http://localhost:8081/actuator/health
```
You should see: `{"status":"UP"}`

#### 2.6 Stop the local application
Press `Ctrl+C` to stop the application

#### 2.7 Stop and remove MySQL container
```powershell
docker stop mysql-travel
docker rm mysql-travel
```

### Step 3: Build and Push Docker Image

#### 3.1 Login to Docker Hub
```powershell
docker login
```
Enter your Docker Hub username and password

#### 3.2 Build Docker image
Replace `<YOUR_DOCKERHUB_USERNAME>` with your actual Docker Hub username:
```powershell
docker build -t <YOUR_DOCKERHUB_USERNAME>/travel-backend:latest .
```

#### 3.3 Push to Docker Hub
```powershell
docker push <YOUR_DOCKERHUB_USERNAME>/travel-backend:latest
```

#### 3.4 Update Kubernetes deployment
Edit `k8s/backend-deployment.yaml` and replace `<YOUR_DOCKERHUB_USERNAME>` with your actual username

### Step 4: Deploy to Kubernetes

#### 4.1 Verify Kubernetes is running
```powershell
kubectl cluster-info
kubectl get nodes
```

#### 4.2 Deploy MySQL
```powershell
kubectl apply -f k8s/mysql-secret.yaml
kubectl apply -f k8s/mysql-pvc.yaml
kubectl apply -f k8s/mysql-deployment.yaml
kubectl apply -f k8s/mysql-service.yaml
```

#### 4.3 Wait for MySQL to be ready
```powershell
kubectl get pods -w
```
Wait until the MySQL pod shows `STATUS: Running` and `READY: 1/1`
Press `Ctrl+C` to stop watching

#### 4.4 Deploy Travel Backend
```powershell
kubectl apply -f k8s/backend-deployment.yaml
kubectl apply -f k8s/backend-service.yaml
```

#### 4.5 Monitor deployment
```powershell
kubectl get deployments
kubectl get pods
kubectl get services
```

### Step 5: Access the Application

#### 5.1 Get the service URL
```powershell
kubectl get service travel-backend
```

For Docker Desktop Kubernetes, the LoadBalancer will be available at `localhost:8081`

#### 5.2 Test the application
```powershell
curl http://localhost:8081/actuator/health
```

### Step 6: Verify Scalability

Check that 2 replicas are running:
```powershell
kubectl get pods -l app=travel-backend
```
You should see 2 pods running

### Useful Commands

#### View logs
```powershell
# Backend logs
kubectl logs -l app=travel-backend --tail=100

# MySQL logs
kubectl logs -l app=mysql --tail=100
```

#### Scale the deployment
```powershell
kubectl scale deployment travel-backend --replicas=3
```

#### Delete all resources
```powershell
kubectl delete -f k8s/
```

#### Restart deployment
```powershell
kubectl rollout restart deployment/travel-backend
```

#### Get detailed pod information
```powershell
kubectl describe pod <pod-name>
```

## Architecture

### Kubernetes Resources Created:
1. **MySQL Database**
   - Secret for credentials
   - PersistentVolumeClaim for data storage
   - Deployment (1 replica)
   - ClusterIP Service

2. **Travel Backend**
   - Deployment (2 replicas for scalability)
   - LoadBalancer Service (exposed on port 8081)
   - Health checks configured

## Troubleshooting

### MySQL pod not starting
```powershell
kubectl describe pod -l app=mysql
kubectl logs -l app=mysql
```

### Backend pod not starting
```powershell
kubectl describe pod -l app=travel-backend
kubectl logs -l app=travel-backend
```

### Cannot connect to MySQL
```powershell
kubectl exec -it <backend-pod-name> -- sh
ping mysql
```

### Service not accessible
```powershell
kubectl get svc travel-backend
kubectl describe svc travel-backend
```
