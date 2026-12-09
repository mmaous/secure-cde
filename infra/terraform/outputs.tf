output "instance_ocid" {
  description = "OCID of the SonarQube compute instance"
  value       = oci_core_instance.sonarqube_host.id
}

output "instance_public_ip" {
  description = "Public IP address of the SonarQube instance"
  value       = oci_core_instance.sonarqube_host.public_ip
}

output "sonarqube_url" {
  description = "HTTPS access URL for SonarQube behind Caddy"
  value       = "https://${var.sonarqube_fqdn}"
}

output "vcn_ocid" {
  description = "OCID of the DevSecOps VCN"
  value       = oci_core_vcn.capstone_vcn.id
}

output "subnet_ocid" {
  description = "OCID of the public subnet"
  value       = oci_core_subnet.sonarqube_subnet.id
}
