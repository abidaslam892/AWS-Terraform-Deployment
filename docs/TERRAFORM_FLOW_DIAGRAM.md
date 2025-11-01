# Terraform Technical Flow Diagram

## 🏗️ Terraform Resource Dependency Graph

```
                           📋 TERRAFORM STATE (66 Resources)
                                        │
                                        ▼
     ┌─────────────────────────────────────────────────────────────────┐
     │                         AWS PROVIDER                            │
     │                    (Authenticated via IAM)                      │
     └─────────────────────────────────────────────────────────────────┘
                                        │
                                        ▼
┌────────────────────────────────────────────────────────────────────────┐
│                            🌐 VPC FOUNDATION                           │
│                                                                        │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐            │
│  │     VPC      │────│ Internet     │    │   Data       │            │
│  │ 10.0.0.0/16  │    │ Gateway      │    │ Sources      │            │
│  │              │    │              │    │ (AZs, AMI)   │            │
│  └──────────────┘    └──────────────┘    └──────────────┘            │
└────────────────────────────────────────────────────────────────────────┘
                                        │
                                        ▼
┌────────────────────────────────────────────────────────────────────────┐
│                         🔧 SUBNET ARCHITECTURE                         │
│                                                                        │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐                   │
│  │ Public      │  │ Private     │  │ Database    │                   │
│  │ Subnets     │  │ Subnets     │  │ Subnets     │                   │
│  │ (3 AZs)     │  │ (3 AZs)     │  │ (3 AZs)     │                   │
│  │ Web Tier    │  │ App Tier    │  │ Data Tier   │                   │
│  └─────────────┘  └─────────────┘  └─────────────┘                   │
│         │                 │                 │                         │
│         ▼                 ▼                 ▼                         │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐                   │
│  │Route Tables │  │Route Tables │  │DB Subnet    │                   │
│  │+ IGW        │  │+ NAT GW     │  │Group        │                   │
│  └─────────────┘  └─────────────┘  └─────────────┘                   │
└────────────────────────────────────────────────────────────────────────┘
                                        │
                                        ▼
┌────────────────────────────────────────────────────────────────────────┐
│                        🔒 SECURITY LAYER                               │
│                                                                        │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐   │
│  │ Web SG      │  │ App SG      │  │ Database SG │  │ Bastion SG  │   │
│  │ 80,443 ←Web │  │ 8080←Web SG │  │ 5432←App SG │  │ 22←SSH      │   │
│  │             │  │ 22←Bastion  │  │ No Egress   │  │             │   │
│  └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘   │
└────────────────────────────────────────────────────────────────────────┘
                                        │
                                        ▼
┌────────────────────────────────────────────────────────────────────────┐
│                     🖥️ COMPUTE RESOURCES                               │
│                                                                        │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐                │
│  │Launch       │───▶│Auto Scaling │───▶│EC2 Instances│                │
│  │Template     │    │Group        │    │(t3.micro)   │                │
│  │+ User Data  │    │Min:0 Max:2  │    │Private IPs  │                │
│  │+ IAM Role   │    │Health:ELB   │    │App Tier     │                │
│  └─────────────┘    └─────────────┘    └─────────────┘                │
│                                               │                        │
│                                               ▼                        │
│                      ┌─────────────┐  ┌─────────────┐                 │
│                      │Target Group │  │Load Balancer│                 │
│                      │Health Check │  │Public ALB   │                 │
│                      │Path:/health │  │80→8080      │                 │
│                      └─────────────┘  └─────────────┘                 │
└────────────────────────────────────────────────────────────────────────┘
                                        │
                                        ▼
┌────────────────────────────────────────────────────────────────────────┐
│                       🗄️ DATABASE LAYER                                │
│                                                                        │
│  ┌─────────────┐                                                      │
│  │RDS Instance │  Engine: PostgreSQL 16.3                            │
│  │db.t3.micro  │  Multi-AZ: True                                      │
│  │Encrypted    │  Backup: 1 day retention                             │
│  │Private Only │  Subnet Group: 3 DB subnets                         │
│  └─────────────┘                                                      │
└────────────────────────────────────────────────────────────────────────┘
                                        │
                                        ▼
┌────────────────────────────────────────────────────────────────────────┐
│                      ⚡ SERVERLESS LAYER                               │
│                                                                        │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐                │
│  │Lambda       │───▶│API Gateway  │───▶│CloudFront   │                │
│  │Function     │    │REST API     │    │Distribution │                │
│  │128MB Memory │    │/dev stage   │    │Global CDN   │                │
│  │VPC Enabled  │    │Lambda Proxy │    │S3 Origin    │                │
│  └─────────────┘    └─────────────┘    └─────────────┘                │
│         │                                      │                      │
│         ▼                                      ▼                      │
│  ┌─────────────┐                       ┌─────────────┐                │
│  │DynamoDB     │                       │S3 Buckets   │                │
│  │NoSQL Table  │                       │Static Assets│                │
│  │On-Demand    │                       │Terraform    │                │
│  │             │                       │State        │                │
│  └─────────────┘                       └─────────────┘                │
└────────────────────────────────────────────────────────────────────────┘
                                        │
                                        ▼
┌────────────────────────────────────────────────────────────────────────┐
│                     📊 MONITORING & SECURITY                           │
│                                                                        │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐   │
│  │CloudWatch   │  │IAM Roles    │  │Key Pairs    │  │Log Groups   │   │
│  │Metrics      │  │EC2 Profile  │  │SSH Access   │  │7-day        │   │
│  │Dashboards   │  │Lambda Role  │  │TLS Keys     │  │Retention    │   │
│  └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘   │
└────────────────────────────────────────────────────────────────────────┘
```

