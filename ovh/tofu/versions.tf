terraform {
  # Le chiffrement de l'état est propre à OpenTofu. Avec Terraform, retirez le bloc « encryption »
  # et la variable phrase_etat : l'état sera alors en clair sur votre poste.
  required_version = ">= 1.8.0"

  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = "~> 2.25"
    }
  }

  encryption {
    key_provider "pbkdf2" "phrase" {
      passphrase = var.phrase_etat
    }

    method "aes_gcm" "etat" {
      keys = key_provider.pbkdf2.phrase
    }

    state {
      method   = method.aes_gcm.etat
      enforced = true
    }

    plan {
      method   = method.aes_gcm.etat
      enforced = true
    }
  }
}

# Les identifiants viennent de l'environnement (ovh.env), jamais d'un fichier .tf.
provider "ovh" {}
