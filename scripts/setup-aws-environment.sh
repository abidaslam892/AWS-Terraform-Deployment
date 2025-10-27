#!/bin/bash

# Amazon Cloud Project - Environment Setup Script
# Sets up AWS environment with proper credentials and configurations

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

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
    echo -e "${BLUE}[SETUP]${NC} $1"
}

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to install AWS CLI
install_aws_cli() {
    print_header "Installing AWS CLI..."
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        # Linux installation
        curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
        unzip awscliv2.zip
        sudo ./aws/install
        rm -rf aws awscliv2.zip
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS installation
        curl "https://awscli.amazonaws.com/AWSCLIV2.pkg" -o "AWSCLIV2.pkg"
        sudo installer -pkg AWSCLIV2.pkg -target /
        rm AWSCLIV2.pkg
    else
        print_error "Unsupported operating system for automatic AWS CLI installation"
        print_status "Please install AWS CLI manually from: https://aws.amazon.com/cli/"
        exit 1
    fi
    
    print_status "AWS CLI installed successfully!"
}

# Function to install Terraform
install_terraform() {
    print_header "Installing Terraform..."
    
    local terraform_version="1.6.2"
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        # Linux installation
        wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
        echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
        sudo apt update && sudo apt install terraform
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS installation
        if command_exists brew; then
            brew tap hashicorp/tap
            brew install hashicorp/tap/terraform
        else
            print_error "Homebrew not found. Installing manually..."
            curl -fsSL "https://releases.hashicorp.com/terraform/${terraform_version}/terraform_${terraform_version}_darwin_amd64.zip" -o terraform.zip
            unzip terraform.zip
            sudo mv terraform /usr/local/bin/
            rm terraform.zip
        fi
    else
        print_error "Unsupported operating system for automatic Terraform installation"
        print_status "Please install Terraform manually from: https://www.terraform.io/downloads"
        exit 1
    fi
    
    print_status "Terraform installed successfully!"
}

# Function to configure AWS credentials
configure_aws_credentials() {
    print_header "Configuring AWS credentials..."
    
    if aws sts get-caller-identity >/dev/null 2>&1; then
        print_status "AWS credentials already configured!"
        aws sts get-caller-identity
        
        print_warning "Do you want to reconfigure AWS credentials? (y/n)"
        read -r response
        if [ "$response" != "y" ] && [ "$response" != "Y" ]; then
            return 0
        fi
    fi
    
    print_status "Please provide your AWS credentials:"
    
    # Get AWS credentials from user
    read -p "AWS Access Key ID: " aws_access_key_id
    read -s -p "AWS Secret Access Key: " aws_secret_access_key
    echo
    read -p "Default region (default: us-east-1): " aws_region
    aws_region=${aws_region:-us-east-1}
    read -p "Default output format (default: json): " aws_output_format
    aws_output_format=${aws_output_format:-json}
    
    # Configure AWS CLI
    aws configure set aws_access_key_id "$aws_access_key_id"
    aws configure set aws_secret_access_key "$aws_secret_access_key"
    aws configure set default.region "$aws_region"
    aws configure set default.output "$aws_output_format"
    
    # Test the configuration
    if aws sts get-caller-identity >/dev/null 2>&1; then
        print_status "AWS credentials configured successfully!"
        aws sts get-caller-identity
    else
        print_error "Failed to configure AWS credentials. Please check your access keys."
        exit 1
    fi
}

# Function to create AWS profile for the project
create_aws_profile() {
    print_header "Creating AWS profile for Amazon Cloud Project..."
    
    local profile_name="amazon-cloud-project"
    
    print_status "Creating AWS profile: $profile_name"
    
    # Check if profile already exists
    if aws configure list-profiles | grep -q "$profile_name"; then
        print_warning "Profile '$profile_name' already exists. Do you want to update it? (y/n)"
        read -r response
        if [ "$response" != "y" ] && [ "$response" != "Y" ]; then
            return 0
        fi
    fi
    
    # Get profile-specific credentials
    print_status "Enter credentials for the '$profile_name' profile:"
    read -p "AWS Access Key ID: " profile_access_key_id
    read -s -p "AWS Secret Access Key: " profile_secret_access_key
    echo
    read -p "Region (default: us-east-1): " profile_region
    profile_region=${profile_region:-us-east-1}
    
    # Configure the profile
    aws configure set aws_access_key_id "$profile_access_key_id" --profile "$profile_name"
    aws configure set aws_secret_access_key "$profile_secret_access_key" --profile "$profile_name"
    aws configure set default.region "$profile_region" --profile "$profile_name"
    aws configure set default.output "json" --profile "$profile_name"
    
    # Test the profile
    if aws sts get-caller-identity --profile "$profile_name" >/dev/null 2>&1; then
        print_status "AWS profile '$profile_name' created successfully!"
        aws sts get-caller-identity --profile "$profile_name"
    else
        print_error "Failed to create AWS profile. Please check your credentials."
        exit 1
    fi
    
    # Set environment variable for the profile
    echo "export AWS_PROFILE=$profile_name" >> ~/.bashrc
    echo "export AWS_PROFILE=$profile_name" >> ~/.zshrc 2>/dev/null || true
    
    print_status "AWS profile '$profile_name' is now set as default in your shell configuration."
}

