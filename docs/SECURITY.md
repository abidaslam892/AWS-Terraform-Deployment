# Amazon Cloud Project - Security Guide

## Overview

This document outlines the comprehensive security strategy and implementation for the Amazon Cloud Project. Security is implemented at every layer of the infrastructure, following AWS Well-Architected Framework security pillar principles.

## Security Architecture

### Multi-Layer Security Model

```
┌─────────────────────────────────────────────────────────────┐
│                    Internet Gateway                         │
├─────────────────────────────────────────────────────────────┤
│                    CloudFront (WAF)                         │
├─────────────────────────────────────────────────────────────┤
│                Application Load Balancer                    │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐         │
│  │ Public      │  │ Private     │  │ Database    │         │
│  │ Subnets     │  │ Subnets     │  │ Subnets     │         │
│  │ (Web Tier)  │  │ (App Tier)  │  │ (Data Tier) │         │
│  └─────────────┘  └─────────────┘  └─────────────┘         │
└─────────────────────────────────────────────────────────────┘
```

## Identity and Access Management (IAM)

### IAM Strategy

1. **Least Privilege Principle**: Grant minimum permissions required
2. **Role-Based Access**: Use IAM roles instead of users where possible
3. **Policy Separation**: Separate policies for different functions
4. **Regular Auditing**: Quarterly access reviews

### IAM Roles and Policies

#### EC2 Instance Role
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:PutObject"
      ],
      "Resource": "arn:aws:s3:::amazon-cloud-project-*/*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:GetItem",
        "dynamodb:PutItem",
        "dynamodb:UpdateItem",
        "dynamodb:DeleteItem",
        "dynamodb:Query",
        "dynamodb:Scan"
      ],
      "Resource": "arn:aws:dynamodb:*:*:table/amazon-cloud-project-*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:*:*:*"
    }
  ]
}
```

#### Lambda Execution Role
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:*:*:*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:GetItem",
        "dynamodb:PutItem",
        "dynamodb:UpdateItem",
        "dynamodb:DeleteItem",
        "dynamodb:Query",
        "dynamodb:Scan"
      ],
      "Resource": "arn:aws:dynamodb:*:*:table/amazon-cloud-project-*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:PutObject"
      ],
      "Resource": "arn:aws:s3:::amazon-cloud-project-*/*"
    }
  ]
}
```

### IAM Best Practices

1. **Enable MFA**: Multi-factor authentication for all users
2. **Use Temporary Credentials**: AWS STS for temporary access
3. **Rotate Access Keys**: Regular key rotation (every 90 days)
4. **Monitor Usage**: CloudTrail and Access Analyzer

## Network Security

### VPC Security Configuration

#### Network Segmentation
- **Public Subnets**: Only for load balancers and NAT gateways
- **Private Subnets**: Application servers and compute resources
- **Database Subnets**: Isolated database tier

#### Security Groups Configuration

**Web Tier Security Group**:
```yaml
WebSecurityGroup:
  Type: AWS::EC2::SecurityGroup
  Properties:
    GroupDescription: Security group for web tier
    VpcId: !Ref VPC
    SecurityGroupIngress:
      - IpProtocol: tcp
        FromPort: 80
        ToPort: 80
        CidrIp: 0.0.0.0/0
        Description: HTTP from anywhere
      - IpProtocol: tcp
        FromPort: 443
        ToPort: 443
        CidrIp: 0.0.0.0/0
        Description: HTTPS from anywhere
    SecurityGroupEgress:
      - IpProtocol: -1
        CidrIp: 0.0.0.0/0
        Description: All outbound traffic
```

**Application Tier Security Group**:
```yaml
ApplicationSecurityGroup:
  Type: AWS::EC2::SecurityGroup
  Properties:
    GroupDescription: Security group for application tier
    VpcId: !Ref VPC
    SecurityGroupIngress:
      - IpProtocol: tcp
        FromPort: 3000
        ToPort: 3000
        SourceSecurityGroupId: !Ref WebSecurityGroup
        Description: Application port from web tier
      - IpProtocol: tcp
        FromPort: 22
        ToPort: 22
        SourceSecurityGroupId: !Ref BastionSecurityGroup
        Description: SSH from bastion host
```

