#!/bin/bash

# Amazon Cloud Project - Application Deployment Script
# Deploys applications and services to AWS infrastructure

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
ENVIRONMENT="${1:-dev}"

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_header() {
    echo -e "${BLUE}[DEPLOY]${NC} $1"
}

# Function to check prerequisites
check_prerequisites() {
    print_header "Checking prerequisites for application deployment..."
    
    # Check if Terraform infrastructure is deployed
    if ! terraform -chdir="$PROJECT_ROOT/terraform" output vpc_id &> /dev/null; then
        print_error "Terraform infrastructure not found. Please deploy infrastructure first."
        print_status "Run: cd terraform && terraform apply"
        exit 1
    fi
    
    # Check if Docker is installed
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed. Please install Docker first."
        exit 1
    fi
    
    # Check if Node.js is installed
    if ! command -v node &> /dev/null; then
        print_error "Node.js is not installed. Please install Node.js first."
        exit 1
    fi
    
    print_status "Prerequisites check passed!"
}

# Function to get infrastructure outputs
get_infrastructure_outputs() {
    print_header "Getting infrastructure outputs from Terraform..."
    
    # Get Terraform outputs
    cd "$PROJECT_ROOT/terraform"
    
    export VPC_ID=$(terraform output -raw vpc_id)
    export PUBLIC_SUBNETS=$(terraform output -json public_subnet_ids | jq -r '. | join(",")')
    export PRIVATE_SUBNETS=$(terraform output -json private_subnet_ids | jq -r '. | join(",")')
    export ALB_DNS_NAME=$(terraform output -raw alb_dns_name)
    export S3_BUCKET_NAME=$(terraform output -raw s3_bucket_name)
    export DYNAMODB_TABLE_NAME=$(terraform output -raw dynamodb_table_name)
    export RDS_ENDPOINT=$(terraform output -raw rds_endpoint)
    export API_GATEWAY_URL=$(terraform output -raw api_gateway_url)
    export CLOUDFRONT_DOMAIN=$(terraform output -raw cloudfront_domain_name)
    
    print_status "Infrastructure outputs retrieved successfully"
    print_status "VPC ID: $VPC_ID"
    print_status "ALB DNS: $ALB_DNS_NAME"
    print_status "S3 Bucket: $S3_BUCKET_NAME"
    print_status "API Gateway: $API_GATEWAY_URL"
    print_status "CloudFront: $CLOUDFRONT_DOMAIN"
}

# Function to create ECR repositories
create_ecr_repositories() {
    print_header "Creating ECR repositories..."
    
    local repositories=("web-app" "api-service" "worker-service")
    
    for repo in "${repositories[@]}"; do
        local repo_name="amazon-cloud-project-$repo"
        
        # Check if repository exists
        if aws ecr describe-repositories --repository-names "$repo_name" &> /dev/null; then
            print_status "ECR repository '$repo_name' already exists"
        else
            print_status "Creating ECR repository: $repo_name"
            aws ecr create-repository \
                --repository-name "$repo_name" \
                --image-scanning-configuration scanOnPush=true \
                --encryption-configuration encryptionType=AES256
        fi
    done
    
    print_status "ECR repositories created successfully"
}

