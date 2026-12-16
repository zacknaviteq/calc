variable "region" {
  description = "AWS region (same as the calc ECR repository)."
  type        = string
  default     = "us-east-1"
}

variable "account_id" {
  description = "AWS account allowed for this configuration."
  type        = string
  default     = "960410382237"
}

variable "vpc_id" {
  description = "VPC for the k3s node (default VPC)."
  type        = string
  default     = "vpc-043897a2ddd934611"
}

variable "subnet_id" {
  description = "Public subnet for the k3s node (default VPC, us-east-1a)."
  type        = string
  default     = "subnet-02e84cbb6f91489bf"
}

variable "instance_type" {
  description = "EC2 type of the single k3s node (2 GiB RAM is the practical minimum for k3s)."
  type        = string
  default     = "t3.small"
}

variable "root_volume_size" {
  description = "Root EBS volume size in GiB (k3s images + containerd)."
  type        = number
  default     = 20
}

variable "k3s_version" {
  description = "Pinned k3s release installed on the node."
  type        = string
  default     = "v1.37.3+k3s1"
}
