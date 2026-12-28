data "ovh_cloud_instance_flavors" "catalogue" {
  service_name = var.projet
  region       = var.region
}

data "ovh_cloud_instance_images" "catalogue" {
  service_name = var.projet
  region       = var.region
}

locals {
  gabarit = one([for g in data.ovh_cloud_instance_flavors.catalogue.flavors : g.id if g.name == var.gabarit])
  image   = one([for i in data.ovh_cloud_instance_images.catalogue.images : i.id if i.name == var.image && lower(i.status) == "active"])
}

resource "ovh_cloud_ssh_key" "administration" {
  service_name = var.projet
  name         = "${var.nom}-administration"
  public_key   = trimspace(file(pathexpand(var.cle_ssh_publique)))
}

# Pare-feu d'OVHcloud, devant la machine. Ce qui n'est pas écrit ici n'entre pas.
resource "ovh_cloud_security_group" "vps" {
  service_name = var.projet
  region       = var.region
  name         = var.nom
  description  = "Entrées admises sur ${var.nom}"

  rule = concat(
    [for source in var.ssh_sources : {
      direction        = "INGRESS"
      ethernet_type    = "IPV4"
      protocol         = "TCP"
      port_range_min   = 22
      port_range_max   = 22
      remote_ip_prefix = source
      description      = "SSH"
    }],
    flatten([for v in ["IPV4", "IPV6"] : [for port in var.ports_publics : {
      direction        = "INGRESS"
      ethernet_type    = v
      protocol         = "TCP"
      port_range_min   = port
      port_range_max   = port
      remote_ip_prefix = v == "IPV4" ? "0.0.0.0/0" : "::/0"
      description      = "TCP ${port}"
    }]]),
  )
}

resource "ovh_cloud_instance" "vps" {
  service_name       = var.projet
  region             = var.region
  name               = var.nom
  flavor_id          = local.gabarit
  image_id           = local.image
  ssh_key_name       = ovh_cloud_ssh_key.administration.name
  security_group_ids = [ovh_cloud_security_group.vps.id]

  networks = [{ auto_assign_public_ip = true }]

  lifecycle {
    # Ce serveur portera vos données. Pour le rendre, il faut passer cette ligne à false, exprès.
    prevent_destroy = true

    # Une image plus récente au catalogue changerait cet identifiant, et OVHcloud réinstallerait
    # la machine en effaçant son disque. Les mises à jour passent par le système, pas par l'image.
    ignore_changes = [image_id]

    precondition {
      condition     = local.gabarit != null && local.image != null
      error_message = "Gabarit ou image absent du catalogue de cette région."
    }
  }
}
