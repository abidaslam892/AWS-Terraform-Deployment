# 🏗️ Terraform AWS Deployment: Advanced Technical Implementation

*Demonstrating Infrastructure as Code mastery with 66 AWS resources across 10+ services*

---

## 🎯 Technical Challenge Overview

This project showcases **advanced Terraform engineering** skills by deploying a complete enterprise-grade AWS infrastructure with **66 interconnected resources** across multiple services. The focus is on **technical implementation complexity**, **cross-service dependencies**, and **Infrastructure as Code best practices**.

## 📊 Technical Metrics & Evidence

### **Resource Scale & Complexity**
- **66 Terraform-managed resources** (`terraform state list | wc -l`)
- **10+ AWS services** integrated with cross-dependencies
- **Multi-AZ deployment** across 3 availability zones
- **4-tier security architecture** with layered access controls

### **Infrastructure as Code Mastery**
```bash
# Verify complete Terraform management
terraform state list | wc -l
# Result: 66 resources

# Resource type breakdown
terraform state list | cut -d'.' -f1 | sort | uniq -c
# Result: 20+ different AWS resource types
```

## 🏗️ Technical Architecture Implementation

### **Phase 1: Network Foundation**

**VPC with DNS Resolution:**
```hcl
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  
  tags = {
    Name = "${var.project_name}-${var.environment}-vpc"
  }
}
```

**Evidence Command:**
```bash
aws ec2 describe-vpcs --query 'Vpcs[?Tags[?Key==`Project`]].[VpcId,CidrBlock,EnableDnsHostnames]' --output table
```
**Result:** ✅ VPC `vpc-0d784b0e7a4860041` with DNS enabled

### **Phase 2: Multi-AZ Subnet Architecture**

**9 Subnets Across 3 Tiers:**
```hcl
# Public subnets (3 AZs)
resource "aws_subnet" "public" {
  count                   = 3
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.${count.index + 1}.0/24"
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true
}

# Private subnets (3 AZs) 
resource "aws_subnet" "private" {
  count             = 3
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.${count.index + 4}.0/24"
  availability_zone = var.availability_zones[count.index]
}

# Database subnets (3 AZs)
resource "aws_subnet" "database" {
  count             = 3
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.${count.index + 7}.0/24"
  availability_zone = var.availability_zones[count.index]
}
```

**Evidence Commands:**
```bash
# Comprehensive subnet verification by tier
echo "🌐 PUBLIC TIER:" && aws ec2 describe-subnets --query 'Subnets[?Tags[?Key==`Project`] && contains(Tags[?Key==`Name`].Value|[0], `public`)].[Tags[?Key==`Name`].Value|[0],CidrBlock,AvailabilityZone]' --output table

echo "🔒 PRIVATE TIER:" && aws ec2 describe-subnets --query 'Subnets[?Tags[?Key==`Project`] && contains(Tags[?Key==`Name`].Value|[0], `private`)].[Tags[?Key==`Name`].Value|[0],CidrBlock,AvailabilityZone]' --output table

echo "🗄️ DATABASE TIER:" && aws ec2 describe-subnets --query 'Subnets[?Tags[?Key==`Project`] && contains(Tags[?Key==`Name`].Value|[0], `database`)].[Tags[?Key==`Name`].Value|[0],CidrBlock,AvailabilityZone]' --output table

# Single command for all subnets
aws ec2 describe-subnets --query 'Subnets[?Tags[?Key==`Project` && Value==`Amazon-Cloud-Project`]].[Tags[?Key==`Name`].Value|[0],CidrBlock,AvailabilityZone]' --output table
```
**Result:** ✅ 9 subnets deployed across us-east-1a, us-east-1b, us-east-1c (3 public, 3 private, 3 database)

### **Phase 3: Security Groups with Least Privilege**

**4-Tier Security Architecture:**
```hcl
# Web tier: Internet access
resource "aws_security_group" "web" {
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# App tier: Only from web tier
resource "aws_security_group" "app" {
  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
}

# Database tier: Only from app tier
resource "aws_security_group" "database" {
  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
}
```

**Evidence Command:**
```bash
aws ec2 describe-security-groups --query 'SecurityGroups[?Tags[?Key==`Project`]].[GroupName,length(IpPermissions),length(IpPermissionsEgress)]' --output table
```
**Result:** ✅ 4 security groups with layered access controls

