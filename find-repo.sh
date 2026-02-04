#!/bin/bash

echo "=== Finding your GitHub repositories ==="
echo ""

# List all repos for the authenticated user
echo "Your repositories:"
gh repo list NoorKada --limit 20

echo ""
echo "=== Current git remote (if in a repo) ==="
git remote -v 2>/dev/null || echo "Not in a git repository"