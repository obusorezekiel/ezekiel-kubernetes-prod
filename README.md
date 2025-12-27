# Enterprise Kubernetes Cluster
This project uses Infrastructure as Code (IaC) to set up a highly available, enterprise-grade Kubernetes cluster on AWS EKS across different environments (dev, staging, prod).

## Project Structure
```
📂 Enterprise_Kubernetes
├── 📂 environments
│   ├── 📂 dev
│   ├── 📂 staging
│   ├── 📂 prod
│   │   ├── backend.tf             # 🔧 Terraform backend config (S3, DynamoDB)
│   │   ├── main.tf                # 🚀 Main infrastructure orchestration
│   │   ├── outputs.tf             # 📤 Outputs for Terraform
│   │   ├── providers.tf           # 🔌 Provider configurations (AWS, Kubernetes, Helm, TLS)
│   │   ├── terraform.tfvars       # 📄 Environment-specific variables
│   │   ├── variables.tf          # 🎛️ Input variables definition
│
├── 📂 modules
│   ├── 📂 eks                     # 🌍 EKS Cluster module
│   │   ├── main.tf                # 📜 Main EKS cluster setup
│   │   ├── nodes.tf               # 🖥️ Worker nodes configuration (general & spot)
│   │   ├── addons.tf              # 🔌 EKS managed addons (VPC CNI, CoreDNS, kube-proxy, EBS CSI)
│   │   ├── helm.tf                # 📦 Helm chart releases (ALB Controller, Autoscaler, Metrics, Cert-Manager)
│   │   ├── rbac.tf                # 🛡️ Kubernetes RBAC configuration
│   │   ├── outputs.tf             # 📤 Module outputs
│   │   ├── variables.tf           # 🎚️ Input variables for the EKS module
│   │
│   ├── 📂 iam                     # 🔑 IAM Module (Groups, Roles, Policies)
│   │   ├── 📂 group               # 👥 IAM Groups
│   │   ├── 📂 policy              # 📜 IAM Policies
│   │   ├── 📂 role                # 🔄 IAM Roles
│   │
│   ├── 📂 vpc                     # 🌐 VPC Module (Networking)
│   │   ├── main.tf                # VPC definition
│   │   ├── internet-gw.tf         # Internet Gateway
│   │   ├── subnets.tf             # Public and Private Subnets
│   │   ├── nat-gw.tf              # NAT Gateway
│   │   ├── route.tf               # Route Tables
│   │   ├── outputs.tf             # VPC outputs
│   │   ├── variables.tf          # VPC variables
│
├── 📂 policies                    # 🔏 Custom IAM Policies (JSON)
│   ├── eks-admin-access.json      # Admin EKS access policy
│   └── eks-dev-team-access.json   # Dev team EKS access policy
│
├── 📂 templates                   # 🏗️ IAM Policy Templates
│   ├── assume-eks-admin-iam-policy.tpl
│   └── assume-eks-dev-team-iam-policy.tpl
│
├── cleanup-enis.sh                # 🧹 Script to clean up orphaned ENIs
├── README.md                      # 📖 Project documentation
```
Each environment folder orchestrates Terraform modules to deploy resources. You provide values in `terraform.tfvars` and apply the configuration in the environment folder.

## State Management with S3
State management in Terraform involves tracking infrastructure resources and their metadata in a state file (terraform.tfstate). State locking prevents multiple users from modifying the same Terraform state simultaneously, avoiding conflicts and corruption.

- You have to manually create the bucket and dynamodb table for remote locking. Optionally, you can use `use_lockfile = true` within your local environment.

## Setting up Providers.tf
`providers.tf` configures all Terraform providers required for this infrastructure:

- **AWS Provider**: Manages AWS resources (EKS, VPC, IAM, etc.)
- **Kubernetes Provider**: Manages Kubernetes resources (namespaces, RBAC, service accounts)
- **Helm Provider**: Deploys Helm charts (AWS Load Balancer Controller, Cluster Autoscaler, etc.)
- **TLS Provider**: Retrieves TLS certificates for OIDC provider setup

The `required_providers` block specifies provider versions, and individual `provider` blocks define settings. The `default_tags` ensure all AWS resources receive consistent tags for cost tracking and resource management.

## Setting up VPC module
1. `main.tf`: The VPC resource and local variables are defined here.

2. `internet-gw.tf`: The internet gateway is defined here and attached to the VPC using the vpc id. The tag `"kubernetes.io/cluster/${local.cluster-name}" = "owned"` is not required for internet gateway. EKS uses to automatically detect and identify subnets to deploy AWS resouces like load balancers to them.

3. `Subnets.tf`: You can go to the aws vpc console and enter one of the CIDR block from RFC 1918, include the number of desired subnets and it will automatically provide you with CIDR blocks for the subnets.
    - Create the subnets using `count` to iterate. Two public subnets and two private subnets.