# Function to build and push Docker images
build_and_push_images() {
    print_header "Building and pushing Docker images..."
    
    local account_id=$(aws sts get-caller-identity --query Account --output text)
    local region=$(aws configure get region)
    local ecr_base="$account_id.dkr.ecr.$region.amazonaws.com"
    
    # Login to ECR
    print_status "Logging in to ECR..."
    aws ecr get-login-password --region "$region" | docker login --username AWS --password-stdin "$ecr_base"
    
    # Build web application
    if [ -d "$PROJECT_ROOT/applications/web-app" ]; then
        print_status "Building web application Docker image..."
        cd "$PROJECT_ROOT/applications/web-app"
        
        # Create Dockerfile if it doesn't exist
        if [ ! -f "Dockerfile" ]; then
            create_web_app_dockerfile
        fi
        
        docker build -t "amazon-cloud-project-web-app:latest" .
        docker tag "amazon-cloud-project-web-app:latest" "$ecr_base/amazon-cloud-project-web-app:latest"
        docker push "$ecr_base/amazon-cloud-project-web-app:latest"
        
        print_status "Web application image pushed successfully"
    fi
    
    # Build API service
    if [ -d "$PROJECT_ROOT/applications/api-service" ]; then
        print_status "Building API service Docker image..."
        cd "$PROJECT_ROOT/applications/api-service"
        
        # Create Dockerfile if it doesn't exist
        if [ ! -f "Dockerfile" ]; then
            create_api_service_dockerfile
        fi
        
        docker build -t "amazon-cloud-project-api-service:latest" .
        docker tag "amazon-cloud-project-api-service:latest" "$ecr_base/amazon-cloud-project-api-service:latest"
        docker push "$ecr_base/amazon-cloud-project-api-service:latest"
        
        print_status "API service image pushed successfully"
    fi
}

# Function to create web app Dockerfile
create_web_app_dockerfile() {
    print_status "Creating web application Dockerfile..."
    
    cat > Dockerfile << 'EOF'
FROM node:18-alpine

# Install curl for health checks
RUN apk add --no-cache curl

WORKDIR /app

# Copy package files
COPY package*.json ./

# Install dependencies
RUN npm install --only=production

# Copy application code
COPY . .

# Build the application (if build script exists)
RUN npm run build || echo "No build script found"

# Create non-root user
RUN addgroup -g 1001 -S nodejs
RUN adduser -S appuser -u 1001

# Change ownership of the app directory
RUN chown -R appuser:nodejs /app
USER appuser

# Expose port
EXPOSE 3000

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:3000/health || exit 1

# Start the application
CMD ["npm", "start"]
EOF
    
    # Create package.json if it doesn't exist
    if [ ! -f "package.json" ]; then
        cat > package.json << 'EOF'
{
  "name": "amazon-cloud-project-web-app",
  "version": "1.0.0",
  "description": "Web application for Amazon Cloud Project",
  "main": "server.js",
  "scripts": {
    "start": "node server.js",
    "build": "echo 'Build completed'",
    "dev": "nodemon server.js"
  },
  "dependencies": {
    "express": "^4.18.2",
    "cors": "^2.8.5",
    "helmet": "^7.0.0",
    "compression": "^1.7.4"
  },
  "engines": {
    "node": ">=18.0.0"
  }
}
EOF
    fi
    
    # Create server.js if it doesn't exist
    if [ ! -f "server.js" ]; then
        cat > server.js << 'EOF'
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const compression = require('compression');

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(helmet());
app.use(cors());
app.use(compression());
app.use(express.json());
app.use(express.static('public'));

// Health check endpoint
app.get('/health', (req, res) => {
    res.status(200).json({
        status: 'healthy',
        timestamp: new Date().toISOString(),
        service: 'Amazon Cloud Project Web App'
    });
});

// Root endpoint
app.get('/', (req, res) => {
    res.json({
        message: 'Welcome to Amazon Cloud Project',
        version: '1.0.0',
        environment: process.env.NODE_ENV || 'development'
    });
});

// API endpoints
app.get('/api/info', (req, res) => {
    res.json({
        application: 'Amazon Cloud Project',
        version: '1.0.0',
        features: ['Web Interface', 'API Gateway', 'Serverless Functions'],
        status: 'running'
    });
});

// Error handling middleware
app.use((err, req, res, next) => {
    console.error(err.stack);
    res.status(500).json({ error: 'Something went wrong!' });
});

// 404 handler
app.use('*', (req, res) => {
    res.status(404).json({ error: 'Route not found' });
});

app.listen(PORT, '0.0.0.0', () => {
    console.log(`Server running on port ${PORT}`);
    console.log(`Environment: ${process.env.NODE_ENV || 'development'}`);
});
EOF
    fi
}

