#!/bin/bash
# Script to find and clean up orphaned ENIs from EKS VPC CNI

# Set your VPC ID and subnet ID
VPC_ID="${VPC_ID:-}"  # Set this or pass as environment variable
SUBNET_ID="${SUBNET_ID:-subnet-02b06b82dfa491e2f}"  # The problematic subnet

if [ -z "$VPC_ID" ]; then
    echo "Error: VPC_ID not set. Please set it:"
    echo "  export VPC_ID=your-vpc-id"
    echo "  ./cleanup-enis.sh"
    exit 1
fi

echo "Checking for network interfaces in subnet: $SUBNET_ID..."

# Find all ENIs in the subnet
ENIS=$(aws ec2 describe-network-interfaces \
    --filters "Name=subnet-id,Values=$SUBNET_ID" \
    --query 'NetworkInterfaces[*].[NetworkInterfaceId,Status,Description,Attachment.InstanceId]' \
    --output text)

if [ -z "$ENIS" ]; then
    echo "No network interfaces found in subnet $SUBNET_ID"
    exit 0
fi

echo ""
echo "Found network interfaces:"
echo "$ENIS"
echo ""

# Check for ENIs that are available (not attached to anything)
AVAILABLE_ENIS=$(aws ec2 describe-network-interfaces \
    --filters "Name=subnet-id,Values=$SUBNET_ID" "Name=status,Values=available" \
    --query 'NetworkInterfaces[*].NetworkInterfaceId' \
    --output text)

if [ -z "$AVAILABLE_ENIS" ]; then
    echo "No available (orphaned) ENIs found. All ENIs are still in use."
    echo ""
    echo "ENIs that are still attached:"
    aws ec2 describe-network-interfaces \
        --filters "Name=subnet-id,Values=$SUBNET_ID" "Name=status,Values=in-use" \
        --query 'NetworkInterfaces[*].[NetworkInterfaceId,Status,Description,Attachment.InstanceId]' \
        --output table
    exit 0
fi

echo "Found orphaned ENIs (status: available):"
for ENI in $AVAILABLE_ENIS; do
    echo "  - $ENI"
done

echo ""
read -p "Do you want to delete these ENIs? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Aborted."
    exit 0
fi

echo ""
echo "Deleting orphaned ENIs..."
for ENI in $AVAILABLE_ENIS; do
    echo "  Deleting $ENI..."
    aws ec2 delete-network-interface --network-interface-id "$ENI" && echo "    ✓ Deleted" || echo "    ✗ Failed"
done

echo ""
echo "Done! You can now retry terraform destroy."

