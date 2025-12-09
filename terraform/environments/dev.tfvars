aws_region   = "us-gov-west-1"
environment  = "dev"
cluster_name = "eks-dev"
is_govcloud  = true

# Node configuration
node_desired_size    = 1
node_min_size        = 1
node_max_size        = 2
node_instance_types  = ["t3.medium"]