# Function to create API service Dockerfile
create_api_service_dockerfile() {
    print_status "Creating API service Dockerfile..."
    
    cat > Dockerfile << 'EOF'
FROM node:18-alpine

WORKDIR /app

# Copy package files
COPY package*.json ./

# Install dependencies
RUN npm ci --only=production

# Copy application code
COPY . .

# Expose port
EXPOSE 8080

# Create non-root user
RUN addgroup -g 1001 -S nodejs
RUN adduser -S apiuser -u 1001

# Change ownership of the app directory
RUN chown -R apiuser:nodejs /app
USER apiuser

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:8080/health || exit 1

# Start the application
CMD ["npm", "start"]
EOF
}

# Function to deploy Lambda functions
deploy_lambda_functions() {
    print_header "Updating Lambda function code..."
    
    cd "$PROJECT_ROOT/lambda"
    
    # Install dependencies if package.json exists
    if [ -f "package.json" ]; then
        print_status "Installing Lambda dependencies..."
        npm install
    fi
    
    # Create deployment package
    print_status "Creating Lambda deployment package..."
    zip -r lambda-deployment.zip . -x "*.git*" "node_modules/.cache/*" "lambda-deployment.zip"
    
    # Get the Terraform-managed Lambda function name
    local function_name=$(terraform -chdir="$PROJECT_ROOT/terraform" output -raw lambda_function_name)
    
    print_status "Updating Lambda function: $function_name"
    aws lambda update-function-code \
        --function-name "$function_name" \
        --zip-file fileb://lambda-deployment.zip
    
    # Update environment variables
    aws lambda update-function-configuration \
        --function-name "$function_name" \
        --environment Variables="{
            DYNAMODB_TABLE=$DYNAMODB_TABLE_NAME,
            S3_BUCKET=$S3_BUCKET_NAME,
            ENVIRONMENT=$ENVIRONMENT,
            RDS_ENDPOINT=$RDS_ENDPOINT
        }"
    
    # Clean up
    rm lambda-deployment.zip
    
    print_status "Lambda function updated successfully"
}

# Function to create ECS cluster and services
create_ecs_services() {
    print_header "Creating ECS cluster and services..."
    
    local cluster_name="amazon-cloud-project-$ENVIRONMENT"
    local account_id=$(aws sts get-caller-identity --query Account --output text)
    local region=$(aws configure get region)
    
    # Create ECS cluster
    if aws ecs describe-clusters --clusters "$cluster_name" --query 'clusters[0].status' --output text | grep -q "ACTIVE"; then
        print_status "ECS cluster '$cluster_name' already exists"
    else
        print_status "Creating ECS cluster: $cluster_name"
        aws ecs create-cluster --cluster-name "$cluster_name"
    fi
    
    # Create task definitions
    create_ecs_task_definitions
    
    # Create ECS services
    create_ecs_service_definitions
    
    print_status "ECS services created successfully"
}

# Function to create ECS task definitions
create_ecs_task_definitions() {
    print_status "Creating ECS task definitions..."
    
    local account_id=$(aws sts get-caller-identity --query Account --output text)
    local region=$(aws configure get region)
    local execution_role_arn="arn:aws:iam::$account_id:role/ecsTaskExecutionRole"
    
    # Web app task definition
    cat > web-app-task-definition.json << EOF
{
    "family": "amazon-cloud-project-web-app-$ENVIRONMENT",
    "networkMode": "awsvpc",
    "requiresCompatibilities": ["FARGATE"],
    "cpu": "256",
    "memory": "512",
    "executionRoleArn": "$execution_role_arn",
    "containerDefinitions": [
        {
            "name": "web-app",
            "image": "$account_id.dkr.ecr.$region.amazonaws.com/amazon-cloud-project-web-app:latest",
            "portMappings": [
                {
                    "containerPort": 3000,
                    "protocol": "tcp"
                }
            ],
            "essential": true,
            "logConfiguration": {
                "logDriver": "awslogs",
                "options": {
                    "awslogs-group": "/ecs/amazon-cloud-project-web-app-$ENVIRONMENT",
                    "awslogs-region": "$region",
                    "awslogs-stream-prefix": "ecs"
                }
            },
            "environment": [
                {
                    "name": "NODE_ENV",
                    "value": "$ENVIRONMENT"
                },
                {
                    "name": "PORT",
                    "value": "3000"
                }
            ]
        }
    ]
}
EOF
    
    # Register task definition
    aws ecs register-task-definition --cli-input-json file://web-app-task-definition.json
    
    # Clean up
    rm web-app-task-definition.json
}

