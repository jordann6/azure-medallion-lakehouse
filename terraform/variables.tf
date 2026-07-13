variable "location" {
  description = "Azure region. Use one that allows new SQL logical servers for your subscription; some (e.g. eastus/eastus2 on restricted subs) reject Synapse provisioning."
  type        = string
  default     = "centralus"
}

variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
  default     = "medallion"
}

variable "client_ip" {
  description = "Public IP allowed through the Synapse firewall to reach the serverless SQL endpoint."
  type        = string
}