### **Phase 4: Auto Scaling with Launch Templates**

**Dynamic EC2 Scaling:**
```hcl
# Launch template with user data
resource "aws_launch_template" "main" {
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type
  key_name      = aws_key_pair.main.key_name
  
  vpc_security_group_ids = [aws_security_group.app.id]
  
  iam_instance_profile {
    name = aws_iam_instance_profile.ec2.name
  }
  
  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    s3_bucket_name = aws_s3_bucket.main.bucket
    dynamodb_table = aws_dynamodb_table.main.name
  }))
}

# Auto Scaling Group with health checks
resource "aws_autoscaling_group" "main" {
  vpc_zone_identifier = aws_subnet.private[*].id
  target_group_arns   = [aws_lb_target_group.main.arn]
  health_check_type   = "ELB"
  
  min_size         = 0
  max_size         = 2
  desired_capacity = 1
  
  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }
}
```

**Evidence Command:**
```bash
aws autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[?contains(AutoScalingGroupName, `amazon-cloud-project`)].[AutoScalingGroupName,LaunchTemplate.Id,MinSize,MaxSize,HealthCheckType]' --output table
```
**Result:** ✅ Auto Scaling Group with ELB health checks and launch template

### **Phase 5: RDS Multi-AZ Database**

**PostgreSQL with High Availability:**
```hcl
# Database subnet group
resource "aws_db_subnet_group" "main" {
  subnet_ids = aws_subnet.database[*].id
}

# RDS instance with Multi-AZ
resource "aws_db_instance" "main" {
  identifier     = "${var.project_name}-${var.environment}-database"
  engine         = "postgres"
  engine_version = "16.3"
  instance_class = "db.t3.micro"
  
  allocated_storage = 20
  storage_encrypted = true
  
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]
  
  multi_az = true
  
  backup_retention_period = 1
  backup_window          = "03:00-04:00"
  maintenance_window     = "sun:04:00-sun:05:00"
}
```

**Evidence Command:**
```bash
aws rds describe-db-instances --query 'DBInstances[?contains(DBInstanceIdentifier, `amazon-cloud-project`)].[DBInstanceIdentifier,DBInstanceClass,Engine,EngineVersion,MultiAZ,StorageEncrypted]' --output table
```
**Result:** ✅ PostgreSQL 16.3 with Multi-AZ and encryption

### **Phase 6: Lambda with VPC Integration**

**Serverless Functions with Network Access:**
```hcl
# Lambda function with VPC configuration
resource "aws_lambda_function" "api" {
  filename         = data.archive_file.lambda_zip.output_path
  function_name    = "${var.project_name}-${var.environment}-api"
  role            = aws_iam_role.lambda.arn
  handler         = "api-handler.handler"
  runtime         = "nodejs18.x"
  memory_size     = 128
  
  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.app.id]
  }
  
  environment {
    variables = {
      DYNAMODB_TABLE_NAME = aws_dynamodb_table.main.name
      S3_BUCKET_NAME      = aws_s3_bucket.main.bucket
    }
  }
}
```

**Evidence Command:**
```bash
aws lambda list-functions --query 'Functions[?contains(FunctionName, `amazon-cloud-project`)].[FunctionName,Runtime,MemorySize,VpcConfig.VpcId]' --output table
```
**Result:** ✅ Lambda function with VPC integration and environment variables

### **Phase 7: Application Load Balancer**

**High-Availability Load Balancing:**
```hcl
# Application Load Balancer
resource "aws_lb" "main" {
  name               = "${var.project_name}-${var.environment}-alb"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.web.id]
  subnets           = aws_subnet.public[*].id
}

# Target group with health checks
resource "aws_lb_target_group" "main" {
  name     = "${var.project_name}-${var.environment}-tg"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id
  
  health_check {
    path                = "/health"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout            = 5
    interval           = 30
  }
}
```

**Evidence Command:**
```bash
aws elbv2 describe-load-balancers --query 'LoadBalancers[?contains(LoadBalancerName, `amazon-cloud-project`)].[LoadBalancerName,Type,State.Code,VpcId]' --output table
aws elbv2 describe-target-groups --query 'TargetGroups[?contains(TargetGroupName, `amazon-cloud-project`)].[TargetGroupName,HealthCheckPath,HealthCheckIntervalSeconds]' --output table
```
**Result:** ✅ ALB with custom health check configuration

