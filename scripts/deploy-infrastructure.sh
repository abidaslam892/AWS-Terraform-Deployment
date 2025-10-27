#!/bin/bash

# Amazon Cloud Project - Infrastructure Deployment Script
# This script automates the deployment of AWS infrastructure using Terraform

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
TERRAFORM_DIR="$PROJECT_ROOT/terraform"
ENVIRONMENT="${1:-dev}"
ACTION="${2:-plan}"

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
    print_header "Checking prerequisites..."
    
    # Check if AWS CLI is installed and configured
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    # Check if Terraform is installed
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed. Please install it first."
        exit 1
    fi
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials not configured. Run 'aws configure' first."
        exit 1
    fi
    
    # Check if Terraform directory exists
    if [ ! -d "$TERRAFORM_DIR" ]; then
        print_error "Terraform directory not found: $TERRAFORM_DIR"
        exit 1
    fi
    
    print_status "Prerequisites check passed!"
}

# Function to setup Terraform backend
setup_terraform_backend() {
    print_header "Setting up Terraform backend..."
    
    local bucket_name="amazon-cloud-project-terraform-state-$(openssl rand -hex 4)"
    local dynamodb_table="terraform-state-lock"
    local region="us-east-1"
    
    # Create S3 bucket for Terraform state
    print_status "Creating S3 bucket for Terraform state: $bucket_name"
    aws s3api create-bucket \
        --bucket "$bucket_name" \
        --region "$region" || {
        print_warning "Bucket might already exist or creation failed"
    }
    
    # Enable versioning on the bucket
    aws s3api put-bucket-versioning \
        --bucket "$bucket_name" \
        --versioning-configuration Status=Enabled
    
    # Enable encryption on the bucket
    aws s3api put-bucket-encryption \
        --bucket "$bucket_name" \
        --server-side-encryption-configuration '{
            "Rules": [
                {
                    "ApplyServerSideEncryptionByDefault": {
                        "SSEAlgorithm": "AES256"
                    }
                }
            ]
        }'
    
    # Create DynamoDB table for state locking
    print_status "Creating DynamoDB table for state locking: $dynamodb_table"
    aws dynamodb create-table \
        --table-name "$dynamodb_table" \
        --attribute-definitions AttributeName=LockID,AttributeType=S \
        --key-schema AttributeName=LockID,KeyType=HASH \
        --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5 \
        --region "$region" || {
        print_warning "DynamoDB table might already exist"
    }
    
    # Update the backend configuration in main.tf
    print_status "Updating Terraform backend configuration..."
    sed -i "s/bucket = \".*\"/bucket = \"$bucket_name\"/" "$TERRAFORM_DIR/main.tf"
    
    print_status "Terraform backend setup completed!"
}

# Function to initialize Terraform
init_terraform() {
    print_header "Initializing Terraform..."
    
    cd "$TERRAFORM_DIR"
    
    # Initialize Terraform
    terraform init -upgrade
    
    # Validate Terraform configuration
    terraform validate
    
    print_status "Terraform initialization completed!"
}

