# Building a Cost-Optimized AWS Infrastructure: From $200/Month to $50/Month with Terraform

*A practical guide to enterprise-grade AWS architecture with dramatic cost optimization*

---

## Introduction

Recently, I embarked on a journey to build a comprehensive AWS cloud infrastructure that could serve as both a learning project and a template for real-world applications. What started as a standard multi-tier AWS deployment became an intensive cost optimization exercise that reduced monthly expenses by 75% while maintaining full functionality.

This article shares the architectural decisions, cost optimization strategies, and lessons learned from building and optimizing a complete AWS infrastructure using Infrastructure as Code (IaC) principles.

## The Challenge

Modern cloud infrastructure can quickly become expensive, especially when following AWS best practices for high availability and redundancy. The initial deployment included:

- Multi-AZ EC2 instances with Auto Scaling
- RDS PostgreSQL database with Multi-AZ setup
- Lambda functions for serverless processing
- S3 buckets with versioning and lifecycle policies
- CloudFront CDN for global content delivery
- Application Load Balancer with SSL termination
- DynamoDB for NoSQL requirements
- Comprehensive monitoring with CloudWatch

The initial monthly cost estimate was approximately **$163-215**, which was unsustainable for a learning/demo project.

## Architecture Overview

### Core Infrastructure Components

The project implements a three-tier architecture:

**1. Presentation Tier**
- CloudFront CDN for global content delivery
- S3 bucket for static website hosting
- Application Load Balancer for dynamic content

**2. Application Tier**
- Auto Scaling Group with EC2 instances
- Lambda functions for serverless processing
- API Gateway for RESTful services

**3. Data Tier**
- RDS PostgreSQL for relational data
- DynamoDB for NoSQL requirements
- S3 for object storage and data archival

### Network Architecture

```
VPC (10.0.0.0/16)
├── Public Subnets (3 AZs)
│   ├── Application Load Balancer
│   ├── NAT Gateways
│   └── Bastion Hosts
├── Private Subnets (3 AZs)
│   ├── EC2 Application Servers
│   └── Lambda Functions
└── Database Subnets (3 AZs)
    └── RDS Multi-AZ Instance
```

## The Cost Optimization Journey

### Phase 1: Infrastructure Analysis

The first step was conducting a comprehensive cost analysis using AWS Cost Explorer and resource inventory commands. The breakdown revealed:

- **EC2 Instances**: ~40% of costs (t3.medium instances)
- **RDS Database**: ~35% of costs (db.t3.medium Multi-AZ)
- **Data Transfer**: ~15% of costs
- **Storage & Other Services**: ~10% of costs

### Phase 2: Right-Sizing Strategy

Based on the analysis, I implemented aggressive right-sizing:

**EC2 Optimization:**
```hcl
# Before
instance_type = "t3.medium"  # 2 vCPU, 4 GB RAM

# After
instance_type = "t3.micro"   # 2 vCPU, 1 GB RAM
```

**RDS Optimization:**
```hcl
# Before
db_instance_class = "db.t3.medium"  # 2 vCPU, 4 GB RAM
backup_retention_period = 7

# After
db_instance_class = "db.t3.micro"   # 2 vCPU, 1 GB RAM
backup_retention_period = 1
```

**Lambda Optimization:**
```hcl
# Before
memory_size = 256  # MB

# After
memory_size = 128  # MB
```

### Phase 3: Auto Scaling Optimization

Reduced the Auto Scaling Group configuration to minimize idle resources:

```hcl
# Before
min_size = 2
desired_capacity = 3
max_size = 5

# After
min_size = 0
desired_capacity = 1
max_size = 2
```

### Phase 4: Storage Cost Reduction

Implemented comprehensive S3 lifecycle policies and disabled unnecessary features:

```bash
# S3 Lifecycle Policy Implementation
aws s3api put-bucket-lifecycle-configuration \
  --bucket $S3_BUCKET \
  --lifecycle-configuration '{
    "Rules": [{
      "Status": "Enabled",
      "Transitions": [
        {"Days": 30, "StorageClass": "STANDARD_IA"},
        {"Days": 90, "StorageClass": "GLACIER"}
      ]
    }]
  }'

# Disable S3 Versioning
aws s3api put-bucket-versioning \
  --bucket $S3_BUCKET \
  --versioning-configuration Status=Suspended
```

### Phase 5: Monitoring Cost Reduction

Reduced CloudWatch log retention and optimized monitoring:

```bash
# Reduce log retention to 7 days
aws logs put-retention-policy \
  --log-group-name "/aws/application/amazon-cloud-project-dev" \
  --retention-in-days 7
```

## Implementation with Terraform

### Cost-Optimized Variables Configuration

```hcl
# terraform/terraform.tfvars
project_name = "amazon-cloud-project"
environment = "dev"
region = "us-east-1"

# Cost-optimized instance types
instance_type = "t3.micro"
db_instance_class = "db.t3.micro"

# Optimized Lambda configuration
lambda_memory_size = 128
lambda_timeout = 30

# Minimal Auto Scaling
min_size = 0
max_size = 2
desired_capacity = 1

# Reduced backup retention
backup_retention_period = 1
log_retention_days = 7
```

### Automated Cost Optimization Script

I created a comprehensive bash script to implement cost optimizations:

