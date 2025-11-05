#!/bin/bash

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${BLUE}=====================================${NC}"
echo -e "${BLUE}AWS EventBridge Scheduler Cleanup${NC}"
echo -e "${BLUE}=====================================${NC}"

# Check if resource file is provided
if [ $# -eq 0 ]; then
    echo -e "\n${YELLOW}Usage: $0 <resource-file>${NC}"
    echo -e "${YELLOW}Example: $0 .scheduler-demo-resources-1234567890.txt${NC}"
    echo ""
    echo "Looking for resource files in current directory..."
    
    RESOURCE_FILES=$(ls .scheduler-demo-resources-*.txt 2>/dev/null)
    
    if [ -z "${RESOURCE_FILES}" ]; then
        echo -e "${RED}No resource files found!${NC}"
        exit 1
    fi
    
    echo -e "${GREEN}Found resource files:${NC}"
    echo "${RESOURCE_FILES}"
    echo ""
    echo -e "${YELLOW}Please specify which resource file to use.${NC}"
    exit 1
fi

RESOURCE_FILE=$1

# Check if resource file exists
if [ ! -f "${RESOURCE_FILE}" ]; then
    echo -e "${RED}Error: Resource file '${RESOURCE_FILE}' not found!${NC}"
    exit 1
fi

# Load resource information
echo -e "\n${GREEN}Loading resource information from: ${RESOURCE_FILE}${NC}"
source "${RESOURCE_FILE}"

# Verify required variables are set
if [ -z "${SCHEDULE_NAME}" ] || [ -z "${QUEUE_URL}" ] || [ -z "${ROLE_NAME}" ]; then
    echo -e "${RED}Error: Resource file is missing required information!${NC}"
    exit 1
fi

echo "Schedule Name: ${SCHEDULE_NAME}"
echo "Queue URL: ${QUEUE_URL}"
echo "Role Name: ${ROLE_NAME}"
echo "Policy Name: ${POLICY_NAME}"

# Set AWS profile (assuming sandbox1)
export AWS_PROFILE=sandbox1

# Set AWS region if specified
if [ -n "${AWS_REGION}" ]; then
    export AWS_DEFAULT_REGION="${AWS_REGION}"
    echo "Region: ${AWS_REGION}"
fi

echo ""
read -p "Are you sure you want to delete these resources? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Cleanup cancelled.${NC}"
    exit 0
fi

# Step 1: Delete EventBridge Scheduler
echo -e "\n${GREEN}[1/4] Deleting EventBridge Scheduler: ${SCHEDULE_NAME}${NC}"
if aws scheduler delete-schedule --name "${SCHEDULE_NAME}" 2>/dev/null; then
    echo -e "${GREEN}✓ Schedule deleted successfully${NC}"
else
    echo -e "${YELLOW}⚠ Schedule not found or already deleted${NC}"
fi

# Step 2: Delete SQS Queue
echo -e "\n${GREEN}[2/4] Deleting SQS queue${NC}"
if aws sqs delete-queue --queue-url "${QUEUE_URL}" 2>/dev/null; then
    echo -e "${GREEN}✓ Queue deleted successfully${NC}"
else
    echo -e "${YELLOW}⚠ Queue not found or already deleted${NC}"
fi

# Step 3: Delete IAM Role Policy
echo -e "\n${GREEN}[3/4] Deleting IAM role policy: ${POLICY_NAME}${NC}"
if aws iam delete-role-policy \
    --role-name "${ROLE_NAME}" \
    --policy-name "${POLICY_NAME}" 2>/dev/null; then
    echo -e "${GREEN}✓ Policy deleted successfully${NC}"
else
    echo -e "${YELLOW}⚠ Policy not found or already deleted${NC}"
fi

# Step 4: Delete IAM Role
echo -e "\n${GREEN}[4/4] Deleting IAM role: ${ROLE_NAME}${NC}"
if aws iam delete-role --role-name "${ROLE_NAME}" 2>/dev/null; then
    echo -e "${GREEN}✓ Role deleted successfully${NC}"
else
    echo -e "${YELLOW}⚠ Role not found or already deleted${NC}"
fi

# Delete the resource file
echo -e "\n${GREEN}Removing resource file: ${RESOURCE_FILE}${NC}"
rm -f "${RESOURCE_FILE}"

echo -e "\n${BLUE}=====================================${NC}"
echo -e "${GREEN}✓ Cleanup completed!${NC}"
echo -e "${BLUE}=====================================${NC}"