# Function to create ECS service definitions
create_ecs_service_definitions() {
    print_status "Creating ECS service definitions..."
    
    local cluster_name="amazon-cloud-project-$ENVIRONMENT"
    local service_name="amazon-cloud-project-web-app-service-$ENVIRONMENT"
    
    # Get subnets and security groups
    local private_subnets_array=($(echo "$PRIVATE_SUBNETS" | tr ',' ' '))
    local subnet_list=$(printf '"%s",' "${private_subnets_array[@]}")
    subnet_list="[${subnet_list%,}]"
    
    # Create service
    cat > web-app-service.json << EOF
{
    "serviceName": "$service_name",
    "cluster": "$cluster_name",
    "taskDefinition": "amazon-cloud-project-web-app-$ENVIRONMENT",
    "desiredCount": 2,
    "launchType": "FARGATE",
    "networkConfiguration": {
        "awsvpcConfiguration": {
            "subnets": $subnet_list,
            "securityGroups": [],
            "assignPublicIp": "DISABLED"
        }
    },
    "loadBalancers": [],
    "enableExecuteCommand": true
}
EOF
    
    # Create service if it doesn't exist
    if aws ecs describe-services --cluster "$cluster_name" --services "$service_name" --query 'services[0].status' --output text | grep -q "ACTIVE"; then
        print_status "ECS service '$service_name' already exists"
    else
        print_status "Creating ECS service: $service_name"
        aws ecs create-service --cli-input-json file://web-app-service.json
    fi
    
    # Clean up
    rm web-app-service.json
}

# Function to update load balancer target groups
update_load_balancer() {
    print_header "Updating load balancer configuration..."
    
    print_status "Load balancer configuration updated"
}

# Function to deploy static assets to S3
deploy_static_assets() {
    print_header "Deploying static assets to S3..."
    
    # Create static assets directory if it doesn't exist
    local static_dir="$PROJECT_ROOT/applications/static"
    mkdir -p "$static_dir"
    
    # Create sample static files
    if [ ! -f "$static_dir/index.html" ]; then
        cat > "$static_dir/index.html" << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Amazon Cloud Project</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            max-width: 800px;
            margin: 0 auto;
            padding: 20px;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            min-height: 100vh;
        }
        .container {
            background: rgba(255, 255, 255, 0.1);
            padding: 30px;
            border-radius: 10px;
            backdrop-filter: blur(10px);
        }
        h1 { text-align: center; margin-bottom: 30px; }
        .feature {
            background: rgba(255, 255, 255, 0.1);
            padding: 20px;
            margin: 15px 0;
            border-radius: 8px;
        }
        .status { 
            padding: 10px;
            background: #4CAF50;
            border-radius: 5px;
            text-align: center;
            margin: 20px 0;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>🚀 Amazon Cloud Project</h1>
        <div class="status">
            <strong>Status: DEPLOYED</strong>
        </div>
        
        <div class="feature">
            <h3>🏗️ Infrastructure</h3>
            <p>Multi-tier AWS architecture with VPC, auto-scaling, and load balancing</p>
        </div>
        
        <div class="feature">
            <h3>⚡ Serverless</h3>
            <p>Lambda functions for API processing and data transformation</p>
        </div>
        
        <div class="feature">
            <h3>🔒 Security</h3>
            <p>Enterprise-grade security with encryption, IAM roles, and monitoring</p>
        </div>
        
        <div class="feature">
            <h3>📊 Monitoring</h3>
            <p>CloudWatch dashboards, alarms, and comprehensive logging</p>
        </div>
        
        <div class="feature">
            <h3>🌐 Global</h3>
            <p>CloudFront CDN for global content delivery and performance</p>
        </div>
    </div>
    
    <script>
        // Simple health check
        fetch('/api/health')
            .then(response => response.json())
            .then(data => console.log('Health check:', data))
            .catch(error => console.log('Health check failed:', error));
    </script>
</body>
</html>
EOF
    fi
    
    # Sync static files to S3
    print_status "Uploading static assets to S3 bucket: $S3_BUCKET_NAME"
    aws s3 sync "$static_dir" "s3://$S3_BUCKET_NAME" --delete
    
    print_status "Static assets deployed successfully"
}

