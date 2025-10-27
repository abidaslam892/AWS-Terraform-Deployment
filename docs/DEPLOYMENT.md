# Amazon Cloud Project - Deployment Guide

## Overview

This guide provides comprehensive instructions for deploying the Amazon Cloud Project infrastructure and applications on AWS. The project showcases enterprise-grade cloud architecture with Infrastructure as Code (IaC) using both Terraform and CloudFormation.

## Prerequisites

Before starting the deployment, ensure you have:

1. **AWS Account** with administrative permissions
2. **AWS CLI** installed and configured
3. **Terraform** (>= 1.0) installed
4. **Docker** installed (for containerized applications)
5. **Node.js** (>= 18.0) for Lambda functions
6. **Git** for version control

## Quick Start

### 1. Environment Setup

First, set up your AWS environment:

```bash
# Clone the repository
git clone <repository-url>
cd Amazon-Cloud-Project

# Setup AWS environment and credentials
./scripts/setup-aws-environment.sh
```

This script will:
- Install AWS CLI and Terraform (if not present)
- Configure AWS credentials
- Create project-specific AWS profile
- Verify required permissions
- Generate environment variables
- Create development SSL certificates

### 2. Infrastructure Deployment

Deploy the core AWS infrastructure:

```bash
# Deploy development environment
./scripts/deploy-infrastructure.sh dev setup

# Deploy staging environment
./scripts/deploy-infrastructure.sh staging apply

# Deploy production environment
./scripts/deploy-infrastructure.sh prod apply
```

### 3. Application Deployment

Deploy applications and services:

```bash
# Deploy applications
./scripts/deploy-applications.sh

# Verify deployment
./scripts/verify-deployment.sh
```

## Detailed Deployment Steps

### Step 1: AWS Account Preparation

1. **Create AWS Account**: If you don't have one, create an AWS account at https://aws.amazon.com/
2. **Create IAM User**: Create an IAM user with programmatic access
3. **Attach Policies**: Attach the following managed policies:
   - `PowerUserAccess` (for development)
   - `IAMFullAccess` (for role creation)
   - Or create a custom policy with required permissions

### Step 2: Local Environment Setup

1. **Install Dependencies**:
   ```bash
   # On Ubuntu/Debian
   sudo apt update
   sudo apt install -y curl unzip wget
   
   # On macOS (using Homebrew)
   brew install curl wget
   ```

2. **Run Setup Script**:
   ```bash
   ./scripts/setup-aws-environment.sh
   ```

3. **Verify Installation**:
   ```bash
   aws --version
   terraform --version
   aws sts get-caller-identity
   ```

### Step 3: Infrastructure Deployment with Terraform

1. **Initialize Terraform Backend**:
   ```bash
   cd terraform
   terraform init
   ```

2. **Create terraform.tfvars**:
   ```bash
   # Copy example variables
   cp terraform.tfvars.example terraform.tfvars
   
   # Edit with your specific values
   nano terraform.tfvars
   ```

3. **Plan Deployment**:
   ```bash
   terraform plan -out=tfplan
   ```

4. **Apply Infrastructure**:
   ```bash
   terraform apply tfplan
   ```

### Step 4: Alternative CloudFormation Deployment

If you prefer CloudFormation over Terraform:

1. **Deploy with CloudFormation**:
   ```bash
   aws cloudformation create-stack \
     --stack-name amazon-cloud-project-dev \
     --template-body file://cloudformation/infrastructure.yaml \
     --parameters ParameterKey=Environment,ParameterValue=dev \
                  ParameterKey=DBPassword,ParameterValue=YourSecurePassword123 \
     --capabilities CAPABILITY_IAM
   ```

2. **Monitor Stack Creation**:
   ```bash
   aws cloudformation describe-stacks \
     --stack-name amazon-cloud-project-dev \
     --query 'Stacks[0].StackStatus'
   ```

### Step 5: Lambda Function Deployment

1. **Prepare Lambda Package**:
   ```bash
   cd lambda
   npm install
   zip -r lambda-deployment.zip .
   ```

2. **Deploy Lambda Function**:
   ```bash
   aws lambda create-function \
     --function-name amazon-cloud-project-api \
     --runtime nodejs18.x \
     --role arn:aws:iam::ACCOUNT-ID:role/amazon-cloud-project-lambda-role \
     --handler api-handler.handler \
     --zip-file fileb://lambda-deployment.zip
   ```

### Step 6: Application Deployment

1. **Deploy Web Application**:
   ```bash
   cd applications/web-app
   docker build -t amazon-cloud-project-web .
   docker tag amazon-cloud-project-web:latest ACCOUNT-ID.dkr.ecr.us-east-1.amazonaws.com/amazon-cloud-project-web:latest
   docker push ACCOUNT-ID.dkr.ecr.us-east-1.amazonaws.com/amazon-cloud-project-web:latest
   ```

2. **Update ECS Service**:
   ```bash
   aws ecs update-service \
     --cluster amazon-cloud-project-cluster \
     --service amazon-cloud-project-web-service \
     --force-new-deployment
   ```

## Environment-Specific Configurations

### Development Environment

- **Resources**: Minimal instance sizes (t3.micro, t3.small)
- **High Availability**: Single AZ deployment
- **Backup**: 7-day retention
- **Monitoring**: Basic CloudWatch metrics
- **Cost**: Optimized for development

```bash
./scripts/deploy-infrastructure.sh dev apply
```

### Staging Environment

- **Resources**: Production-like sizing (t3.medium, t3.large)
- **High Availability**: Multi-AZ deployment
- **Backup**: 15-day retention
- **Monitoring**: Enhanced monitoring
- **Cost**: Balanced performance and cost

```bash
./scripts/deploy-infrastructure.sh staging apply
```

### Production Environment