**Database Tier Security Group**:
```yaml
DatabaseSecurityGroup:
  Type: AWS::EC2::SecurityGroup
  Properties:
    GroupDescription: Security group for database tier
    VpcId: !Ref VPC
    SecurityGroupIngress:
      - IpProtocol: tcp
        FromPort: 5432
        ToPort: 5432
        SourceSecurityGroupId: !Ref ApplicationSecurityGroup
        Description: PostgreSQL from application tier
```

### Network Access Control Lists (NACLs)

Additional layer of security with stateless filtering:

```yaml
PrivateNetworkAcl:
  Type: AWS::EC2::NetworkAcl
  Properties:
    VpcId: !Ref VPC
    
PrivateInboundRule:
  Type: AWS::EC2::NetworkAclEntry
  Properties:
    NetworkAclId: !Ref PrivateNetworkAcl
    RuleNumber: 100
    Protocol: -1
    RuleAction: allow
    CidrBlock: 10.0.0.0/16
    
PrivateOutboundRule:
  Type: AWS::EC2::NetworkAclEntry
  Properties:
    NetworkAclId: !Ref PrivateNetworkAcl
    RuleNumber: 100
    Protocol: -1
    Egress: true
    RuleAction: allow
    CidrBlock: 0.0.0.0/0
```

## Data Encryption

### Encryption at Rest

#### S3 Bucket Encryption
```yaml
S3Bucket:
  Type: AWS::S3::Bucket
  Properties:
    BucketEncryption:
      ServerSideEncryptionConfiguration:
        - ServerSideEncryptionByDefault:
            SSEAlgorithm: aws:kms
            KMSMasterKeyID: !Ref S3KMSKey
          BucketKeyEnabled: true
```

#### RDS Encryption
```yaml
Database:
  Type: AWS::RDS::DBInstance
  Properties:
    StorageEncrypted: true
    KmsKeyId: !Ref RDSKMSKey
    DeletionProtection: true
```

#### EBS Encryption
```yaml
LaunchTemplate:
  Type: AWS::EC2::LaunchTemplate
  Properties:
    LaunchTemplateData:
      BlockDeviceMappings:
        - DeviceName: /dev/xvda
          Ebs:
            VolumeType: gp3
            VolumeSize: 20
            Encrypted: true
            KmsKeyId: !Ref EBSKMSKey
```

#### DynamoDB Encryption
```yaml
DynamoDBTable:
  Type: AWS::DynamoDB::Table
  Properties:
    SSESpecification:
      SSEEnabled: true
      KMSMasterKeyId: !Ref DynamoDBKMSKey
```

### Encryption in Transit

#### SSL/TLS Configuration

**Application Load Balancer**:
```yaml
HTTPSListener:
  Type: AWS::ElasticLoadBalancingV2::Listener
  Properties:
    DefaultActions:
      - Type: forward
        TargetGroupArn: !Ref TargetGroup
    LoadBalancerArn: !Ref ApplicationLoadBalancer
    Port: 443
    Protocol: HTTPS
    Certificates:
      - CertificateArn: !Ref SSLCertificate
    SslPolicy: ELBSecurityPolicy-TLS-1-2-2017-01
```

**RDS SSL Configuration**:
```sql
-- Force SSL connections
ALTER SYSTEM SET ssl = on;
ALTER SYSTEM SET ssl_cert_file = 'server.crt';
ALTER SYSTEM SET ssl_key_file = 'server.key';
```

### Key Management Service (KMS)

#### Customer Managed Keys