4. `nat-gw.tf`: This deploys the nat gateway and attaches the elastic IP to it. Nat gateway requires eip and must be placed in a public subnet that has route to internet (igw is attached). The eip depends on the igw.

5. `routes.tf`: This configures route to internet for the public and private subnet. 
    - Create a private route table that uses nat gateway to route traffic to internet.
    - Create a public route table that uses igw gateway to route traffic to internet.

6. `outputs.tf`: 
    - create an output for the private subnets id so they can be referenced in the eks module.

## Setting up EKS

### EKS IAM Requirements
EKS requires the following IAM role policies:
- **`AmazonEKSClusterPolicy`**: Allows AWS to manage and operate the EKS control plane
- **`AmazonEKSWorkerNodePolicy`**: Allows worker nodes to:
    - Communicate with the EKS API server
    - Register themselves with the cluster
    - Access Amazon EC2 for node management (metadata, autoscaling)
- **`AmazonEKS_CNI_Policy`**: 
    - Allows worker nodes to assign and manage secondary IP addresses for Pods
    - Enables communication between Pods and AWS networking
- **`AmazonEC2ContainerRegistryReadOnly`**:
    - Pull container images from Amazon ECR
    - Read metadata about images stored in ECR

**Note**: OIDC provider is required for Kubernetes pods to interact with AWS services using IAM Roles for Service Accounts (IRSA).

### EKS Module Files

1. **`main.tf`**
    - Creates IAM role for the EKS cluster
    - Attaches `AmazonEKSClusterPolicy` to grant required permissions
    - Creates the EKS cluster with proper configuration
    - Uses `private_subnet_ids` from VPC module
    - Sets `bootstrap_cluster_creator_admin_permissions = true` to grant Terraform user admin privileges
    - Uses `authentication_mode = "API"` for IAM-based authentication (no manual aws-auth ConfigMap updates)

2. **`nodes.tf`**
    - Creates IAM roles for node groups (general and spot)
    - Attaches necessary policies to node roles
    - Configures two node groups:
        - **General**: On-demand instances for critical workloads
        - **Spot**: Spot instances with taints for interruptible workloads
    - Supports auto-scaling with configurable min/max/desired sizes

3. **`addons.tf`**
    - **OIDC Provider**: Creates OIDC provider for IRSA (IAM Roles for Service Accounts)
    - **EKS Managed Addons**:
        - **VPC CNI**: AWS VPC Container Network Interface for pod networking
        - **CoreDNS**: DNS service discovery
        - **kube-proxy**: Network proxy for service routing
        - **EBS CSI Driver**: Dynamic volume provisioning for EBS
    - **IRSA Setup**: Creates IAM roles for:
        - EBS CSI Driver
        - AWS Load Balancer Controller
        - Cluster Autoscaler
        - CloudWatch Container Insights

4. **`helm.tf`**
    - **AWS Load Balancer Controller**: Manages ALB/NLB for Kubernetes services
    - **Cluster Autoscaler**: Automatically scales node groups based on workload
    - **Metrics Server**: Provides resource metrics for HPA (Horizontal Pod Autoscaler)
    - **Cert-Manager**: Automated TLS certificate management
    - **CloudWatch Container Insights**: Namespace and service account for CloudWatch monitoring

5. **`rbac.tf`**
    - Creates Kubernetes namespaces (`dev-app`)
    - Defines RBAC roles and role bindings
    - Maps IAM groups to Kubernetes RBAC groups

### Accessing the Cluster

**Confirm current AWS user:**
```bash
aws sts get-caller-identity
```

**Connect to cluster with current account:**
```bash
aws eks update-kubeconfig --region <region> --name <cluster-name>
```

**Connect with IAM profile:**
```bash
aws eks update-kubeconfig --region <region> --name <cluster-name> --profile <iam_user>
```

**Access with IAM role (recommended):**
1. Create AWS profile in `~/.aws/config`:
    ```ini
    [profile eks-admin]
    role_arn = arn:aws:iam::<account_id>:role/<admin-role-name>
    source_profile = <iam_user>
    ```

2. Connect to cluster:
    ```bash
    aws eks update-kubeconfig --region <region> --name <cluster-name> --profile eks-admin
    ```

**Verify access:**
```bash
# Check admin privileges
kubectl auth can-i "*" "*"

# Verify current context
kubectl config view --minify
```

### RBAC Configuration (`rbac.tf`)

Uses `Role`/`RoleBinding` (namespace-scoped) and `ClusterRole`/`ClusterRoleBinding` (cluster-wide) to define permissions:

- **`dev-app` namespace**: Created for development workloads
- **`dev-app-role`**: Namespace-scoped role with specific permissions
- **`dev-app-role-binding`**: Binds role to RBAC group `dev-team`
- **Cluster-wide admin access**: Uses default `cluster-admin` ClusterRole bound to `my-admin` RBAC group