- **Resources**: Optimized sizing (t3.large, t3.xlarge)
- **High Availability**: Multi-AZ with auto-scaling
- **Backup**: 30-day retention
- **Monitoring**: Full monitoring and alerting
- **Cost**: Performance optimized

```bash
./scripts/deploy-infrastructure.sh prod apply
```

## Deployment Verification

### 1. Infrastructure Verification

```bash
# Check VPC and subnets
aws ec2 describe-vpcs --filters "Name=tag:Project,Values=amazon-cloud-project"

# Check EC2 instances
aws ec2 describe-instances --filters "Name=tag:Project,Values=amazon-cloud-project"

# Check RDS database
aws rds describe-db-instances --db-instance-identifier amazon-cloud-project-dev-database

# Check S3 buckets
aws s3 ls | grep amazon-cloud-project

# Check Load Balancer
aws elbv2 describe-load-balancers --names amazon-cloud-project-dev-alb
```

### 2. Application Verification

```bash
# Check ECS services
aws ecs describe-services --cluster amazon-cloud-project-cluster

# Check Lambda functions
aws lambda list-functions --query 'Functions[?starts_with(FunctionName, `amazon-cloud-project`)]'

# Check API Gateway
aws apigateway get-rest-apis --query 'items[?name==`amazon-cloud-project-api`]'
```

### 3. Connectivity Tests

```bash
# Test Load Balancer endpoint
curl -I http://amazon-cloud-project-dev-alb-123456789.us-east-1.elb.amazonaws.com

# Test API Gateway endpoint
curl https://api-id.execute-api.us-east-1.amazonaws.com/dev/health

# Test database connectivity (from bastion host)
psql -h database-endpoint -U dbadmin -d cloudprojectdb
```

## Monitoring and Logging

### CloudWatch Dashboards

After deployment, access monitoring dashboards:

1. **Infrastructure Dashboard**: EC2, RDS, and networking metrics
2. **Application Dashboard**: Application performance and errors
3. **Cost Dashboard**: Resource usage and cost tracking

### Log Groups

Monitor application logs in CloudWatch:
- `/aws/lambda/amazon-cloud-project-api`
- `/aws/ecs/amazon-cloud-project-web`
- `/aws/rds/instance/amazon-cloud-project-dev-database/error`

## Troubleshooting

### Common Issues

1. **Terraform State Lock**:
   ```bash
   # Force unlock if needed
   terraform force-unlock LOCK_ID
   ```

2. **AWS CLI Permission Issues**:
   ```bash
   # Verify credentials
   aws sts get-caller-identity
   aws iam get-user
   ```

3. **Resource Limits**:
   ```bash
   # Check service quotas
   aws service-quotas list-service-quotas --service-code ec2
   ```

4. **Network Connectivity**:
   ```bash
   # Check security groups
   aws ec2 describe-security-groups --group-names amazon-cloud-project-dev-web-sg
   ```

### Debugging Steps

1. **Check CloudFormation Events**:
   ```bash
   aws cloudformation describe-stack-events --stack-name amazon-cloud-project-dev
   ```

2. **Review CloudWatch Logs**:
   ```bash
   aws logs describe-log-groups --log-group-name-prefix /aws/lambda/amazon-cloud-project
   ```

3. **Verify Resource Tags**:
   ```bash
   aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=amazon-cloud-project
   ```

## Cleanup and Destruction

### Development Environment Cleanup

```bash
# Destroy Terraform resources
cd terraform
terraform destroy -auto-approve

# Or use the script
./scripts/deploy-infrastructure.sh dev destroy
```

### Complete Cleanup

```bash
# Delete CloudFormation stack
aws cloudformation delete-stack --stack-name amazon-cloud-project-dev

# Clean up S3 buckets (delete objects first)
aws s3 rm s3://bucket-name --recursive
aws s3 rb s3://bucket-name

# Delete ECR repositories
aws ecr delete-repository --repository-name amazon-cloud-project-web --force
```

## Cost Optimization

### Development Cost Reduction

1. **Use Spot Instances**: Enable spot instances for development
2. **Schedule Resources**: Stop non-production resources during off-hours
3. **Right-size Resources**: Use appropriate instance types
4. **Enable S3 Lifecycle**: Automatic data archival

### Monitoring Costs

```bash
# Get cost and usage
aws ce get-cost-and-usage \
  --time-period Start=2023-10-01,End=2023-10-31 \
  --granularity MONTHLY \
  --metrics BlendedCost \
  --group-by Type=DIMENSION,Key=SERVICE
```

## Security Best Practices

### 1. IAM Security

- Use IAM roles instead of access keys where possible
- Implement least privilege access
- Enable MFA for sensitive operations
- Regularly rotate access keys

### 2. Network Security

- Use private subnets for application and database tiers
- Implement security groups with minimal required access
- Enable VPC Flow Logs for network monitoring
- Use NAT Gateways for outbound internet access

### 3. Data Security

- Enable encryption at rest for all data stores
- Use SSL/TLS for data in transit
- Implement proper backup and retention policies
- Enable CloudTrail for audit logging

## Support and Maintenance

### Regular Maintenance Tasks

1. **Security Updates**: Regularly update AMIs and container images
2. **Backup Verification**: Test restore procedures monthly
3. **Cost Review**: Monthly cost analysis and optimization
4. **Performance Monitoring**: Review performance metrics weekly

### Getting Help

- Review AWS documentation: https://docs.aws.amazon.com/
- Check AWS forums: https://forums.aws.amazon.com/
- AWS Support (if you have a support plan)
- Project documentation in the `docs/` directory

This deployment guide should help you successfully deploy and manage the Amazon Cloud Project infrastructure. Remember to customize the configurations based on your specific requirements and always follow AWS best practices for security and cost optimization.