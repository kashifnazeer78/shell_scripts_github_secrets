#!/bin/bash

# Script to create GitHub environments
REPO="NoorKada/server"

echo "=== Creating GitHub Environments for $REPO ==="
echo ""

for env in dev staging production; do
    echo "Creating environment: $env"
    gh api --method PUT "repos/$REPO/environments/$env" \
        --field wait_timer=0 \
        --field prevent_self_review=false 2>&1
    
    if [ $? -eq 0 ]; then
        echo "✓ Created $env environment"
    else
        echo "✗ Failed to create $env (may already exist or lack permissions)"
    fi
    echo ""
done

echo "=== Listing environments ==="
gh api "repos/$REPO/environments" | grep -E '"name"|"id"' || echo "No environments found or error occurred"