## 🔧 Advanced Terraform Techniques

### **1. Cross-Service Dependencies**

**Complex Resource Interdependencies:**
```hcl
# Auto Scaling Group with multiple service dependencies
resource "aws_autoscaling_group" "main" {
  vpc_zone_identifier = aws_subnet.private[*].id        # VPC/Subnet dependency
  target_group_arns   = [aws_lb_target_group.main.arn]  # ALB Target Group dependency
  
  launch_template {
    id      = aws_launch_template.main.id               # Launch Template dependency
    version = "$Latest"
  }
  
  # Dependencies cascade through:
  # Subnets → VPC
  # Target Group → Load Balancer → Security Groups
  # Launch Template → AMI, Security Groups, IAM Role
}

# Launch Template with multiple resource references
resource "aws_launch_template" "main" {
  image_id               = data.aws_ami.amazon_linux.id    # Data source dependency
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.app.id]     # Security Group dependency
  
  iam_instance_profile {
    name = aws_iam_instance_profile.ec2.name              # IAM dependency
  }
  
  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    s3_bucket_name = aws_s3_bucket.main.bucket            # S3 dependency
    dynamodb_table = aws_dynamodb_table.main.name        # DynamoDB dependency
    rds_endpoint   = aws_db_instance.main.endpoint        # RDS dependency
  }))
}

# Lambda function with cross-service environment variables
resource "aws_lambda_function" "api" {
  vpc_config {
    subnet_ids         = aws_subnet.private[*].id         # Subnet dependency
    security_group_ids = [aws_security_group.app.id]      # Security Group dependency
  }
  
  environment {
    variables = {
      DYNAMODB_TABLE = aws_dynamodb_table.main.name       # DynamoDB dependency
      S3_BUCKET      = aws_s3_bucket.main.bucket          # S3 dependency
      RDS_ENDPOINT   = aws_db_instance.main.endpoint      # RDS dependency
      VPC_ID         = aws_vpc.main.id                    # VPC dependency
    }
  }
}
```

**Evidence Commands for Cross-Service Integration:**
```bash
# 1. Auto Scaling Group dependencies
echo "ASG Target Group Integration:" && aws autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[0].{ASGName:AutoScalingGroupName,TargetGroups:TargetGroupARNs,LaunchTemplate:LaunchTemplate.Id,Subnets:VPCZoneIdentifier}' --output table

# 2. Launch Template cross-service references
echo "Launch Template Dependencies:" && aws ec2 describe-launch-template-versions --launch-template-id $(aws autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[0].LaunchTemplate.Id' --output text) --versions '$Latest' --query 'LaunchTemplateVersions[0].LaunchTemplateData.{InstanceType:InstanceType,SecurityGroups:SecurityGroupIds,IAMProfile:IamInstanceProfile.Name}' --output table

# 3. Lambda environment variables (cross-service integration)
echo "Lambda Cross-Service Environment:" && aws lambda get-function --function-name amazon-cloud-project-dev-api --query 'Configuration.Environment.Variables' --output table

# 4. ALB Target Group health check integration
echo "ALB-ASG Integration:" && aws elbv2 describe-target-groups --query 'TargetGroups[0].{TargetGroupName:TargetGroupName,VPCId:VpcId,HealthCheckPath:HealthCheckPath}' --output table
```

**Dependency Chain Example:**
```
EC2 Instance → Launch Template → Auto Scaling Group → Target Group → Load Balancer
     ↓              ↓                    ↓               ↓              ↓
Security Group → VPC              Subnets        Health Checks    Public Subnets
     ↓              ↓                    ↓               ↓              ↓
IAM Role       Route Tables        Availability    Target Health   Internet Gateway
                                      Zones                              ↓
                                                                    Route Tables
```

### **2. Data Sources and Interpolation**
```hcl
# Dynamic AMI lookup
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

# User data template
user_data = base64encode(templatefile("${path.module}/user_data.sh", {
  s3_bucket_name = aws_s3_bucket.main.bucket
  dynamodb_table = aws_dynamodb_table.main.name
}))
```

