
output "aws_account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "eks_cluster_name" {
  value = aws_eks_cluster.shopops.name
}

output "eks_cluster_endpoint" {
  value = aws_eks_cluster.shopops.endpoint
}

output "eks_node_group_name" {
  value = aws_eks_node_group.workers.node_group_name
}

output "ecr_ui_repository_url" {
  value = aws_ecr_repository.ui.repository_url
}

output "ecr_service_repository_urls" {
  value = {
    for name, repo in aws_ecr_repository.services :
    name => repo.repository_url
  }
}
