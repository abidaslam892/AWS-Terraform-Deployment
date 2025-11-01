#!/bin/bash

echo "🧹 Amazon Cloud Project Workspace Cleanup"
echo "=========================================="

# Navigate to project root
cd /home/abid/Amazon-Cloud-Project

echo "📊 Current workspace structure analysis..."

# Remove unused/empty directories
echo "🗂️  Removing empty directories..."

# Remove empty infrastructure directory (Terraform handles infrastructure)
if [ -d "infrastructure" ] && [ -z "$(ls -A infrastructure)" ]; then
    rm -rf infrastructure
    echo "   ✅ Removed empty 'infrastructure' directory"
fi

# Remove empty monitoring directory (CloudWatch is handled in Terraform)
if [ -d "monitoring" ] && [ -z "$(ls -A monitoring)" ]; then
    rm -rf monitoring
    echo "   ✅ Removed empty 'monitoring' directory"
fi

# Remove empty api-service directory
if [ -d "applications/api-service" ] && [ -z "$(ls -A applications/api-service)" ]; then
    rm -rf applications/api-service
    echo "   ✅ Removed empty 'applications/api-service' directory"
fi

# Remove CloudFormation directory (we're using Terraform)
echo "🔄 Removing redundant CloudFormation files (using Terraform instead)..."
if [ -d "cloudformation" ]; then
    rm -rf cloudformation
    echo "   ✅ Removed 'cloudformation' directory (redundant with Terraform)"
fi

# Clean up certificate files (these should be in AWS Certificate Manager)
echo "🔐 Cleaning up certificate files..."
if [ -f "certificates/certificate.pem" ] || [ -f "certificates/private-key.pem" ]; then
    echo "   ⚠️  Moving certificates to backup (use AWS Certificate Manager instead)"
    mkdir -p backup/certificates
    mv certificates/*.pem backup/certificates/ 2>/dev/null || true
    echo "   ✅ Certificates backed up to backup/certificates/"
fi

# Remove unnecessary environment files if they're duplicates
echo "⚙️  Checking environment configuration..."
if [ -f ".env" ] && [ -f ".env.example" ]; then
    echo "   ℹ️  Both .env and .env.example exist - keeping both"
fi

# Remove any log files that might have been created
echo "📝 Cleaning up log files..."
find . -name "*.log" -type f -delete 2>/dev/null || true
find . -name "terraform.tfstate.backup*" -type f -delete 2>/dev/null || true
echo "   ✅ Removed log files and Terraform backup states"

# Remove any temporary files
echo "🧽 Removing temporary files..."
find . -name ".DS_Store" -type f -delete 2>/dev/null || true
find . -name "Thumbs.db" -type f -delete 2>/dev/null || true
find . -name "*.tmp" -type f -delete 2>/dev/null || true
echo "   ✅ Removed temporary system files"

echo ""
echo "📊 Workspace cleanup completed!"
echo ""
echo "🎯 Simplified Amazon Cloud Project Structure:"
echo "├── 📁 applications/"
echo "│   ├── 📁 static/           # Static web content"
echo "│   └── 📁 web-app/          # Node.js application"
echo "├── 📁 certificates/         # SSL certificates (backup)"
echo "├── 📁 docs/                 # Documentation"
echo "├── 📁 lambda/               # Lambda function code"
echo "├── 📁 scripts/              # Deployment and utility scripts"
echo "├── 📁 terraform/            # Infrastructure as Code"
echo "├── 📄 README.md             # Project documentation"
echo "├── 📄 QUICK_START.md        # Getting started guide"
echo "└── 📄 .env.example          # Environment configuration template"
echo ""
echo "✅ The workspace is now clean, smart, and easy to understand!"
echo "✅ All infrastructure is managed through Terraform"
echo "✅ Redundant CloudFormation files removed"
echo "✅ Empty directories cleaned up"
echo "✅ Focus on essential files only"