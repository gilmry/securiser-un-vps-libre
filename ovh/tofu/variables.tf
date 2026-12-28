variable "phrase_etat" {
  description = "Phrase de chiffrement de l'état et des plans."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.phrase_etat) >= 16
    error_message = "Au moins 16 caractères."
  }
}

variable "projet" {
  description = "Identifiant du projet Public Cloud, repris de ovh.env."
  type        = string
}

variable "nom" {
  description = "Nom du serveur chez OVHcloud."
  type        = string
  default     = "vps"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.nom))
    error_message = "Minuscules, chiffres et tirets, 2 à 31 caractères."
  }
}

variable "region" {
  description = "Région Public Cloud, activée sur votre projet."
  type        = string
}

variable "gabarit" {
  description = "Taille de la machine, par exemple d2-2, d2-4 ou b3-8."
  type        = string
}

variable "image" {
  description = "Système, tel que nommé au catalogue. Le playbook exige Debian 13."
  type        = string
  default     = "Debian 13"
}

variable "cle_ssh_publique" {
  description = "Chemin de votre clé SSH publique."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_sources" {
  description = "Adresses IPv4 admises en SSH, en CIDR."
  type        = list(string)

  validation {
    condition     = length(var.ssh_sources) > 0 && alltrue([for c in var.ssh_sources : can(cidrnetmask(c)) && !endswith(c, "/0")])
    error_message = "Au moins une source IPv4 en CIDR (votre adresse suivie de /32), jamais tout Internet."
  }
}

variable "ports_publics" {
  description = "Ports TCP ouverts à tous."
  type        = list(number)
  default     = [80, 443]

  validation {
    condition     = !contains(var.ports_publics, 22)
    error_message = "SSH ne s'ouvre qu'à ssh_sources."
  }
}
