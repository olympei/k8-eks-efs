aws_region   = "us-gov-west-1"
environment  = "staging"
cluster_name = "eks-staging"
is_govcloud  = true

# Node configuration
node_desired_size    = 2
node_min_size        = 1
node_max_size        = 3
node_instance_types  = ["t3.medium"]
