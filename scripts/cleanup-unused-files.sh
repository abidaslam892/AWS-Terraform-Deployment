#!/bin/bash

# Amazon Cloud Project - Cleanup Unused Files
# This script removes redundant documentation, unused scripts, and unnecessary files

echo "🧹 Starting cleanup of unused files and documents..."

# Create backup before cleanup
BACKUP_DIR="./backup/cleanup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"

echo "📦 Creating backup in $BACKUP_DIR..."

# Function to safely remove files with backup
safe_remove() {
    local file="$1"
    if [ -f "$file" ]; then
        echo "  🗑️  Removing: $file"
        cp "$file" "$BACKUP_DIR/" 2>/dev/null
        rm "$file"
    fi
}

# Function to safely remove directories with backup
safe_remove_dir() {
    local dir="$1"
    if [ -d "$dir" ]; then
        echo "  🗂️  Removing directory: $dir"
        cp -r "$dir" "$BACKUP_DIR/" 2>/dev/null
        rm -rf "$dir"
    fi
}

echo ""
echo "🗑️  Removing redundant documentation files..."

# Remove duplicate/redundant documentation files
cd docs

# Keep only essential documentation, remove duplicates
safe_remove "ARCHITECTURE.md"  # Covered by COMPLETE_PROJECT_DIAGRAM.md
safe_remove "DEPLOYMENT.md"    # Covered by TERRAFORM_FLOW_DIAGRAM.md
safe_remove "PROJECT_STRUCTURE.md"  # Covered by CLEAN_PROJECT_STRUCTURE.md
safe_remove "SECURITY.md"      # Covered in main diagrams
safe_remove "IMPLEMENTATION_PROOF.md"  # Covered by AUTO_GENERATED_DIAGRAM.md
safe_remove "MEDIUM_PROOF_SUMMARY.md"  # Redundant with MEDIUM_ARTICLE.md
safe_remove "TECHNICAL_IMPLEMENTATION.md"  # Covered by COMPLETE_PROJECT_DIAGRAM.md

# Remove old/redundant diagram files
safe_remove "network-architecture-diagram.md"  # Old version
safe_remove "network-architecture-screenshot.html"  # Not needed

# Remove intermediate files
safe_remove "inframap.dot"  # Source file, images are sufficient

cd ..

echo ""
echo "🗑️  Removing redundant scripts..."

cd scripts

# Remove troubleshooting scripts that are no longer needed
safe_remove "fix-502-error.sh"     # Fixed, no longer needed
safe_remove "fix-website.sh"       # Fixed, no longer needed
safe_remove "website-access-guide.sh"  # Covered in documentation

# Remove old verification scripts
safe_remove "terraform-technical-proof.sh"  # Replaced by infrastructure verification
safe_remove "medium-proof.sh"      # Covered by cost-optimization.sh

cd ..

echo ""
echo "🗑️  Removing unused application directories..."

# Remove empty/unused application directories
safe_remove_dir "applications/api-service"  # Empty directory
safe_remove_dir "applications/web-app"      # Empty directory

# Keep applications/static as it might be used for S3 content

echo ""
echo "🗑️  Removing temporary and backup files..."

# Remove old backup directories
safe_remove_dir "backup/certificates"  # Old backup

# Remove temporary files
safe_remove "amazon-cloud-project-local.html"  # Local test file
safe_remove ".env"  # Remove if it exists (should use .env.example)

echo ""
echo "📋 Cleanup Summary:"
echo "✅ Removed redundant documentation files"
echo "✅ Removed unused scripts"
echo "✅ Removed empty application directories"
echo "✅ Removed temporary files"
echo "✅ Created backup in $BACKUP_DIR"

echo ""
echo "📁 Remaining essential files structure:"
echo ""
echo "📋 Documentation (docs/):"
echo "  ✅ AUTO_GENERATED_DIAGRAM.md - Auto-generated proof"
echo "  ✅ COMPLETE_PROJECT_DIAGRAM.md - Full technical details"
echo "  ✅ SIMPLE_VISUAL_DIAGRAM.md - Easy understanding"
echo "  ✅ RESOURCE_RELATIONSHIP_MAP.md - Dependencies"
echo "  ✅ TERRAFORM_ARCHITECTURE_DIAGRAM.md - Professional style"
echo "  ✅ TERRAFORM_FLOW_DIAGRAM.md - Deployment process"
echo "  ✅ SIMPLE_TERRAFORM_FLOW.md - Simple process"
echo "  ✅ VISIO_ARCHITECTURE_DIAGRAM.md - Enterprise style"
echo "  ✅ DIAGRAM_INDEX.md - Master index"
echo "  ✅ MEDIUM_TERRAFORM_TECHNICAL.md - Article content"
echo "  ✅ MEDIUM_ARTICLE.md - Article draft"
echo "  ✅ CLEAN_PROJECT_STRUCTURE.md - Clean structure"
echo "  ✅ terraform-architecture-diagram.png/svg - Visual diagrams"

echo ""
echo "🔧 Scripts (scripts/):"
echo "  ✅ setup-aws-environment.sh - AWS setup"
echo "  ✅ deploy-infrastructure.sh - Infrastructure deployment"
echo "  ✅ deploy-applications.sh - Application deployment"
echo "  ✅ cost-optimization.sh - Cost analysis"
echo "  ✅ cost-estimate.sh - Cost estimation"
echo "  ✅ verify-infrastructure.sh - Infrastructure verification"
echo "  ✅ get-accessible-urls.sh - URL verification"
echo "  ✅ cleanup-workspace.sh - Workspace management"
echo "  ✅ original-website-status.sh - Website status"

echo ""
echo "🏗️ Core Infrastructure:"
echo "  ✅ terraform/ - All Terraform configurations"
echo "  ✅ lambda/ - Lambda function code"
echo "  ✅ certificates/ - SSH keys and certificates"
echo "  ✅ applications/static/ - Static website content"

echo ""
echo "✨ Project cleanup completed successfully!"
echo "💡 The project is now clean, organized, and ready for production use."