### **3. Resource Iteration and Loops**
```hcl
# Create multiple subnets using count
resource "aws_subnet" "private" {
  count             = length(var.availability_zones)
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.${count.index + 4}.0/24"
  availability_zone = var.availability_zones[count.index]
}

# Reference all subnets
vpc_zone_identifier = aws_subnet.private[*].id
```

### **4. S3 Advanced Configuration with Lifecycle Management**
```hcl
# S3 bucket with lifecycle rules
resource "aws_s3_bucket" "main" {
  bucket = "${var.project_name}-${var.environment}-static-${random_id.bucket_suffix.hex}"
}

resource "aws_s3_bucket_lifecycle_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    id     = "lifecycle_rule"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    transition {
      days          = 365
      storage_class = "DEEP_ARCHIVE"
    }
  }
}
```

**Evidence Commands for S3 Lifecycle Management:**
```bash
# 1. Verify S3 buckets
aws s3 ls | grep amazon-cloud-project

# 2. Get current lifecycle configuration
aws s3api get-bucket-lifecycle-configuration --bucket amazon-cloud-project-dev-static-36610a7b

# 3. Apply/Update lifecycle configuration
aws s3api put-bucket-lifecycle-configuration \
  --bucket amazon-cloud-project-dev-static-36610a7b \
  --lifecycle-configuration '{
    "Rules": [{
      "ID": "lifecycle_rule",
      "Status": "Enabled",
      "Transitions": [
        {"Days": 30, "StorageClass": "STANDARD_IA"},
        {"Days": 90, "StorageClass": "GLACIER"},
        {"Days": 365, "StorageClass": "DEEP_ARCHIVE"}
      ]
    }]
  }'

# 4. Verify lifecycle configuration applied
aws s3api get-bucket-lifecycle-configuration --bucket amazon-cloud-project-dev-static-36610a7b --query 'Rules[0].{ID:ID,Status:Status,Transitions:Transitions}' --output table

# 5. S3 Versioning Management
# Enable versioning
aws s3api put-bucket-versioning \
  --bucket amazon-cloud-project-dev-static-36610a7b \
  --versioning-configuration Status=Enabled

# Check versioning status
aws s3api get-bucket-versioning --bucket amazon-cloud-project-dev-static-36610a7b

# Disable S3 Versioning (suspend)
aws s3api put-bucket-versioning \
  --bucket amazon-cloud-project-dev-static-36610a7b \
  --versioning-configuration Status=Suspended

# Verify versioning is suspended
aws s3api get-bucket-versioning --bucket amazon-cloud-project-dev-static-36610a7b --query 'Status' --output text
```

**S3 Terraform Configuration with Versioning:**
```hcl
# S3 bucket versioning configuration
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = var.enable_versioning ? "Enabled" : "Suspended"
  }
}

# S3 bucket public access block
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

## ⚡ Auto Scaling Optimization

### **Phase 3: Auto Scaling Optimization**

**Reduced the Auto Scaling Group configuration to minimize idle resources:**

```hcl
# Optimized Auto Scaling Group for cost efficiency
resource "aws_autoscaling_group" "main" {
  name                = "${var.project_name}-${var.environment}-asg"
  vpc_zone_identifier = aws_subnet.private[*].id
  target_group_arns   = [aws_lb_target_group.main.arn]
  health_check_type   = "ELB"
  health_check_grace_period = 300
  
  # Optimized scaling configuration
  min_size         = 0    # Scale down to zero when no traffic
  max_size         = 2    # Limited maximum for cost control
  desired_capacity = 1    # Single instance for normal operations
  
  # Cost optimization settings
  default_cooldown = 300  # 5-minute cooldown to prevent flapping
  
  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }
  
  # Instance protection and termination policies
  termination_policies = ["OldestInstance"]
  
  tag {
    key                 = "Name"
    value               = "${var.project_name}-${var.environment}-asg-instance"
    propagate_at_launch = true
  }
}

# Scaling policies for intelligent resource management
resource "aws_autoscaling_policy" "scale_up" {
  name                   = "${var.project_name}-${var.environment}-scale-up"
  scaling_adjustment     = 1
  adjustment_type        = "ChangeInCapacity"
  cooldown              = 300
  autoscaling_group_name = aws_autoscaling_group.main.name
}

