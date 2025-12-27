terraform {
  backend "s3" {
    bucket         = "kube-bucket-ezekiel"
    region         = "us-east-1"
    key            = "env/prod.tfstate"
    // dynamodb_table = "eks-gitops-lock"
    encrypt        = true
  }
}