# Function to verify AWS permissions
verify_aws_permissions() {
    print_header "Verifying AWS permissions..."
    
    local required_services=("ec2" "s3" "rds" "lambda" "iam" "cloudformation" "dynamodb")
    local missing_permissions=()
    
    for service in "${required_services[@]}"; do
        case $service in
            "ec2")
                if ! aws ec2 describe-regions --region us-east-1 >/dev/null 2>&1; then
                    missing_permissions+=("EC2")
                fi
                ;;
            "s3")
                if ! aws s3 ls >/dev/null 2>&1; then
                    missing_permissions+=("S3")
                fi
                ;;
            "rds")
                if ! aws rds describe-db-instances --region us-east-1 >/dev/null 2>&1; then
                    missing_permissions+=("RDS")
                fi
                ;;
            "lambda")
                if ! aws lambda list-functions --region us-east-1 >/dev/null 2>&1; then
                    missing_permissions+=("Lambda")
                fi
                ;;
            "iam")
                if ! aws iam list-roles >/dev/null 2>&1; then
                    missing_permissions+=("IAM")
                fi
                ;;
            "cloudformation")
                if ! aws cloudformation describe-stacks --region us-east-1 >/dev/null 2>&1; then
                    missing_permissions+=("CloudFormation")
                fi
                ;;
            "dynamodb")
                if ! aws dynamodb list-tables --region us-east-1 >/dev/null 2>&1; then
                    missing_permissions+=("DynamoDB")
                fi
                ;;
        esac
    done
    
    if [ ${#missing_permissions[@]} -eq 0 ]; then
        print_status "All required AWS permissions are available!"
    else
        print_warning "Missing permissions for: ${missing_permissions[*]}"
        print_status "Your AWS user/role needs permissions for these services to deploy the infrastructure."
    fi
}

# Function to setup project environment variables
setup_environment_variables() {
    print_header "Setting up project environment variables..."
    
    local env_file="$(dirname "$0")/../.env"
    
    cat > "$env_file" << EOF
# Amazon Cloud Project Environment Variables
# Generated on $(date)

# AWS Configuration
AWS_REGION=us-east-1
AWS_PROFILE=amazon-cloud-project

# Project Configuration
PROJECT_NAME=amazon-cloud-project
ENVIRONMENT=dev

# Terraform Configuration
TF_VAR_environment=dev
TF_VAR_project_name=amazon-cloud-project
TF_VAR_aws_region=us-east-1

# Application Configuration
NODE_ENV=development
PORT=3000

# Database Configuration (will be populated after deployment)
DB_HOST=
DB_NAME=cloudprojectdb
DB_USER=dbadmin
DB_PASSWORD=

# S3 Configuration (will be populated after deployment)
S3_BUCKET_NAME=

# DynamoDB Configuration (will be populated after deployment)
DYNAMODB_TABLE_NAME=

# Monitoring Configuration
ENABLE_CLOUDWATCH=true
LOG_LEVEL=info
EOF
    
    print_status "Environment variables file created: $env_file"
    print_warning "Some variables will be populated automatically after infrastructure deployment."
}

# Function to create development certificates
create_dev_certificates() {
    print_header "Creating development SSL certificates..."
    
    local cert_dir="$(dirname "$0")/../certificates"
    mkdir -p "$cert_dir"
    
    # Generate private key
    openssl genrsa -out "$cert_dir/private-key.pem" 2048
    
    # Generate certificate signing request
    openssl req -new -key "$cert_dir/private-key.pem" -out "$cert_dir/cert-request.csr" -subj "/C=US/ST=CA/L=San Francisco/O=Amazon Cloud Project/CN=localhost"
    
    # Generate self-signed certificate
    openssl x509 -req -in "$cert_dir/cert-request.csr" -signkey "$cert_dir/private-key.pem" -out "$cert_dir/certificate.pem" -days 365
    
    # Clean up CSR file
    rm "$cert_dir/cert-request.csr"
    
    print_status "Development SSL certificates created in: $cert_dir"
}

# Main setup function
main() {
    print_header "Amazon Cloud Project - AWS Environment Setup"
    
    # Check if running with proper permissions
    if [[ $EUID -eq 0 ]]; then
        print_error "This script should not be run as root"
        exit 1
    fi
    
    # Install AWS CLI if not present
    if ! command_exists aws; then
        install_aws_cli
    else
        print_status "AWS CLI is already installed: $(aws --version)"
    fi
    
    # Install Terraform if not present
    if ! command_exists terraform; then
        install_terraform
    else
        print_status "Terraform is already installed: $(terraform version | head -n1)"
    fi
    
    # Configure AWS credentials
    configure_aws_credentials
    
    # Create project-specific AWS profile
    create_aws_profile
    
    # Verify AWS permissions
    verify_aws_permissions
    
    # Setup environment variables
    setup_environment_variables
    
    # Create development certificates
    create_dev_certificates
    
    print_header "Setup completed successfully!"
    print_status "Next steps:"
    echo "  1. Review the generated .env file and update any necessary values"
    echo "  2. Run './scripts/deploy-infrastructure.sh dev setup' to deploy infrastructure"
    echo "  3. Run './scripts/deploy-applications.sh' to deploy applications"
    echo ""
    print_status "Happy coding!"
}

# Execute main function
main "$@"