```bash
#!/bin/bash
# cost-optimization.sh

echo "🚀 Starting AWS Cost Optimization..."

# Optimize Auto Scaling Groups
aws autoscaling update-auto-scaling-group \
  --auto-scaling-group-name $ASG_NAME \
  --min-size 0 \
  --desired-capacity 1 \
  --max-size 2

# Optimize Lambda Functions
aws lambda update-function-configuration \
  --function-name $LAMBDA_FUNCTION \
  --memory-size 128

# Apply S3 Lifecycle Policies
aws s3api put-bucket-lifecycle-configuration \
  --bucket $S3_BUCKET \
  --lifecycle-configuration file://lifecycle-policy.json

# Reduce CloudWatch Log Retention
aws logs put-retention-policy \
  --log-group-name $LOG_GROUP \
  --retention-in-days 7

echo "✅ Cost optimization completed!"
```

## Results and Impact

### Cost Reduction Achievement

The optimization efforts yielded dramatic results:

- **Before Optimization**: $163-215/month
- **After Optimization**: $34-50/month
- **Total Savings**: 70-75% reduction
- **Monthly Savings**: $129-165

### Performance Impact

Despite the aggressive cost reduction, the infrastructure maintained:
- ✅ Full functionality across all services
- ✅ Adequate performance for development/demo purposes
- ✅ High availability through Multi-AZ deployment
- ✅ Security best practices
- ✅ Monitoring and alerting capabilities

### Resource Optimization Summary

| Resource | Before | After | Savings |
|----------|--------|-------|---------|
| EC2 Instances | t3.medium | t3.micro | 75% |
| RDS Database | db.t3.medium | db.t3.micro | 75% |
| Lambda Memory | 256 MB | 128 MB | 50% |
| Auto Scaling Max | 5 instances | 2 instances | 60% |
| Backup Retention | 7 days | 1 day | 85% |
| Log Retention | 30 days | 7 days | 75% |

## Key Lessons Learned

### 1. Start Small, Scale When Needed
Don't over-provision resources based on theoretical peak loads. Modern cloud services can scale quickly when demand increases.

### 2. Monitor and Measure Everything
Use AWS Cost Explorer and CloudWatch to understand your actual resource utilization before making optimization decisions.

### 3. Automate Cost Optimization
Create scripts and Infrastructure as Code templates that implement cost-effective configurations by default.

### 4. Environment-Specific Sizing
Development and staging environments rarely need production-level resources. Size them appropriately.

### 5. Regular Cost Reviews
Implement regular cost reviews and optimization cycles. Cloud costs can creep up over time without proper oversight.

## Best Practices for Cost-Effective AWS Infrastructure

### 1. Resource Right-Sizing
- Use AWS Compute Optimizer recommendations
- Monitor actual CPU and memory utilization
- Implement automated scaling policies

### 2. Storage Optimization
- Implement S3 lifecycle policies
- Use appropriate storage classes
- Regular cleanup of unused snapshots and volumes

### 3. Reserved Instances and Savings Plans
- For production workloads, consider Reserved Instances
- Use Savings Plans for flexible compute savings
- Mix spot instances for development environments

### 4. Network Cost Optimization
- Use VPC endpoints to reduce NAT Gateway costs
- Implement CloudFront for reduced data transfer costs
- Optimize cross-AZ data transfer

### 5. Monitoring and Alerting
- Set up billing alerts and budgets
- Use AWS Cost Anomaly Detection
- Regular cost optimization reviews

## Security Considerations

Even with cost optimization, security wasn't compromised:

- VPC with proper subnet segmentation
- Security Groups with least-privilege access
- IAM roles with minimal required permissions
- Encryption at rest and in transit
- Regular security assessments

## Future Improvements

### Additional Cost Optimization Opportunities

1. **Spot Instances**: For development environments
2. **Scheduled Scaling**: Turn off resources during non-business hours
3. **Container Optimization**: Move to Fargate Spot for containerized workloads
4. **Serverless-First Approach**: Migrate more components to Lambda

### Performance Monitoring

Implement comprehensive monitoring to ensure cost optimizations don't negatively impact performance:
- Application Performance Monitoring (APM)
- Custom CloudWatch metrics
- Real User Monitoring (RUM)

## Conclusion

This project demonstrated that significant cost savings (70-75%) are achievable in AWS infrastructure without sacrificing functionality or security. The key is understanding your actual resource requirements, implementing proper monitoring, and using automation to maintain cost-effective configurations.

The combination of Infrastructure as Code (Terraform), automated cost optimization scripts, and regular monitoring created a sustainable approach to cloud cost management. This methodology can be applied to any AWS infrastructure project, whether for learning, development, or production environments.

For organizations looking to optimize their AWS costs, start with a comprehensive analysis of current usage, implement right-sizing based on actual requirements, and establish ongoing monitoring and optimization processes.

---

## Technical Resources

The complete Infrastructure as Code templates, optimization scripts, and documentation are available for reference. The project includes:

- Terraform configurations for cost-optimized infrastructure
- Automated deployment scripts
- Cost optimization automation tools
- Comprehensive monitoring setup
- Security best practices implementation

This approach provides a practical framework for building cost-effective, enterprise-grade AWS infrastructure that can scale with your needs while maintaining financial efficiency.

*Have you implemented similar cost optimizations in your AWS infrastructure? What strategies worked best for your use case? Share your experiences in the comments below.*