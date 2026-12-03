#!/bin/bash
# Script to modify bhr-labs-issue-processor cron job
# Change schedule from 0 4 * * * to 30 5 * * * (5:30 AM)
# Add a few enhancements

echo "=== Hermes Cron Job Modifier ==="
echo ""
echo "Current cron job: bhr-labs-issue-processor"
echo "Current schedule: 0 4 * * * (4:00 AM daily)"
echo ""
echo "Proposed changes:"
echo "  - New schedule: 30 5 * * * (5:30 AM daily)"
echo "  - Added: continuity: true (for deduplication)"
echo "  - Added: wrap_response: off (cleaner output)"
echo ""

# Step 1: List current cron jobs
echo "--- Listing current cron jobs ---"
hermes cron list
echo ""

# Step 2: Pause the existing job
echo "--- Pausing existing job ---"
hermes cron pause bhr-labs-issue-processor
echo ""

# Step 3: Remove the old job
echo "--- Removing old job ---"
hermes cron remove bhr-labs-issue-processor
echo ""

# Step 4: Create new job with updated schedule
echo "--- Creating new job at 5:30 AM ---"
hermes cron create "30 5 * * *" --name "bhr-labs-issue-processor" \
  --prompt "Process open issues from bhr-labs repositories. List open issues, categorize by type, and provide a summary." \
  --continuity true \
  --wrap-response off \
  --deliver origin
echo ""

echo "=== Done! New cron job created at 5:30 AM ==="
