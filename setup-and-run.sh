#!/bin/bash

set -e  # Exit on error

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Generate unique suffix for resources
SUFFIX=$(date +%s)
QUEUE_NAME="scheduler-demo-queue-${SUFFIX}"
SCHEDULE_NAME="scheduler-demo-schedule-${SUFFIX}"
ROLE_NAME="scheduler-demo-role-${SUFFIX}"
POLICY_NAME="scheduler-demo-policy-${SUFFIX}"

echo -e "${BLUE}=====================================${NC}"
echo -e "${BLUE}AWS EventBridge Scheduler + SQS Demo${NC}"
echo -e "${BLUE}=====================================${NC}"

# Step 1: Login to AWS
echo -e "\n${GREEN}[1/6] Logging in to AWS sandbox1...${NC}"
aws-login sandbox1

# Set AWS profile for all subsequent commands
export AWS_PROFILE=sandbox1

# Get AWS account ID and region
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
AWS_REGION=$(aws configure get region || echo "us-east-1")
echo "Account ID: ${AWS_ACCOUNT_ID}"
echo "Region: ${AWS_REGION}"

# Step 2: Create SQS Queue
echo -e "\n${GREEN}[2/6] Creating SQS queue: ${QUEUE_NAME}${NC}"
QUEUE_URL=$(aws sqs create-queue \
    --queue-name "${QUEUE_NAME}" \
    --query 'QueueUrl' \
    --output text)
echo "Queue URL: ${QUEUE_URL}"

# Get Queue ARN
QUEUE_ARN=$(aws sqs get-queue-attributes \
    --queue-url "${QUEUE_URL}" \
    --attribute-names QueueArn \
    --query 'Attributes.QueueArn' \
    --output text)
echo "Queue ARN: ${QUEUE_ARN}"

# Step 3: Create IAM Role for EventBridge Scheduler
echo -e "\n${GREEN}[3/6] Creating IAM role: ${ROLE_NAME}${NC}"

# Create trust policy document
TRUST_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "scheduler.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF
)

# Create the role
ROLE_ARN=$(aws iam create-role \
    --role-name "${ROLE_NAME}" \
    --assume-role-policy-document "${TRUST_POLICY}" \
    --query 'Role.Arn' \
    --output text)
echo "Role ARN: ${ROLE_ARN}"

# Step 4: Attach inline policy to allow sending messages to SQS
echo -e "\n${GREEN}[4/6] Attaching SQS permissions to role...${NC}"

PERMISSION_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "sqs:SendMessage"
      ],
      "Resource": "${QUEUE_ARN}"
    }
  ]
}
EOF
)

aws iam put-role-policy \
    --role-name "${ROLE_NAME}" \
    --policy-name "${POLICY_NAME}" \
    --policy-document "${PERMISSION_POLICY}"
echo "Policy attached successfully"

# Wait for IAM role to propagate
echo "Waiting for IAM role to propagate..."
sleep 10

# Step 5: Create EventBridge Scheduler
echo -e "\n${GREEN}[5/6] Creating EventBridge Scheduler: ${SCHEDULE_NAME}${NC}"

# Create the schedule with rate(1 minute) - using dynamic scheduled time
aws scheduler create-schedule \
    --name "${SCHEDULE_NAME}" \
    --schedule-expression "rate(1 minute)" \
    --flexible-time-window Mode=OFF \
    --target "{
        \"Arn\": \"${QUEUE_ARN}\",
        \"RoleArn\": \"${ROLE_ARN}\",
        \"Input\": \"{\\\"scheduled_time\\\": \\\"<aws.scheduler.scheduled-time>\\\", \\\"execution_id\\\": \\\"<aws.scheduler.execution-id>\\\", \\\"message\\\": \\\"Hello from EventBridge Scheduler!\\\"}\"
    }"

echo "Schedule created successfully"
echo "Schedule will trigger every 1 minute"

# Save resource names to a file for cleanup
RESOURCE_FILE=".scheduler-demo-resources-${SUFFIX}.txt"
cat > "${RESOURCE_FILE}" <<EOF
SCHEDULE_NAME=${SCHEDULE_NAME}
QUEUE_URL=${QUEUE_URL}
ROLE_NAME=${ROLE_NAME}
POLICY_NAME=${POLICY_NAME}
AWS_REGION=${AWS_REGION}
EOF

echo -e "\n${BLUE}Resource information saved to: ${RESOURCE_FILE}${NC}"
echo -e "${BLUE}To cleanup resources later, run: ./cleanup.sh ${RESOURCE_FILE}${NC}"

# Step 6: Start SQS Consumer
echo -e "\n${GREEN}[6/6] Starting SQS consumer...${NC}"
echo -e "${BLUE}Waiting for messages (Press Ctrl+C to stop)...${NC}\n"

# Create temp file for message counter
COUNTER_FILE="/tmp/sqs-message-counter-${SUFFIX}.txt"
echo "0" > "${COUNTER_FILE}"

# Trap to handle cleanup on exit
trap 'echo -e "\n${BLUE}Consumer stopped. Resources are still running.${NC}"; rm -f "${COUNTER_FILE}"; exit 0' INT TERM

# Consumer loop
while true; do
    # Receive messages from queue (long polling with 20 second wait)
    MESSAGES=$(aws sqs receive-message \
        --queue-url "${QUEUE_URL}" \
        --max-number-of-messages 10 \
        --wait-time-seconds 20 \
        --output json)
    
    # Check if we received any messages
    if echo "${MESSAGES}" | jq -e '.Messages' > /dev/null 2>&1; then
        # Process each message
        echo "${MESSAGES}" | jq -c '.Messages[]' | while read -r message; do
            # Increment counter from file
            CURRENT_COUNT=$(cat "${COUNTER_FILE}")
            MESSAGE_COUNT=$((CURRENT_COUNT + 1))
            echo "${MESSAGE_COUNT}" > "${COUNTER_FILE}"
            
            # Extract message body and receipt handle
            BODY=$(echo "${message}" | jq -r '.Body')
            RECEIPT_HANDLE=$(echo "${message}" | jq -r '.ReceiptHandle')
            
            # Print the message
            echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')] Message #${MESSAGE_COUNT}:${NC}"
            echo "${BODY}" | jq '.' 2>/dev/null || echo "${BODY}"
            echo ""
            
            # Delete the message from queue
            aws sqs delete-message \
                --queue-url "${QUEUE_URL}" \
                --receipt-handle "${RECEIPT_HANDLE}"
        done
    fi
done

