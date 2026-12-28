output "identifiant" {
  description = "Identifiant de la machine, lu par empreinte.py."
  value       = ovh_cloud_instance.vps.id
}

output "adresse" {
  description = "Adresse IPv4 publique."
  value       = local.adresse
}

output "inventaire" {
  description = "Inventaire Ansible, à écrire dans ../inventaire.ini."
  value       = <<-FIN
    [vps]
    ${var.nom} ansible_host=${local.adresse} ansible_user=debian

    [vps:vars]
    ports_publics=${jsonencode(var.ports_publics)}
  FIN
}

locals {
  adresse = one([for a in flatten([for n in ovh_cloud_instance.vps.current_state.networks : n.addresses]) : a.ip if a.version == 4])
}
