#!/bin/bash

echo "🌐 AMAZON CLOUD PROJECT - ACCESSIBLE URLS"
echo "=========================================="
echo ""

# Application Load Balancer URL
ALB_URL=$(aws elbv2 describe-load-balancers --query 'LoadBalancers[0].DNSName' --output text)
echo "🔗 1. APPLICATION LOAD BALANCER (Main Web App)"
echo "   URL: http://$ALB_URL"
echo "   Status: $(aws elbv2 describe-load-balancers --query 'LoadBalancers[0].State.Code' --output text)"
echo "   Purpose: Load-balanced web application"
echo ""

# API Gateway URL
API_ID=$(aws apigateway get-rest-apis --query 'items[?name==`amazon-cloud-project-dev-api`].id' --output text)
echo "🔗 2. API GATEWAY (Serverless API)"
echo "   URL: https://$API_ID.execute-api.us-east-1.amazonaws.com/dev"
echo "   Health Check: https://$API_ID.execute-api.us-east-1.amazonaws.com/dev/health"
echo "   Purpose: Lambda-based REST API"
echo ""

# S3 Static Website URL
S3_BUCKET="amazon-cloud-project-dev-static-36610a7b"
echo "🔗 3. S3 STATIC WEBSITE"
echo "   URL: http://$S3_BUCKET.s3-website-us-east-1.amazonaws.com"
echo "   Purpose: Static content hosting"
echo ""

# CloudFront Distribution (if exists)
CF_DOMAIN=$(aws cloudfront list-distributions --query 'DistributionList.Items[0].DomainName' --output text 2>/dev/null)
if [ "$CF_DOMAIN" != "None" ] && [ "$CF_DOMAIN" != "" ]; then
    echo "🔗 4. CLOUDFRONT DISTRIBUTION (CDN)"
    echo "   URL: https://$CF_DOMAIN"
    echo "   Purpose: Global content delivery network"
    echo ""
fi

echo "🧪 QUICK TESTING COMMANDS"
echo "=========================="
echo ""
echo "# Test Load Balancer"
echo "curl -I http://$ALB_URL"
echo ""
echo "# Test API Gateway Health"
echo "curl https://$API_ID.execute-api.us-east-1.amazonaws.com/dev/health"
echo ""
echo "# Test S3 Static Site"
echo "curl -I http://$S3_BUCKET.s3-website-us-east-1.amazonaws.com"
echo ""

echo "📊 URL VERIFICATION STATUS"
echo "=========================="
echo ""

# Test ALB
echo -n "🔍 Testing Load Balancer... "
if curl -s -o /dev/null -w "%{http_code}" http://$ALB_URL | grep -q "200\|301\|302"; then
    echo "✅ WORKING"
else
    echo "❌ NOT RESPONDING"
fi

# Test API Gateway
echo -n "🔍 Testing API Gateway... "
if curl -s -o /dev/null -w "%{http_code}" https://$API_ID.execute-api.us-east-1.amazonaws.com/dev/health | grep -q "200"; then
    echo "✅ WORKING"
else
    echo "❌ NOT RESPONDING"
fi

# Test S3 Website
echo -n "🔍 Testing S3 Website... "
if curl -s -o /dev/null -w "%{http_code}" http://$S3_BUCKET.s3-website-us-east-1.amazonaws.com | grep -q "200\|301\|302"; then
    echo "✅ WORKING"
else
    echo "❌ NOT RESPONDING"
fi

echo ""
echo "🎯 RECOMMENDED TESTING ORDER:"
echo "1. Start with S3 Static Website (fastest to load)"
echo "2. Test API Gateway health endpoint"
echo "3. Test Load Balancer (may take time if instances are scaling up)"
echo ""
echo "📝 NOTE: If Load Balancer shows '503 Service Unavailable',"
echo "   it means Auto Scaling Group is starting instances (Min=0 config)"
echo "   Wait 2-3 minutes for instances to launch and become healthy."