**S3 KMS Key**:
```yaml
S3KMSKey:
  Type: AWS::KMS::Key
  Properties:
    Description: KMS Key for S3 bucket encryption
    KeyPolicy:
      Statement:
        - Sid: Enable IAM User Permissions
          Effect: Allow
          Principal:
            AWS: !Sub 'arn:aws:iam::${AWS::AccountId}:root'
          Action: 'kms:*'
          Resource: '*'
        - Sid: Allow S3 Service
          Effect: Allow
          Principal:
            Service: s3.amazonaws.com
          Action:
            - kms:Decrypt
            - kms:GenerateDataKey
          Resource: '*'
```

**RDS KMS Key**:
```yaml
RDSKMSKey:
  Type: AWS::KMS::Key
  Properties:
    Description: KMS Key for RDS encryption
    KeyPolicy:
      Statement:
        - Sid: Enable IAM User Permissions
          Effect: Allow
          Principal:
            AWS: !Sub 'arn:aws:iam::${AWS::AccountId}:root'
          Action: 'kms:*'
          Resource: '*'
        - Sid: Allow RDS Service
          Effect: Allow
          Principal:
            Service: rds.amazonaws.com
          Action:
            - kms:Decrypt
            - kms:CreateGrant
          Resource: '*'
```

## Application Security

### Secure Coding Practices

#### Input Validation
```javascript
// Lambda function input validation
const validateInput = (data) => {
    const schema = {
        name: { type: 'string', maxLength: 100, required: true },
        email: { type: 'email', required: true },
        age: { type: 'number', min: 0, max: 150 }
    };
    
    return validator.validate(data, schema);
};

exports.handler = async (event) => {
    try {
        const body = JSON.parse(event.body);
        const validation = validateInput(body);
        
        if (!validation.isValid) {
            return {
                statusCode: 400,
                body: JSON.stringify({ errors: validation.errors })
            };
        }
        
        // Process validated input
        return processRequest(body);
    } catch (error) {
        console.error('Validation error:', error);
        return {
            statusCode: 500,
            body: JSON.stringify({ error: 'Internal server error' })
        };
    }
};
```

#### SQL Injection Prevention
```javascript
// Using parameterized queries
const query = `
    SELECT * FROM users 
    WHERE email = $1 AND status = $2
`;

const result = await client.query(query, [email, 'active']);
```

#### XSS Prevention
```javascript
// Content Security Policy headers
const headers = {
    'Content-Security-Policy': "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'",
    'X-Content-Type-Options': 'nosniff',
    'X-Frame-Options': 'DENY',
    'X-XSS-Protection': '1; mode=block'
};
```

### API Security

#### API Gateway Security Configuration

```yaml
ApiGateway:
  Type: AWS::ApiGateway::RestApi
  Properties:
    Name: amazon-cloud-project-api
    EndpointConfiguration:
      Types:
        - REGIONAL
    Policy:
      Statement:
        - Effect: Allow
          Principal: '*'
          Action: execute-api:Invoke
          Resource: '*'
          Condition:
            IpAddress:
              aws:SourceIp:
                - "203.0.113.0/24"  # Restrict to specific IP ranges

ApiGatewayThrottling:
  Type: AWS::ApiGateway::UsagePlan
  Properties:
    UsagePlanName: StandardPlan
    Throttle:
      BurstLimit: 200
      RateLimit: 100
    Quota:
      Limit: 10000
      Period: DAY
```

#### JWT Token Validation
```javascript
const jwt = require('jsonwebtoken');

const validateToken = (token) => {
    try {
        const decoded = jwt.verify(token, process.env.JWT_SECRET);
        return { valid: true, user: decoded };
    } catch (error) {
        return { valid: false, error: error.message };
    }
};

const authMiddleware = (event) => {
    const token = event.headers.Authorization?.replace('Bearer ', '');
    
    if (!token) {
        return {
            statusCode: 401,
            body: JSON.stringify({ error: 'No token provided' })
        };
    }
    
    const validation = validateToken(token);
    if (!validation.valid) {
        return {
            statusCode: 401,
            body: JSON.stringify({ error: 'Invalid token' })
        };
    }
    
    return validation.user;
};
```

## Monitoring and Auditing