# Function to create terraform.tfvars
create_tfvars() {
    print_header "Creating terraform.tfvars file..."
    
    local tfvars_file="$TERRAFORM_DIR/terraform.tfvars"
    
    # Generate a random password for the database
    local db_password=$(openssl rand -base64 16)
    
    cat > "$tfvars_file" << EOF
# Amazon Cloud Project - Terraform Variables
# Environment: $ENVIRONMENT

# General Configuration
environment = "$ENVIRONMENT"
project_name = "amazon-cloud-project"
aws_region = "us-east-1"

# VPC Configuration
vpc_cidr = "10.0.0.0/16"
public_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
private_subnet_cidrs = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
database_subnet_cidrs = ["10.0.7.0/24", "10.0.8.0/24", "10.0.9.0/24"]

# EC2 Configuration
instance_type = "$([ "$ENVIRONMENT" = "prod" ] && echo "t3.large" || echo "t3.medium")"
min_size = $([ "$ENVIRONMENT" = "prod" ] && echo "3" || echo "2")
max_size = $([ "$ENVIRONMENT" = "prod" ] && echo "15" || echo "10")
desired_capacity = $([ "$ENVIRONMENT" = "prod" ] && echo "5" || echo "3")

# Database Configuration
db_engine = "postgres"
db_engine_version = "13.13"
db_instance_class = "$([ "$ENVIRONMENT" = "prod" ] && echo "db.t3.large" || echo "db.t3.medium")"
db_name = "cloudprojectdb"
db_username = "dbadmin"
db_password = "$db_password"

# S3 Configuration
s3_bucket_name = "amazon-cloud-project-static-$(openssl rand -hex 4)"
enable_versioning = true

# Lambda Configuration
lambda_runtime = "nodejs18.x"
lambda_memory_size = $([ "$ENVIRONMENT" = "prod" ] && echo "512" || echo "256")
lambda_timeout = 30

# Monitoring Configuration
enable_detailed_monitoring = $([ "$ENVIRONMENT" = "prod" ] && echo "true" || echo "false")
log_retention_days = $([ "$ENVIRONMENT" = "prod" ] && echo "90" || echo "30")

# Security Configuration
enable_encryption = true

# Cost Optimization
enable_spot_instances = $([ "$ENVIRONMENT" = "dev" ] && echo "true" || echo "false")
backup_retention_days = $([ "$ENVIRONMENT" = "prod" ] && echo "30" || echo "7")
EOF
    
    print_status "terraform.tfvars file created with environment-specific settings"
    print_warning "Database password has been generated. Please save it securely!"
}

# Function to plan Terraform deployment
plan_terraform() {
    print_header "Planning Terraform deployment..."
    
    cd "$TERRAFORM_DIR"
    
    # Create a plan file
    terraform plan -out="tfplan-$ENVIRONMENT"
    
    print_status "Terraform plan completed! Review the plan above."
    print_warning "Run the script with 'apply' action to execute the plan."
}

# Function to apply Terraform deployment
apply_terraform() {
    print_header "Applying Terraform deployment..."
    
    cd "$TERRAFORM_DIR"
    
    # Check if plan file exists
    if [ ! -f "tfplan-$ENVIRONMENT" ]; then
        print_warning "Plan file not found. Creating a new plan..."
        terraform plan -out="tfplan-$ENVIRONMENT"
    fi
    
    # Apply the plan
    terraform apply "tfplan-$ENVIRONMENT"
    
    # Clean up plan file
    rm -f "tfplan-$ENVIRONMENT"
    
    print_status "Terraform deployment completed!"
    
    # Show outputs
    print_header "Deployment Outputs:"
    terraform output
}

# Function to destroy infrastructure
destroy_terraform() {
    print_header "Destroying Terraform infrastructure..."
    
    cd "$TERRAFORM_DIR"
    
    print_warning "This will destroy all infrastructure. Are you sure? (yes/no)"
    read -r response
    
    if [ "$response" = "yes" ]; then
        terraform destroy -auto-approve
        print_status "Infrastructure destroyed successfully!"
    else
        print_status "Destruction cancelled."
    fi
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [ENVIRONMENT] [ACTION]"
    echo ""
    echo "ENVIRONMENT: dev, staging, prod (default: dev)"
    echo "ACTION: plan, apply, destroy, setup (default: plan)"
    echo ""
    echo "Examples:"
    echo "  $0 dev plan          # Plan deployment for dev environment"
    echo "  $0 prod apply        # Apply deployment for prod environment"
    echo "  $0 staging destroy   # Destroy staging environment"
    echo "  $0 dev setup         # Setup backend and plan for dev environment"
}

# Main function
main() {
    print_header "Amazon Cloud Project - Infrastructure Deployment"
    print_status "Environment: $ENVIRONMENT"
    print_status "Action: $ACTION"
    
    case "$ACTION" in
        "setup")
            check_prerequisites
            setup_terraform_backend
            init_terraform
            create_tfvars
            plan_terraform
            ;;
        "plan")
            check_prerequisites
            init_terraform
            plan_terraform
            ;;
        "apply")
            check_prerequisites
            init_terraform
            apply_terraform
            ;;
        "destroy")
            check_prerequisites
            init_terraform
            destroy_terraform
            ;;
        "help"|"-h"|"--help")
            show_usage
            ;;
        *)
            print_error "Invalid action: $ACTION"
            show_usage
            exit 1
            ;;
    esac
}

# Execute main function
main "$@"