resource "aws_autoscaling_policy" "scale_down" {
  name                   = "${var.project_name}-${var.environment}-scale-down"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown              = 300
  autoscaling_group_name = aws_autoscaling_group.main.name
}
```

**Evidence Commands for Auto Scaling Optimization:**
```bash
# 1. Verify optimized ASG configuration
echo "Auto Scaling Group Optimization:" && aws autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[0].{ASGName:AutoScalingGroupName,MinSize:MinSize,MaxSize:MaxSize,DesiredCapacity:DesiredCapacity,DefaultCooldown:DefaultCooldown,HealthCheckGracePeriod:HealthCheckGracePeriod}' --output table

# 2. Check current instance count and state
echo "Current ASG Instances:" && aws autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[0].Instances[*].{InstanceId:InstanceId,LifecycleState:LifecycleState,HealthStatus:HealthStatus,AvailabilityZone:AvailabilityZone}' --output table

# 3. Verify scaling policies
echo "Scaling Policies:" && aws autoscaling describe-policies --auto-scaling-group-name amazon-cloud-project-dev-asg --query 'ScalingPolicies[*].{PolicyName:PolicyName,ScalingAdjustment:ScalingAdjustment,Cooldown:Cooldown}' --output table

# 4. Check CloudWatch alarms for scaling triggers
echo "CloudWatch Alarms:" && aws cloudwatch describe-alarms --query 'MetricAlarms[?contains(AlarmName, `amazon-cloud-project`)].{AlarmName:AlarmName,MetricName:MetricName,Threshold:Threshold,ComparisonOperator:ComparisonOperator}' --output table
```

**Cost Optimization Benefits:**
- ✅ **Zero Cost Scaling**: Min size = 0 allows complete scale-down during idle periods
- ✅ **Limited Max Size**: Max size = 2 prevents runaway scaling costs
- ✅ **ELB Health Checks**: Faster detection of unhealthy instances (300s grace period)
- ✅ **Intelligent Cooldown**: 5-minute cooldown prevents rapid scaling oscillation
- ✅ **Multi-AZ Distribution**: Instances spread across 3 AZs for high availability

**Scaling Strategy:**
1. **Normal Operations**: 1 instance handles typical load
2. **High Traffic**: Auto-scale up to 2 instances maximum
3. **Low/No Traffic**: Scale down to 0 instances for cost savings
4. **Health Issues**: ELB health checks trigger automatic replacement

## 📊 Monitoring Cost Reduction

### **Phase 5: Monitoring Cost Reduction**

**Reduced CloudWatch log retention and optimized monitoring:**

```hcl
# Optimized CloudWatch Log Groups with cost-efficient retention
resource "aws_cloudwatch_log_group" "application" {
  name              = "/aws/application/${var.project_name}-${var.environment}"
  retention_in_days = 7  # Reduced from default 30 days for cost savings
  
  tags = {
    Name        = "${var.project_name}-${var.environment}-logs"
    Environment = var.environment
  }
}

# Lambda function log group with optimized retention
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${aws_lambda_function.api.function_name}"
  retention_in_days = 7  # Cost-optimized retention period
}

# RDS slow query log group
resource "aws_cloudwatch_log_group" "rds_slow_query" {
  name              = "/aws/rds/instance/${aws_db_instance.main.id}/slowquery"
  retention_in_days = 3  # Very short retention for query logs
}
```

**Evidence Commands for CloudWatch Cost Optimization:**
```bash
# 1. Reduce log retention to 7 days (CORRECTED SYNTAX)
aws logs put-retention-policy \
  --log-group-name "/aws/application/amazon-cloud-project-dev" \
  --retention-in-days 7

# 2. Verify log group retention settings
echo "CloudWatch Log Groups Retention:" && aws logs describe-log-groups --query 'logGroups[?contains(logGroupName, `amazon-cloud-project`)].{LogGroupName:logGroupName,RetentionInDays:retentionInDays,StoredBytes:storedBytes}' --output table

# 3. List all log groups and their retention policies
echo "All Log Groups:" && aws logs describe-log-groups --query 'logGroups[*].{LogGroupName:logGroupName,RetentionInDays:retentionInDays}' --output table

