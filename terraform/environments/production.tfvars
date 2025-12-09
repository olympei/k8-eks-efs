aws_region   = "us-gov-west-1"
environment  = "production"
cluster_name = "eks-production"
is_govcloud  = true

# Node configuration
node_desired_size    = 3
node_min_size        = 2
node_max_size        = 5
node_instance_types  = ["t3.large"]
node_disk_size       = 100