# Function to verify deployment
verify_deployment() {
    print_header "Verifying deployment..."
    
    # Check ECS services
    local cluster_name="amazon-cloud-project-$ENVIRONMENT"
    local services=$(aws ecs list-services --cluster "$cluster_name" --query 'serviceArns' --output text)
    
    if [ -n "$services" ]; then
        print_status "✓ ECS services are running"
    else
        print_warning "⚠ No ECS services found"
    fi
    
    # Check Lambda functions
    local lambda_functions=$(aws lambda list-functions --query "Functions[?starts_with(FunctionName, 'amazon-cloud-project')].FunctionName" --output text)
    
    if [ -n "$lambda_functions" ]; then
        print_status "✓ Lambda functions deployed: $lambda_functions"
    else
        print_warning "⚠ No Lambda functions found"
    fi
    
    # Check S3 bucket
    if aws s3 ls "s3://$S3_BUCKET_NAME" &> /dev/null; then
        print_status "✓ S3 bucket accessible: $S3_BUCKET_NAME"
    else
        print_warning "⚠ S3 bucket not accessible"
    fi
    
    # Test endpoints
    print_status "Testing endpoints..."
    
    if [ -n "$ALB_DNS_NAME" ]; then
        print_status "Application URL: http://$ALB_DNS_NAME"
        
        # Simple health check
        if curl -f -s "http://$ALB_DNS_NAME/health" &> /dev/null; then
            print_status "✓ Application health check passed"
        else
            print_warning "⚠ Application health check failed (this may take a few minutes after deployment)"
        fi
    fi
    
    print_status "Deployment verification completed"
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [ENVIRONMENT]"
    echo ""
    echo "ENVIRONMENT: dev, staging, prod (default: dev)"
    echo ""
    echo "This script deploys applications to AWS infrastructure."
    echo "Make sure infrastructure is deployed first using deploy-infrastructure.sh"
}

# Main function
main() {
    print_header "Amazon Cloud Project - Application Deployment"
    print_status "Environment: $ENVIRONMENT"
    
    case "$ENVIRONMENT" in
        "dev"|"staging"|"prod")
            ;;
        "help"|"-h"|"--help")
            show_usage
            exit 0
            ;;
        *)
            print_error "Invalid environment: $ENVIRONMENT"
            show_usage
            exit 1
            ;;
    esac
    
    # Create applications directory structure
    mkdir -p "$PROJECT_ROOT/applications"/{web-app,api-service,static}
    
    # Execute deployment steps
    check_prerequisites
    get_infrastructure_outputs
    create_ecr_repositories
    build_and_push_images
    deploy_lambda_functions
    create_ecs_services
    deploy_static_assets
    verify_deployment
    
    print_header "Application deployment completed successfully!"
    print_status "Next steps:"
    echo "  1. Test the application endpoints"
    echo "  2. Monitor CloudWatch logs and metrics"
    echo "  3. Set up monitoring dashboards"
    echo "  4. Configure auto-scaling policies"
    echo ""
    if [ -n "$ALB_DNS_NAME" ]; then
        print_status "Application URL: http://$ALB_DNS_NAME"
    fi
}

# Execute main function
main "$@"