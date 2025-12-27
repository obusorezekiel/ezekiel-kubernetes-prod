variable "cluster-name" {}
variable "aws-region" {
  description = "AWS region for the cluster"
  type        = string
}
variable "endpoint-private-access" {
    type        = bool
}
variable "endpoint-public-access" {
    type        = bool
}
variable "private_subnet_ids" {
    type        = list(string)
}
variable "eks-version" {}
variable "desired_spot_nodes" {
    type        = number
}
variable "max_spot_nodes" {
    type        = number
}
variable "min_spot_nodes" {
    type        = number
}
variable "desired_general_nodes" {
    type        = number
}
variable "max_general_nodes" {
    type        = number
}
variable "min_general_nodes" {
    type        = number
}  
variable "general_instance_types" {
    type        = list(string)
}
variable "spot_instance_types" {
    type        = list(string)
}

# Addon version variables (leave empty for latest compatible version)
variable "vpc_cni_addon_version" {
  description = "Version of VPC CNI addon (leave empty for latest compatible)"
  type        = string
  default     = ""
}

variable "coredns_addon_version" {
  description = "Version of CoreDNS addon (leave empty for latest compatible)"
  type        = string
  default     = ""
}

variable "kube_proxy_addon_version" {
  description = "Version of kube-proxy addon (leave empty for latest compatible)"
  type        = string
  default     = ""
}

variable "ebs_csi_addon_version" {
  description = "Version of EBS CSI Driver addon (leave empty for latest compatible)"
  type        = string
  default     = ""
}

variable "aws_load_balancer_controller_addon_version" {
  description = "Version of AWS Load Balancer Controller addon (leave empty for latest compatible)"
  type        = string
  default     = ""
}

# Helm chart version variables (leave empty for latest version)
variable "aws_load_balancer_controller_helm_version" {
  description = "Version of AWS Load Balancer Controller Helm chart (leave empty for latest)"
  type        = string
  default     = ""
}

variable "cluster_autoscaler_helm_version" {
  description = "Version of Cluster Autoscaler Helm chart (leave empty for latest)"
  type        = string
  default     = ""
}

variable "metrics_server_helm_version" {
  description = "Version of Metrics Server Helm chart (leave empty for latest)"
  type        = string
  default     = ""
}

variable "cert_manager_helm_version" {
  description = "Version of Cert-Manager Helm chart (leave empty for latest)"
  type        = string
  default     = ""
}

    