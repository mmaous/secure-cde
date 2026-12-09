variable "tenancy_ocid" {
  description = "OCID of the OCI tenancy"
  type        = string
}

variable "region" {
  description = "OCI region identifier"
  type        = string
  default     = "af-casablanca-1"
}

variable "availability_domain" {
  description = "Target availability domain for compute resources"
  type        = string
  default     = "tOVI:AF-CASABLANCA-1-AD-1"
}

variable "instance_shape" {
  description = "Compute instance shape (ARM Ampere A1 Flex)"
  type        = string
  default     = "VM.Standard.A1.Flex"
}

variable "instance_ocpus" {
  description = "Number of OCPUs for the flex compute shape"
  type        = number
  default     = 1
}

variable "instance_memory_in_gbs" {
  description = "RAM allocated in GB for the flex compute shape"
  type        = number
  default     = 6
}

variable "image_ocid" {
  description = "OS Image OCID for the compute instance"
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key for instance administration"
  type        = string
}

variable "vcn_cidr" {
  description = "CIDR block for the VCN"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr" {
  description = "CIDR block for the public SonarQube subnet"
  type        = string
  default     = "10.0.0.0/24"
}

variable "admin_cidr" {
  description = "CIDR allowed to SSH to the instance (e.g. 203.0.113.10/32)"
  type        = string
}

variable "sonarqube_fqdn" {
  description = "FQDN served by Caddy TLS in front of SonarQube"
  type        = string
  default     = "sonarqube.mmlabs.me"
}
