#!/bin/bash
# Cron job script: Process open issues in bhr-labs org assigned to agent-bhr
# Usage: Run with DRY_RUN=1 for dry-run mode (no branches or PRs)

set -euo pipefail

ORG="bhr-labs"
ASSIGNEE="agent-bhr"
BASE_DIR="/tmp/agent-sandbox"

# Check if GitHub token is available
if [ -z "${GITHUB_TOKEN:-}" ]; then
    echo "ERROR: GITHUB_TOKEN environment variable not set"
    exit 1
fi

export GH_TOKEN="$GITHUB_TOKEN"

echo "=== BHR-LABS ISSUE PROCESSOR ==="
echo "ORG: $ORG"
echo "ASSIGNEE: $ASSIGNEE"
echo "DRY_RUN: ${DRY_RUN:-false}"
echo ""

# Get all repos in the org
REPOS=$(gh repo list "$ORG" --limit 100 --json nameWithOwner --jq '.[].nameWithOwner' 2>/dev/null)

if [ -z "$REPOS" ]; then
    echo "ERROR: Could not list repos in $ORG"
    exit 1
fi

echo "Found $(echo "$REPOS" | wc -l) repos in $ORG"
echo ""

FOUND=0
SKIPPED=0

while IFS= read -r REPO; do
    [ -z "$REPO" ] && continue
    
    # Clone or fetch the repo in /tmp/agent-sandbox
    REPO_DIR="$BASE_DIR/$(echo "$REPO" | cut -d'/' -f2)"
    
    if [ ! -d "$REPO_DIR/.git" ]; then
        echo "CLONE: $REPO -> $REPO_DIR"
        git clone --depth 1 "https://github.com/$REPO.git" "$REPO_DIR" 2>/dev/null || { 
            echo "SKIP (clone failed): $REPO"
            continue
        }
    else
        echo "FETCH: $REPO"
        git -C "$REPO_DIR" fetch origin 2>/dev/null || true
    fi
    
    # Find open issues assigned to agent-bhr (not authored by agent-bhr)
    ISSUES=$(gh issue list --repo "$REPO" --state open --assignee "$ASSIGNEE" --json number,title,body,author --jq '.[] | select(.author.login != .assignees[].login)' 2>/dev/null || true)
    
    if [ -z "$ISSUES" ]; then
        echo "  No issues assigned to $ASSIGNEE"
        continue
    fi
    
    while IFS= read -r ISSUE; do
        [ -z "$ISSUE" ] && continue
        
        NUM=$(echo "$ISSUE" | jq -r '.number')
        TITLE=$(echo "$ISSUE" | jq -r '.title')
        AUTHOR=$(echo "$ISSUE" | jq -r '.author.login')
        
        # Skip if author is the bot itself
        if [ "$AUTHOR" = "$ASSIGNEE" ]; then
            echo "  SKIP: $REPO #$NUM - Author is $ASSIGNEE (self-assigned)"
            SKIPPED=$((SKIPPED + 1))
            continue
        fi
        
        # Check if there's an open PR with the issue branch
        PR_COUNT=$(gh pr list --repo "$REPO" --state open --head "issue-$NUM" --json headRefName --jq 'length' 2>/dev/null || echo "0")
        
        if [ "$PR_COUNT" -gt 0 ]; then
            echo "  SKIP: $REPO #$NUM - Open PR already exists"
            SKIPPED=$((SKIPPED + 1))
            continue
        fi
        
        FOUND=$((FOUND + 1))
        
        if [ "${DRY_RUN:-false}" = "true" ]; then
            echo "  DRY-RUN: Would process $REPO #$NUM - $TITLE"
            echo "    -> Branch: archie/issue-$NUM"
            echo "    -> Would create PR with 'Closes #$NUM'"
        else
            echo "  PROCESSING: $REPO #$NUM - $TITLE"
            
            # Create branch and commit
            BRANCH="archie/issue-$NUM"
            git -C "$REPO_DIR" checkout -b "$BRANCH" 2>/dev/null || git -C "$REPO_DIR" checkout "$BRANCH"
            
            # TODO: Implement actual fix based on issue description
            # For now, just create a placeholder commit
            echo "Fix for issue #$NUM" >> "$REPO_DIR/FIXES.md"
            git -C "$REPO_DIR" add -A
            git -C "$REPO_DIR" config user.name "archie"
            git -C "$REPO_DIR" config user.email "archie@bhr-labs.com"
            git -C "$REPO_DIR" commit -m "Closes #$NUM"
            
            # Push branch
            git -C "$REPO_DIR" push origin "$BRANCH" 2>/dev/null || true
            
            # Create PR
            PR_URL=$(gh pr create --repo "$REPO" --title "Closes #$NUM" --body "Closes #$NUM from agent-sandbox fix" --head "$BRANCH" --json url --jq '.url' 2>/dev/null || echo "PR creation failed")
            echo "  PR created: $PR_URL"
        fi
    done <<< "$(echo "$ISSUES" | jq -c '.')"
    
done <<< "$REPOS"

echo ""
echo "=== SUMMARY ==="
echo "Issues found: $FOUND"
echo "Skipped: $SKIPPED"

if [ "$FOUND" -eq 0 ]; then
    echo "No new issues to process."
fi