### CloudTrail Configuration

```yaml
CloudTrail:
  Type: AWS::CloudTrail::Trail
  Properties:
    TrailName: amazon-cloud-project-audit-trail
    S3BucketName: !Ref CloudTrailBucket
    S3KeyPrefix: AWSLogs
    IncludeGlobalServiceEvents: true
    IsMultiRegionTrail: true
    EnableLogFileValidation: true
    EventSelectors:
      - ReadWriteType: All
        IncludeManagementEvents: true
        DataResources:
          - Type: "AWS::S3::Object"
            Values: 
              - !Sub "${S3Bucket}/*"
          - Type: "AWS::DynamoDB::Table"
            Values:
              - !GetAtt DynamoDBTable.Arn
```

### CloudWatch Security Monitoring

#### Security Alarms

```yaml
UnauthorizedAPICallsAlarm:
  Type: AWS::CloudWatch::Alarm
  Properties:
    AlarmName: UnauthorizedAPICalls
    AlarmDescription: Alarm for unauthorized API calls
    MetricName: ErrorCount
    Namespace: AWS/ApiGateway
    Statistic: Sum
    Period: 300
    EvaluationPeriods: 2
    Threshold: 10
    ComparisonOperator: GreaterThanThreshold
    Dimensions:
      - Name: ApiName
        Value: !Ref ApiGateway

RootUserActivityAlarm:
  Type: AWS::CloudWatch::Alarm
  Properties:
    AlarmName: RootUserActivity
    AlarmDescription: Alarm for root user activity
    MetricName: RootUserActivity
    Namespace: CWLogs
    Statistic: Sum
    Period: 300
    EvaluationPeriods: 1
    Threshold: 1
    ComparisonOperator: GreaterThanOrEqualToThreshold
```

### AWS Config Rules

```yaml
ConfigurationRecorder:
  Type: AWS::Config::ConfigurationRecorder
  Properties:
    Name: amazon-cloud-project-config-recorder
    RoleARN: !GetAtt ConfigRole.Arn
    RecordingGroup:
      AllSupported: true
      IncludeGlobalResourceTypes: true

# Security-related Config Rules
S3BucketPublicReadProhibited:
  Type: AWS::Config::ConfigRule
  Properties:
    ConfigRuleName: s3-bucket-public-read-prohibited
    Source:
      Owner: AWS
      SourceIdentifier: S3_BUCKET_PUBLIC_READ_PROHIBITED

EC2SecurityGroupAttachedToENI:
  Type: AWS::Config::ConfigRule
  Properties:
    ConfigRuleName: ec2-security-group-attached-to-eni
    Source:
      Owner: AWS
      SourceIdentifier: EC2_SECURITY_GROUP_ATTACHED_TO_ENI
```

## Incident Response

### Security Incident Response Plan

#### Phase 1: Preparation
1. **Team Setup**: Security response team contacts
2. **Tools Setup**: Access to AWS console, CLI, and logging systems
3. **Runbooks**: Step-by-step incident response procedures

#### Phase 2: Detection and Analysis
1. **Alert Triage**: Evaluate CloudWatch alarms and GuardDuty findings
2. **Evidence Collection**: Gather logs, snapshots, and network traces
3. **Impact Assessment**: Determine scope and severity

#### Phase 3: Containment
1. **Isolate Resources**: Security group modifications
2. **Revoke Access**: Disable compromised credentials
3. **Create Snapshots**: Preserve evidence

#### Phase 4: Eradication
1. **Remove Threats**: Clean infected resources
2. **Patch Vulnerabilities**: Apply security updates
3. **Update Security Controls**: Strengthen defenses

#### Phase 5: Recovery
1. **Restore Services**: Bring systems back online
2. **Monitor**: Enhanced monitoring during recovery
3. **Validate**: Ensure systems are secure

#### Phase 6: Lessons Learned
1. **Document**: Create incident report
2. **Review**: Analyze response effectiveness
3. **Improve**: Update procedures and controls

### Automated Response Actions