**Important**: If the RBAC group name matches the IAM group name, Kubernetes automatically maps IAM users in that group to the RBAC group. 

## Setting up IAM

This infrastructure uses Terraform modules to set up IAM groups, roles, and policies. **Important**: This setup does NOT create IAM users. Instead, it attaches policies to existing IAM users who are members of specified groups.

### IAM Module Structure
1. **`group`**: Creates IAM groups and attaches policies to them
   - Members are existing IAM users specified in `terraform.tfvars`
   - Supports MFA enforcement (optional)
   
2. **`role`**: Creates IAM roles with attached policies
   - `trusted_role_arns` is set to `["arn:aws:iam::${account_id}:root"]` allowing any IAM user/role in the account to assume it
   - Supports MFA requirement for role assumption (optional)

3. **`policy`**: Creates custom IAM policies from JSON files

### IAM Policies (`policies/`)
- **`eks-admin-access.json`**: Grants full EKS access (`eks:*`, `iam:PassRole`)
  - Attached to the admin IAM role
  
- **`eks-dev-team-access.json`**: Grants limited EKS access (`eks:DescribeCluster`, `eks:ListClusters`)
  - Attached to the dev-team IAM role

### IAM Policy Templates (`templates/`)
Templates that allow IAM users to assume EKS access roles:
- **`assume-eks-admin-iam-policy.tpl`**: Allows admin group members to assume admin EKS role
- **`assume-eks-dev-team-iam-policy.tpl`**: Allows dev-team group members to assume dev-team EKS role

### IAM Setup Flow (`environments/prod/main.tf`)

**Admin Setup:**
1. Create IAM policy for EKS admin access (`admin_iam_policy`)
2. Create IAM role with admin policy attached (`admin_iam_role`)
3. Create assume-role policy template (`allow_assume_eks_admins_iam_policy`)
4. Create IAM group (`admin_iam_group`) with:
   - Existing IAM users from `var.admin_usernames`
   - Assume-role policy attached
5. Create EKS access entry mapping admin role to Kubernetes group `my-admin`

**Dev Team Setup:**
1. Create IAM policy for limited EKS access (`dev_team_iam_policy`)
2. Create IAM role with dev-team policy attached (`dev_team_iam_role`)
3. Create assume-role policy template (`allow_assume_eks_dev_team_iam_policy`)
4. Create IAM group (`dev_team_iam_group`) with:
   - Existing IAM users from `var.dev_team_usernames`
   - Assume-role policy attached
5. Create EKS access entry mapping dev-team role to Kubernetes group `dev-team`

**Configuration in `terraform.tfvars`:**
```hcl
admin_usernames = ["user1", "user2"]  # Existing IAM users
dev_team_usernames = ["user3", "user4"]  # Existing IAM users
```

## Cluster Components

### EKS Managed Addons
- **VPC CNI**: Pod networking with ENI allocation
- **CoreDNS**: Service discovery and DNS resolution
- **kube-proxy**: Network proxy for service routing
- **EBS CSI Driver**: Dynamic EBS volume provisioning

### Helm Charts
- **AWS Load Balancer Controller**: Manages ALB/NLB for Kubernetes services
- **Cluster Autoscaler**: Auto-scales node groups based on pod scheduling
- **Metrics Server**: Provides resource metrics for HPA
- **Cert-Manager**: Automated TLS certificate management (Let's Encrypt, etc.)

### Monitoring & Logging
- **CloudWatch Container Insights**: Namespace and service account configured
  - Note: CloudWatch agent DaemonSet needs to be deployed separately

## Troubleshooting

### Subnet Deletion Errors During Destroy
If you encounter `DependencyViolation` when destroying subnets, it's likely due to lingering ENIs (Elastic Network Interfaces) from the VPC CNI plugin. Use the provided cleanup script:

```bash
# Set your VPC ID
export VPC_ID=$(terraform output -raw vpc_id)

# Run cleanup script
bash cleanup-enis.sh
```

Or manually check and delete orphaned ENIs:
```bash
# List ENIs in subnet
aws ec2 describe-network-interfaces --filters "Name=subnet-id,Values=<subnet-id>"

# Delete orphaned ENIs (status: available)
aws ec2 describe-network-interfaces \
    --filters "Name=subnet-id,Values=<subnet-id>" "Name=status,Values=available" \
    --query 'NetworkInterfaces[*].NetworkInterfaceId' --output text | \
    xargs -I {} aws ec2 delete-network-interface --network-interface-id {}
```

### Cert-Manager CRDs During Destroy
Cert-Manager CRDs may have finalizers that prevent deletion. If destroy times out:
1. Wait 5-10 minutes for cleanup
2. Or manually remove finalizers if cluster still exists
3. Or remove Helm release from Terraform state: `terraform state rm module.eks.helm_release.cert_manager`

