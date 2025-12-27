terraform {
  backend "s3" {
    bucket         = "kube-bucket-ezekiel"
    region         = "us-east-1"
    key            = "env/staging.tfstate"
    // dynamodb_table = "eks-gitops-lock"
    encrypt        = true
  }
}