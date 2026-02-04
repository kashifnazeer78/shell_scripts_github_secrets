#!/bin/bash

# Script to sync .env secrets to GitHub environment secrets and local environment variables
# Usage: ./sync-secrets.sh [dev|staging|production] [--dry-run]

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
ENV_FILE=".env"
REPO_OWNER="NoorKada"  # Set your GitHub username/org
REPO_NAME="server"   # Set your repository name
GITHUB_TOKEN="" # Set your GitHub token or use environment variable
DRY_RUN=false

# Function to display usage
usage() {
    echo "Usage: $0 [dev|staging|production|all] [--dry-run]"
    echo "Example: $0 dev"
    echo "Example: $0 all  # Updates all environments"
    echo "Example: $0 staging --dry-run  # Test without uploading"
    exit 1
}

# Function to check prerequisites
check_prerequisites() {
    if [ ! -f "$ENV_FILE" ]; then
        echo -e "${RED}Error: $ENV_FILE file not found${NC}"
        exit 1
    fi

    if ! command -v gh &> /dev/null; then
        echo -e "${RED}Error: GitHub CLI (gh) is not installed${NC}"
        echo "Install it from: https://cli.github.com/"
        exit 1
    fi

    # Check if authenticated with GitHub CLI
    if ! gh auth status &> /dev/null; then
        echo -e "${RED}Error: Not authenticated with GitHub CLI${NC}"
        echo "Run: gh auth login"
        exit 1
    fi
}

# Function to get repository info
get_repo_info() {
    if [ -z "$REPO_OWNER" ] || [ -z "$REPO_NAME" ]; then
        # Try to get from git remote
        if git remote get-url origin &> /dev/null; then
            REMOTE_URL=$(git remote get-url origin)
            # Extract owner and repo from URL
            if [[ $REMOTE_URL =~ github.com[:/]([^/]+)/([^/.]+) ]]; then
                REPO_OWNER="${BASH_REMATCH[1]}"
                REPO_NAME="${BASH_REMATCH[2]}"
                echo -e "${GREEN}Detected repository: $REPO_OWNER/$REPO_NAME${NC}"
            fi
        fi
    fi

    if [ -z "$REPO_OWNER" ] || [ -z "$REPO_NAME" ]; then
        echo -e "${RED}Error: Could not determine repository${NC}"
        echo "Please set REPO_OWNER and REPO_NAME in the script"
        exit 1
    fi
}

# Function to add secrets to GitHub environment
add_to_github_environment() {
    local environment=$1
    local key=$2
    local value=$3

    if [ "$DRY_RUN" = true ]; then
        echo -e "${YELLOW}[DRY RUN] Would add $key to GitHub environment: $environment${NC}"
        echo -e "${GREEN}✓ [DRY RUN] $key (value length: ${#value} chars)${NC}"
        return 0
    fi

    echo -e "${YELLOW}Adding $key to GitHub environment: $environment${NC}"
    
    # Use GitHub CLI to set environment secret
    # Using --body flag instead of pipe for better reliability
    if gh secret set "$key" \
        --repo "$REPO_OWNER/$REPO_NAME" \
        --env "$environment" \
        --body "$value" 2>&1; then
        echo -e "${GREEN}✓ Added $key to $environment${NC}"
    else
        local exit_code=$?
        echo -e "${RED}✗ Failed to add $key to $environment (exit code: $exit_code)${NC}"
        echo -e "${YELLOW}  Continuing with next secret...${NC}"
    fi
}

# Function to export to local environment
export_to_local() {
    local key=$1
    local value=$2
    
    export "$key"="$value"
    echo -e "${GREEN}✓ Exported $key to local environment${NC}"
}

# Function to process .env file for a specific environment
process_env_file() {
    local environment=$1
    
    echo -e "\n${GREEN}=== Processing environment: $environment ===${NC}\n"
    
    # Read .env file and process each line
    while IFS= read -r line || [ -n "$line" ]; do
        # Skip comments and empty lines
        if [[ $line =~ ^#.*$ ]] || [[ -z "${line// }" ]]; then
            continue
        fi
        
        # Parse key=value
        if [[ $line =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
            key="${BASH_REMATCH[1]}"
            value="${BASH_REMATCH[2]}"
            
            # Remove quotes if present
            value="${value%\"}"
            value="${value#\"}"
            value="${value%\'}"
            value="${value#\'}"
            
            # Add to GitHub environment
            add_to_github_environment "$environment" "$key" "$value"
            
            # Export to local environment
            export_to_local "$key" "$value"
        fi
    done < "$ENV_FILE"
}

# Function to save to shell profile
save_to_profile() {
    echo -e "\n${YELLOW}Do you want to add these to your shell profile? (y/n)${NC}"
    read -r response
    
    if [[ "$response" =~ ^[Yy]$ ]]; then
        PROFILE_FILE="$HOME/.bashrc"
        
        if [ -f "$HOME/.zshrc" ]; then
            PROFILE_FILE="$HOME/.zshrc"
        fi
        
        echo -e "\n# Environment variables from .env (added $(date))" >> "$PROFILE_FILE"
        
        while IFS= read -r line || [ -n "$line" ]; do
            if [[ $line =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
                key="${BASH_REMATCH[1]}"
                value="${BASH_REMATCH[2]}"
                value="${value%\"}"
                value="${value#\"}"
                value="${value%\'}"
                value="${value#\'}"
                echo "export $key=\"$value\"" >> "$PROFILE_FILE"
            fi
        done < "$ENV_FILE"
        
        echo -e "${GREEN}✓ Added to $PROFILE_FILE${NC}"
        echo -e "${YELLOW}Run 'source $PROFILE_FILE' to load them${NC}"
    fi
}

# Main script
main() {
    echo -e "${GREEN}=== GitHub Environment Secrets Sync ===${NC}\n"
    
    # Check prerequisites
    check_prerequisites
    
    # Get repository info
    get_repo_info
    
    # Check arguments
    if [ $# -eq 0 ]; then
        usage
    fi
    
    ENVIRONMENT=$1
    
    # Check for dry-run flag
    if [ $# -ge 2 ] && [ "$2" = "--dry-run" ]; then
        DRY_RUN=true
        echo -e "${YELLOW}=== DRY RUN MODE - No changes will be made ===${NC}\n"
    fi
    
    # Process based on environment argument
    case $ENVIRONMENT in
        dev|staging|production)
            process_env_file "$ENVIRONMENT"
            ;;
        all)
            process_env_file "dev"
            process_env_file "staging"
            process_env_file "production"
            ;;
        *)
            echo -e "${RED}Error: Invalid environment${NC}"
            usage
            ;;
    esac
    
    # Ask to save to profile (skip in dry-run mode)
    if [ "$DRY_RUN" = false ]; then
        save_to_profile
    fi
    
    echo -e "\n${GREEN}=== Sync Complete ===${NC}"
}

# Run main function
main "$@"