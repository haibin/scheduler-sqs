# AWS EventBridge Scheduler + SQS Demo

This project provides bash scripts to demonstrate AWS EventBridge Scheduler integration with Amazon SQS. The setup creates a scheduled task that sends messages to an SQS queue every minute, along with a consumer that processes and displays those messages.

## Overview

The project includes two main scripts:

- **`setup-and-run.sh`** - Sets up AWS resources and runs the SQS consumer
- **`cleanup.sh`** - Cleans up all created AWS resources

## Features

- Automated AWS authentication using `aws-login`
- Creates SQS queue with unique timestamped names
- Sets up IAM role with appropriate EventBridge Scheduler permissions
- Creates EventBridge Scheduler with 1-minute interval
- Real-time SQS message consumer with automatic message deletion
- Complete cleanup script for resource management
- Colored console output for better readability

## Prerequisites

Before running the scripts, ensure you have:

1. **AWS CLI** installed and configured
2. **`aws-login`** command available for authentication
3. **`jq`** installed for JSON parsing
4. **Bash** shell (macOS/Linux)
5. AWS permissions to:
   - Create and delete SQS queues
   - Create and delete IAM roles and policies
   - Create and delete EventBridge Scheduler schedules

### Install jq (if not already installed)

On macOS:
```bash
brew install jq
```

On Linux:
```bash
sudo apt-get install jq  # Ubuntu/Debian
sudo yum install jq      # CentOS/RHEL
```

## Usage

### Setup and Run Consumer

Run the main script to set up all resources and start the message consumer:

```bash
./setup-and-run.sh
```

This script will:
1. Log in to AWS using `aws-login sandbox1`
2. Create an SQS queue (e.g., `scheduler-demo-queue-1762317448`)
3. Create an IAM role for EventBridge Scheduler
4. Attach SQS SendMessage permissions to the role
5. Create an EventBridge Scheduler that triggers every 1 minute
6. Save resource information to `.scheduler-demo-resources-<timestamp>.txt`
7. Start a consumer loop that:
   - Polls the SQS queue for messages
   - Prints received messages to console
   - Deletes processed messages
   - Continues until interrupted with Ctrl+C

### Example Output

```
=====================================
AWS EventBridge Scheduler + SQS Demo
=====================================

[1/6] Logging in to AWS sandbox1...
Account ID: 794874039740
Region: us-west-2

[2/6] Creating SQS queue: scheduler-demo-queue-1762317448
Queue URL: https://sqs.us-west-2.amazonaws.com/794874039740/scheduler-demo-queue-1762317448

...

[6/6] Starting SQS consumer...
Waiting for messages (Press Ctrl+C to stop)...

[2025-11-05 12:38:28] Message #1:
{
  "timestamp": "2025-11-05T04:37:46Z",
  "message": "Hello from EventBridge Scheduler!"
}
```

### Stopping the Consumer

Press **Ctrl+C** to stop the consumer. The AWS resources will remain active and continue receiving messages.

### Cleanup Resources

To delete all created AWS resources:

```bash
./cleanup.sh .scheduler-demo-resources-<timestamp>.txt
```

The cleanup script will:
1. Load resource information from the specified file
2. Prompt for confirmation
3. Delete the EventBridge Scheduler schedule
4. Delete the SQS queue
5. Remove the IAM role policy
6. Delete the IAM role
7. Remove the resource information file

#### Finding Resource Files

If you forget the exact filename, the cleanup script will help you find it:

```bash
./cleanup.sh
```

This will list all available resource files in the current directory.

## AWS Resources Created

The scripts create the following AWS resources with unique timestamped names:

| Resource Type | Name Pattern | Description |
|--------------|-------------|-------------|
| SQS Queue | `scheduler-demo-queue-<timestamp>` | Queue that receives scheduled messages |
| IAM Role | `scheduler-demo-role-<timestamp>` | Role assumed by EventBridge Scheduler |
| IAM Policy | `scheduler-demo-policy-<timestamp>` | Inline policy granting SQS SendMessage permission |
| EventBridge Schedule | `scheduler-demo-schedule-<timestamp>` | Schedule that triggers every 1 minute |

## Message Format

Messages sent by the EventBridge Scheduler contain:

```json
{
  "timestamp": "2025-11-05T04:37:46Z",
  "message": "Hello from EventBridge Scheduler!"
}
```

## Customization

### Change Schedule Frequency

To modify the schedule frequency, edit the `--schedule-expression` in `setup-and-run.sh`:

```bash
# Current: Every 1 minute
--schedule-expression "rate(1 minute)"

# Examples:
--schedule-expression "rate(5 minutes)"
--schedule-expression "rate(1 hour)"
--schedule-expression "cron(0 12 * * ? *)"  # Daily at noon UTC
```

### Customize Message Payload

Modify the `Input` field in the schedule creation:

```bash
"Input": "{\\\"timestamp\\\": \\\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\\\", \\\"message\\\": \\\"Your custom message!\\\"}"
```

## Troubleshooting

### "Unable to locate credentials"

Make sure the AWS profile is set correctly. The scripts use `AWS_PROFILE=sandbox1`.

### "An error occurred (NoSuchEntity) when calling DeleteRole"

This is normal if resources were already deleted. The cleanup script handles this gracefully.

### Messages not appearing

- Wait at least 1 minute after setup for the first message
- Check that the EventBridge Scheduler is enabled
- Verify IAM role has correct permissions

### "command not found: aws-login"

Ensure the `aws-login` command is installed and available in your PATH.

## Security Notes

- IAM roles are created with minimal permissions (only SQS SendMessage to the specific queue)
- All resources use unique timestamped names to avoid conflicts
- Resources remain active until explicitly cleaned up
- Always run the cleanup script when done to avoid unnecessary AWS charges

## License

This is a demo project for learning purposes.

## Author

Created for demonstrating AWS EventBridge Scheduler integration with SQS.

