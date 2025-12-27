# Helm Repository: AWS Load Balancer Controller
resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  namespace  = "kube-system"
  version    = var.aws_load_balancer_controller_helm_version != "" ? var.aws_load_balancer_controller_helm_version : ""
  timeout    = 300
  wait       = false
  atomic     = false

  set {
    name  = "clusterName"
    value = aws_eks_cluster.eks_cluster.name
  }

  set {
    name  = "serviceAccount.create"
    value = "true"
  }

  set {
    name  = "serviceAccount.name"
    value = "aws-load-balancer-controller"
  }

  set {
    name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = aws_iam_role.aws_load_balancer_controller.arn
  }

  set {
    name  = "region"
    value = var.aws-region
  }

  set {
    name  = "enableServiceMutatorWebhook"
    value = "false"
  }

  depends_on = [
    aws_iam_openid_connect_provider.eks,
    aws_iam_role.aws_load_balancer_controller,
    aws_eks_node_group.general,
    aws_eks_node_group.spot
  ]
}

# Helm Repository: Cluster Autoscaler
resource "helm_release" "cluster_autoscaler" {
  name       = "cluster-autoscaler"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  namespace  = "kube-system"
  version    = var.cluster_autoscaler_helm_version != "" ? var.cluster_autoscaler_helm_version : ""
  timeout    = 600
  wait       = true

  set {
    name  = "autoDiscovery.clusterName"
    value = aws_eks_cluster.eks_cluster.name
  }

  set {
    name  = "aws.region"
    value = var.aws-region
  }

  set {
    name  = "serviceAccount.create"
    value = "true"
  }

  set {
    name  = "serviceAccount.name"
    value = "cluster-autoscaler"
  }

  set {
    name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = aws_iam_role.cluster_autoscaler.arn
  }

  set {
    name  = "extraArgs.scale-down-enabled"
    value = "true"
  }

  set {
    name  = "extraArgs.scale-down-delay-after-add"
    value = "10m"
  }

  set {
    name  = "extraArgs.scale-down-unneeded-time"
    value = "10m"
  }

  depends_on = [
    aws_iam_openid_connect_provider.eks,
    aws_iam_role.cluster_autoscaler,
    aws_eks_node_group.general,
    aws_eks_node_group.spot
  ]
}

# Helm Repository: Metrics Server
resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  namespace  = "kube-system"
  version    = var.metrics_server_helm_version != "" ? var.metrics_server_helm_version : ""
  timeout    = 600
  wait       = true

  set {
    name  = "args[0]"
    value = "--kubelet-insecure-tls"
  }

  depends_on = [
    aws_eks_node_group.general,
    aws_eks_node_group.spot
  ]
}

# Helm Repository: Cert-Manager
resource "helm_release" "cert_manager" {
  name       = "cert-manager"
  repository = "https://charts.jetstack.io"
  chart      = "cert-manager"
  namespace  = "cert-manager"
  version    = var.cert_manager_helm_version != "" ? var.cert_manager_helm_version : ""
  create_namespace = true
  timeout    = 300
  wait       = false
  atomic     = false

  set {
    name  = "installCRDs"
    value = "true"
  }

  set {
    name  = "serviceAccount.create"
    value = "true"
  }

  # Allow Helm to skip CRD deletion during destroy
  skip_crds = false

  depends_on = [
    aws_eks_node_group.general,
    aws_eks_node_group.spot
  ]
}

# CloudWatch Container Insights - Using DaemonSet (not Helm)
# This is typically installed via CloudWatch agent DaemonSet
# We'll create the namespace and service account for it
resource "kubernetes_namespace" "amazon_cloudwatch" {
  metadata {
    name = "amazon-cloudwatch"
    labels = {
      name = "amazon-cloudwatch"
    }
  }

  depends_on = [
    aws_eks_node_group.general,
    aws_eks_node_group.spot
  ]
}

resource "kubernetes_service_account" "cloudwatch_agent" {
  metadata {
    name      = "cloudwatch-agent"
    namespace = kubernetes_namespace.amazon_cloudwatch.metadata[0].name
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.cloudwatch_container_insights.arn
    }
  }

  depends_on = [
    aws_iam_openid_connect_provider.eks,
    aws_iam_role.cloudwatch_container_insights
  ]
}