```yaml
SecurityEventLambda:
  Type: AWS::Lambda::Function
  Properties:
    FunctionName: security-incident-response
    Runtime: python3.9
    Handler: incident_response.handler
    Code:
      ZipFile: |
        import boto3
        import json
        
        def handler(event, context):
            # Parse GuardDuty finding
            finding = json.loads(event['Records'][0]['Sns']['Message'])
            
            if finding['severity'] >= 7.0:  # High severity
                # Isolate instance
                ec2 = boto3.client('ec2')
                instance_id = finding['service']['resourceRole']['detailType']['instanceId']
                
                # Create isolation security group
                isolation_sg = create_isolation_security_group(ec2)
                
                # Replace instance security groups
                ec2.modify_instance_attribute(
                    InstanceId=instance_id,
                    Groups=[isolation_sg]
                )
                
                # Send notification
                send_notification(finding)
            
            return {'statusCode': 200}
```

## Compliance and Governance

### Compliance Frameworks

#### SOC 2 Type II Compliance
- **Security**: Logical and physical access controls
- **Availability**: System availability monitoring
- **Processing Integrity**: Data processing accuracy
- **Confidentiality**: Data protection measures
- **Privacy**: Personal information handling

#### PCI DSS Compliance
- **Network Security**: Firewall configuration
- **Data Protection**: Encryption of cardholder data
- **Access Control**: Restricted access to systems
- **Monitoring**: Regular security testing
- **Information Security**: Security policies and procedures

### Security Governance

#### Security Policies
1. **Password Policy**: Complexity and rotation requirements
2. **Access Control Policy**: User access management
3. **Data Classification Policy**: Data handling procedures
4. **Incident Response Policy**: Security incident procedures

#### Regular Security Reviews
1. **Quarterly**: Access reviews and policy updates
2. **Semi-annually**: Penetration testing
3. **Annually**: Security architecture review
4. **Continuously**: Automated security scanning

## Security Automation

### AWS Security Hub

```yaml
SecurityHub:
  Type: AWS::SecurityHub::Hub
  Properties:
    Tags:
      - Key: Name
        Value: amazon-cloud-project-security-hub

SecurityHubStandards:
  Type: AWS::SecurityHub::StandardsSubscription
  Properties:
    StandardsArn: !Sub 'arn:aws:securityhub:::ruleset/finding-format/aws-foundational-security-standard/v/1.0.0'
```

### AWS GuardDuty

```yaml
GuardDuty:
  Type: AWS::GuardDuty::Detector
  Properties:
    Enable: true
    FindingPublishingFrequency: FIFTEEN_MINUTES
    DataSources:
      S3Logs:
        Enable: true
      Kubernetes:
        AuditLogs:
          Enable: true
      MalwareProtection:
        ScanEc2InstanceWithFindings:
          EbsVolumes: true
```

### AWS Inspector

```yaml
InspectorAssessmentTarget:
  Type: AWS::Inspector::AssessmentTarget
  Properties:
    AssessmentTargetName: amazon-cloud-project-assessment-target
    ResourceGroupArn: !Ref InspectorResourceGroup

InspectorAssessmentTemplate:
  Type: AWS::Inspector::AssessmentTemplate
  Properties:
    AssessmentTemplateName: amazon-cloud-project-assessment-template
    AssessmentTargetArn: !Ref InspectorAssessmentTarget
    DurationInSeconds: 3600
    RulesPackageArns:
      - arn:aws:inspector:us-east-1:316112463485:rulespackage/0-gEjTy7T7  # Security Best Practices
      - arn:aws:inspector:us-east-1:316112463485:rulespackage/0-rExsr2X8  # Network Reachability
      - arn:aws:inspector:us-east-1:316112463485:rulespackage/0-R01qwB5Q  # Runtime Behavior Analysis
```

This comprehensive security guide provides the foundation for implementing enterprise-grade security in the Amazon Cloud Project. Regular reviews and updates of these security measures ensure ongoing protection against evolving threats.