# 4. Check Lambda function log groups
echo "Lambda Log Groups:" && aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/amazon-cloud-project" --query 'logGroups[*].{LogGroupName:logGroupName,RetentionInDays:retentionInDays,StoredBytes:storedBytes}' --output table

# 5. Monitor log storage costs
echo "Log Storage Usage:" && aws logs describe-log-groups --query 'logGroups[?contains(logGroupName, `amazon-cloud-project`)].{LogGroupName:logGroupName,StoredBytes:storedBytes}' --output table
```

**Command Syntax Correction:**
```bash
# ❌ INCORRECT SYNTAX (Single Hyphens)
aws logs put-retention-policy \
 - log-group-name "/aws/application/amazon-cloud-project-dev" \
 - retention-in-days 7

# ✅ CORRECT SYNTAX (Double Hyphens)
aws logs put-retention-policy \
  --log-group-name "/aws/application/amazon-cloud-project-dev" \
  --retention-in-days 7
```

**CloudWatch Cost Optimization Benefits:**
- ✅ **Reduced Storage Costs**: 7-day retention vs 30-day default (75% cost reduction)
- ✅ **Lambda Log Optimization**: Shorter retention for function logs
- ✅ **Database Log Management**: 3-day retention for RDS slow query logs
- ✅ **Automated Cleanup**: Terraform-managed log group lifecycle
- ✅ **Cost Monitoring**: Track storage usage across log groups

**Monitoring Strategy:**
1. **Application Logs**: 7-day retention for debugging and troubleshooting
2. **Lambda Logs**: 7-day retention for serverless function monitoring
3. **Database Logs**: 3-day retention for performance query analysis
4. **Infrastructure Logs**: Minimal retention for cost optimization
5. **Alert Logs**: Critical alerts with longer retention if needed

4. **Database Logs**: 3-day retention for performance query analysis
5. **Alert Logs**: Critical alerts with longer retention if needed

## 🔧 Implementation with Terraform

### **Cost-Optimized Variables Configuration**

**terraform/terraform.tfvars:**
```hcl
# Project Configuration
project_name = "amazon-cloud-project"
environment  = "dev"

# Cost-Optimized Instance Configuration
instance_type = "t3.micro"  # Free tier eligible, cost-efficient
key_pair_name = "amazon-cloud-project-key"

# Network Configuration (Multi-AZ but cost-conscious)
availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]
vpc_cidr          = "10.0.0.0/16"

# Cost-Optimized Auto Scaling Configuration
asg_min_size         = 0    # Scale to zero for cost savings
asg_max_size         = 2    # Limited maximum to control costs
asg_desired_capacity = 1    # Single instance for normal operations

# Database Configuration (Cost-Optimized)
db_instance_class    = "db.t3.micro"  # Free tier eligible
db_allocated_storage = 20             # Minimum required storage
db_multi_az         = false           # Disabled for cost savings in dev
db_backup_retention = 1               # Minimum backup retention

# Monitoring Cost Optimization
log_retention_days = 7     # Reduced from default 30 days
enable_detailed_monitoring = false  # Basic monitoring to reduce costs

# S3 Configuration
enable_s3_versioning = false        # Disabled for cost optimization
s3_lifecycle_enabled = true         # Enable lifecycle for cost savings

# Lambda Configuration
lambda_memory_size = 128    # Minimum memory for cost efficiency
lambda_timeout     = 15     # Optimized timeout setting

# CloudWatch Configuration
cloudwatch_log_retention = 7  # Cost-optimized log retention
```

**terraform/variables.tf:**
```hcl
# Cost optimization variables
variable "instance_type" {
  description = "EC2 instance type for cost optimization"
  type        = string
  default     = "t3.micro"
  
  validation {
    condition = contains([
      "t3.nano", "t3.micro", "t3.small"  # Cost-efficient options
    ], var.instance_type)
    error_message = "Instance type must be cost-optimized (t3.nano, t3.micro, or t3.small)."
  }
}

variable "asg_min_size" {
  description = "Minimum number of instances (0 for cost optimization)"
  type        = number
  default     = 0
  
  validation {
    condition     = var.asg_min_size >= 0 && var.asg_min_size <= 2
    error_message = "ASG min size must be between 0-2 for cost control."
  }
}

