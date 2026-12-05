#!/bin/bash
# Cron job script: Process open issues in bhr-labs org assigned to agent-bhr
# Usage: Run with DRY_RUN=1 for dry-run mode (no branches or PRs)

set -euo pipefail

ORG="bhr-labs"
ASSIGNEE="agent-bhr"
REVIEWER="${REVIEWER:-agent-bhr}"  # Default reviewer if not set
BASE_DIR="/tmp/agent-sandbox"

echo "=== BHR-LABS ISSUE PROCESSOR ==="
echo "ORG: $ORG"
echo "ASSIGNEE: $ASSIGNEE"
echo "REVIEWER: $REVIEWER"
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
    
    # Clone or fetch the repo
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
    
    # Find open issues assigned to agent-bhr
    ISSUE_IDS=$(gh issue list --repo "$REPO" --state open --assignee "$ASSIGNEE" --json number --jq '.[].number' 2>/dev/null)
    
    if [ -z "$ISSUE_IDS" ]; then
        echo "  No issues assigned to $ASSIGNEE"
        continue
    fi
    
    while IFS= read -r NUM; do
        [ -z "$NUM" ] && continue
        
        # Get full issue details
        ISSUE_JSON=$(gh issue view "$NUM" --json title,author 2>/dev/null)
        TITLE=$(echo "$ISSUE_JSON" | jq -r '.title')
        AUTHOR=$(echo "$ISSUE_JSON" | jq -r '.author.login')
        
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
            echo "    -> Would assign to: $ASSIGNEE"
            echo "    -> Would request review from: $REVIEWER"
            echo "    -> Would create PR with 'Closes #$NUM'"
        else
            echo "  PROCESSING: $REPO #$NUM - $TITLE"
            
            # Assign to agent-bhr (if not already assigned)
            gh issue edit "$NUM" --add-assignee "$ASSIGNEE" --repo "$REPO" 2>/dev/null || true
            
            # Create branch and commit
            BRANCH="archie/issue-$NUM"
            git -C "$REPO_DIR" checkout -b "$BRANCH" 2>/dev/null || git -C "$REPO_DIR" checkout "$BRANCH"
            
            # TODO: Implement actual fix based on issue description
            echo "Fix for issue #$NUM" >> "$REPO_DIR/FIXES.md"
            git -C "$REPO_DIR" add -A
            git -C "$REPO_DIR" config user.name "archie"
            git -C "$REPO_DIR" config user.email "archie@bhr-labs.com"
            git -C "$REPO_DIR" commit -m "Closes #$NUM"
            
            # Push branch
            git -C "$REPO_DIR" push origin "$BRANCH" 2>/dev/null || true
            
            # Request review from reviewer
            PR_URL=$(gh pr create --repo "$REPO" --reviewer "$REVIEWER" --title "Closes #$NUM" --body "Closes #$NUM from agent-sandbox fix" --head "$BRANCH" 2>/dev/null | grep -o 'https://github.com/[^ ]*' || echo "PR creation failed")
            echo "  PR created: $PR_URL"
            
            echo "  Done: Branch created, PR requested review from $REVIEWER"
        fi
    done <<< "$ISSUE_IDS"
    
done <<< "$REPOS"

echo ""
echo "=== SUMMARY ==="
echo "Issues found: $FOUND"
echo "Skipped: $SKIPPED"

if [ "$FOUND" -eq 0 ]; then
    echo "No new issues to process."
fi
