resource "oci_identity_compartment" "secure_cde" {
  compartment_id = var.tenancy_ocid
  name           = "secure-cde"
  description    = "Compartment for secure-cde DevSecOps platform"
  enable_delete  = true
}