variable "db_multi_az" {
  description = "Enable Multi-AZ for RDS (disabled for cost optimization)"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7
  
  validation {
    condition = contains([1, 3, 5, 7, 14], var.log_retention_days)
    error_message = "Log retention must be a cost-optimized value (1, 3, 5, 7, or 14 days)."
  }
}

variable "enable_s3_versioning" {
  description = "Enable S3 versioning (disabled for cost savings)"
  type        = bool
  default     = false
}
```

**Evidence Commands for Terraform Configuration:**
```bash
# 1. Show current Terraform variables
echo "Terraform Variables:" && cat terraform/terraform.tfvars

# 2. Validate variable constraints
echo "Terraform Validation:" && terraform validate

# 3. Show planned cost-optimized resources
echo "Terraform Plan (Cost Focus):" && terraform plan | grep -E "(instance_type|min_size|max_size|retention|multi_az)"

# 4. Verify applied cost optimizations
echo "Applied Cost Optimizations:" && terraform show | grep -E "(instance_type|min_size|max_size|retention_in_days)"
```

**Cost Optimization Benefits:**
- ✅ **Free Tier Usage**: t3.micro instances eligible for AWS Free Tier
- ✅ **Zero-Cost Scaling**: ASG min_size = 0 allows complete scale-down
- ✅ **Storage Optimization**: Minimum RDS storage (20GB) and disabled Multi-AZ in dev
- ✅ **Log Cost Control**: 7-day retention vs 30-day default (75% savings)
- ✅ **S3 Cost Management**: Versioning disabled, lifecycle policies enabled
- ✅ **Lambda Efficiency**: Minimum memory allocation for cost optimization

## 📊 Technical Evidence Summary

### **Quick Verification Commands**
```bash
# 1. Total resource count
terraform state list | wc -l

# 2. Resource type distribution  
terraform state list | cut -d'.' -f1 | sort | uniq -c

# 3. VPC and networking
aws ec2 describe-vpcs --query 'Vpcs[?Tags[?Key==`Project`]].[VpcId,State]' --output table

# 4. Multi-AZ subnets
aws ec2 describe-subnets --query 'Subnets[?Tags[?Key==`Project`]].AvailabilityZone' | sort | uniq

# 5. Auto Scaling configuration
aws autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[?contains(AutoScalingGroupName, `amazon-cloud-project`)].[LaunchTemplate.Id,HealthCheckType]' --output table

# 6. Database Multi-AZ
aws rds describe-db-instances --query 'DBInstances[?contains(DBInstanceIdentifier, `amazon-cloud-project`)].MultiAZ'

# 7. Lambda VPC integration
aws lambda list-functions --query 'Functions[?contains(FunctionName, `amazon-cloud-project`)].VpcConfig.VpcId'
```

## 🎯 Key Technical Achievements

✅ **Infrastructure as Code**: 66 resources managed entirely through Terraform  
✅ **Multi-Service Integration**: 10+ AWS services with proper dependencies  
✅ **High Availability**: Multi-AZ deployment across 3 availability zones  
✅ **Security Best Practices**: 4-tier security groups with least privilege  
✅ **Auto Scaling**: Dynamic EC2 scaling with health checks  
✅ **Database High Availability**: RDS Multi-AZ with automated backups  
✅ **Serverless Integration**: Lambda functions with VPC connectivity  
✅ **Load Balancing**: Application Load Balancer with custom health checks  
✅ **State Management**: Remote S3 backend for team collaboration  
✅ **Resource Tagging**: Consistent tagging strategy across all resources  

## 🚀 Technical Complexity Indicators

| **Metric** | **Value** | **Evidence** |
|------------|-----------|--------------|
| **Terraform Resources** | 66 | `terraform state list \| wc -l` |
| **AWS Services** | 10+ | VPC, EC2, RDS, Lambda, S3, DynamoDB, ALB, CloudFront, API Gateway, CloudWatch |
| **Availability Zones** | 3 | us-east-1a, us-east-1b, us-east-1c |
| **Subnets** | 9 | 3 public, 3 private, 3 database |
| **Security Groups** | 4 | Layered web/app/database/bastion access |
| **Cross-Dependencies** | 50+ | Resources referencing other resources |

---

**This project demonstrates advanced Terraform engineering skills with enterprise-grade AWS infrastructure deployment, showcasing technical complexity far beyond basic infrastructure provisioning.**