## 📋 Terraform Resource Breakdown (66 Resources)

| **Resource Type** | **Count** | **Purpose** |
|-------------------|-----------|-------------|
| **aws_subnet** | 9 | Multi-AZ network segmentation |
| **aws_route_table_association** | 6 | Route table to subnet mapping |
| **aws_security_group** | 4 | Layered security architecture |
| **aws_iam_role** | 2 | EC2 and Lambda execution roles |
| **aws_iam_role_policy** | 2 | Custom permission policies |
| **aws_iam_role_policy_attachment** | 2 | AWS managed policy attachments |
| **aws_eip** | 2 | Elastic IPs for NAT Gateways |
| **aws_nat_gateway** | 2 | Private subnet internet access |
| **aws_route_table** | 3 | Public, private routing logic |
| **data sources** | 4 | AZ, AMI, archive file lookups |
| **Single Resources** | 30+ | VPC, IGW, ALB, RDS, Lambda, etc. |

## 🔄 Terraform Deployment Flow

### **Step 1: Initialize and Plan**
```bash
terraform init    # Download providers, setup backend
terraform plan    # Analyze resource dependencies
terraform graph   # Generate dependency graph
```

### **Step 2: Resource Creation Order**
1. **Foundation**: VPC → IGW → Data Sources
2. **Network**: Subnets → Route Tables → NAT Gateways  
3. **Security**: Security Groups → IAM Roles
4. **Compute**: Launch Template → Auto Scaling Group
5. **Database**: DB Subnet Group → RDS Instance
6. **Load Balancing**: Target Group → ALB → Listener
7. **Serverless**: Lambda → API Gateway → CloudFront
8. **Storage**: S3 → DynamoDB
9. **Monitoring**: CloudWatch Logs → Metrics

### **Step 3: Cross-Service Dependencies**
```hcl
# Example: Lambda depends on VPC, Security Groups, and DynamoDB
resource "aws_lambda_function" "api" {
  # ... configuration ...
  
  vpc_config {
    subnet_ids         = aws_subnet.private[*].id      # Depends on subnets
    security_group_ids = [aws_security_group.app.id]   # Depends on SG
  }
  
  environment {
    variables = {
      DYNAMODB_TABLE = aws_dynamodb_table.main.name    # Depends on DynamoDB
    }
  }
}
```

## 🎯 Technical Complexity Indicators

✅ **66 Terraform-managed resources**  
✅ **10+ AWS services integration**  
✅ **Multi-AZ deployment (3 zones)**  
✅ **4-tier security architecture**  
✅ **Cross-service dependency management**  
✅ **Remote state management (S3 backend)**  
✅ **Environment parameterization**  
✅ **Resource tagging strategy**  
✅ **Data source utilization**  
✅ **Terraform functions and interpolation**