# Un serveur unique chez OVHcloud, avec OpenTofu et Ansible

OpenTofu loue la machine et son pare-feu. Ansible y pose le socle : correctifs automatiques, SSH par clé, pare-feu, Docker.
Tout est décrit dans des fichiers : on relit avant d'appliquer, et on peut tout refaire.

**[joué]** le 28 décembre 2026 sur une machine louée pour l'essai (d2-2, Debian 13, Francfort), rendue ensuite.
Détail en fin de page, avec ce qui n'a pas été joué. Les prix et les écrans d'OVHcloud changent : vérifiez les vôtres.

## 1. Choisir l'offre

| | Instance Public Cloud (d2, b3…) | Gamme VPS |
|---|---|---|
| Paiement | À l'usage, jusqu'à la suppression | Abonnement, au mois ou plus |
| OpenTofu | Oui, c'est ce dossier | Non joué ici : la ressource `ovh_vps` passe une **vraie commande** |
| Pare-feu d'OVHcloud par machine | Oui, groupe de sécurité | Pas de groupe de sécurité |
| Idéal pour | Essayer, refaire, rendre | Un prix fixe, un serveur que l'on garde |

Gamme VPS : commandez à la main (Debian 13, avec votre clé SSH), sautez les parties 3 et 5, et lisez la partie 9.

## 2. Ce que vous faites dans la console OVHcloud

Ces gestes sont les vôtres : aucun script ne doit les faire à votre place.

1. **Protéger le compte.** Activez la [double authentification](https://docs.ovhcloud.com/fr/guides/account-and-service-management/account-information/secure-ovhcloud-account-with-2fa)
   et gardez les codes de secours hors ligne. Qui tient ce compte peut effacer le serveur, ses sauvegardes et passer commande.
2. **Créer un projet Public Cloud**, réservé à ce serveur ([guide](https://docs.ovhcloud.com/fr/guides/public-cloud/cross-functional/create-a-public-cloud-project)).
   Un premier projet peut naître en « mode découverte » : il faut l'**activer**, avec un moyen de paiement, avant de louer.
3. **Noter l'identifiant du projet** : 32 caractères, affichés sous son nom.
4. **Choisir une région** et vérifier qu'elle est active sur le projet. GRA11 (Gravelines), DE1 (Francfort) et WAW1 (Varsovie)
   étaient actives sur le nôtre.
5. **Regarder les quotas** : Gestion du projet, puis [Quotas](https://docs.ovhcloud.com/fr/guides/public-cloud/cross-functional/increasing-public-cloud-quota).
   Un serveur seul y tient. Attention, une hausse manuelle est facturée tout de suite.
6. **Prévoir la facture.** Le compteur tourne jusqu'à la **suppression** : une instance arrêtée
   [reste facturée](https://docs.ovhcloud.com/fr/guides/public-cloud/cross-functional/analyze-billing). Notre d2-2 coûtait 0,0104 € HT par heure,
   soit environ 7,60 € HT par mois.
7. **Repérer la console de secours** : page de l'instance, onglet Console VNC. C'est elle qui sert quand SSH ne répond plus.
   Une image Debian n'a pas de mot de passe : pour réparer, il faudra le [mode rescue](https://docs.ovhcloud.com/fr/guides/public-cloud/compute/put-an-instance-in-rescue-mode).

## 3. Créer le jeton d'API

Sur <https://eu.api.ovh.com/createToken/>, avec votre compte :

- **Nom** : `opentofu-vps`. **Validité** : la plus courte utile, 1 jour ou 30 jours. Jamais « Unlimited ».
- **Restricted IPs** : votre adresse publique, si elle est fixe.
- **Droits** : les quatre méthodes `GET`, `POST`, `PUT`, `DELETE` sur chacun de ces chemins, avec votre identifiant de projet :

      /cloud/project/<projet>/*
      /publicCloud/project/<projet>/*
      /v2/publicCloud/project/<projet>/*

Ce sont les droits avec lesquels nous avons joué ce dossier. Ils sont peut-être plus larges que nécessaire, mais ils ne sortent
pas du projet. N'accordez pas `/*` : ce jeton-là pourrait aussi commander, lire vos factures et toucher à vos domaines.

La page donne trois valeurs, une seule fois. Rangez-les dans le fichier local, jamais dans git, un message ou une conversation avec un
assistant :

    cd ovh
    cp ovh.env.exemple ovh.env
    chmod 600 ovh.env
    nano ovh.env            # les trois clés, l'identifiant du projet, une phrase longue
    . ./ovh.env

La phrase chiffre l'état d'OpenTofu. Gardez-la dans votre gestionnaire de mots de passe : sans elle, l'état est illisible.

## 4. Préparer le poste

- [OpenTofu](https://opentofu.org/docs/intro/install/) 1.8 ou plus. Avec Terraform, retirez le bloc `encryption` de
  `tofu/versions.tf` ; l'état sera alors en clair.
- Ansible : `pipx install ansible-core`. Aucun module tiers n'est nécessaire.
- Une clé SSH protégée par une phrase : `ssh-keygen -t ed25519`

## 5. Louer

    cp tofu/vps.tfvars.exemple tofu/vps.tfvars
    nano tofu/vps.tfvars                    # région, gabarit, votre adresse
    tofu -chdir=tofu init
    tofu -chdir=tofu plan -var-file=vps.tfvars -out=vps.tfplan

**Lisez le plan.** La première fois : trois ajouts (clé, pare-feu, machine), aucune destruction. Le paiement commence ici :

    tofu -chdir=tofu apply vps.tfplan

Si OVHcloud répond « No valid host » ou « not enough hosts », la région n'a plus ce gabarit. Une machine en erreur **reste** alors dans le
projet : rendez-la (partie 8), puis changez de région ou de gabarit. « Quota exceeded » est autre chose : c'est votre limite à vous.

## 6. Vérifier que c'est bien votre machine

À la première connexion, SSH demande de faire confiance à une clé inconnue. Ne répondez pas « yes » à l'aveugle :

    tofu -chdir=tofu output -raw inventaire > inventaire.ini
    ./empreinte.py "$(tofu -chdir=tofu output -raw identifiant)" "$(tofu -chdir=tofu output -raw adresse)"

Le script lit l'empreinte attendue dans le journal de démarrage, par l'API, et la compare à celle que présente le réseau. S'il est rouge, ne vous
connectez pas.

## 7. Configurer

    ssh-add                                 # si votre clé a une phrase
    cd ansible
    ansible-playbook vps.yml
    ansible-playbook vps.yml                # changed=0 attendu
    cd ..

Gardez la console de secours ouverte la première fois. Puis vérifiez, sur le serveur et **depuis une autre machine** :

    ssh -o UserKnownHostsFile=known_hosts debian@<adresse> sudo ufw status verbose
    nmap -Pn -p 22,80,443,5432 <adresse>    # 22 fermé hors de ssh_sources

Certains réseaux acceptent les connexions à la place du serveur, et tous les ports y paraissent ouverts. Sondez d'abord un port où rien
n'écoute, par exemple 5999 : s'il paraît ouvert, recommencez depuis un autre réseau.

**Docker et le pare-feu.** Un port publié par Docker passe devant ufw. Ici, `ports: "8080:80"` n'écoute que sur 127.0.0.1. Pour ouvrir un
port, il faut l'écrire, `"0.0.0.0:443:443"`, et l'avoir dans `ports_publics`.

**Votre adresse a changé ?** Vous êtes dehors, mais pas perdu : corrigez `ssh_sources` dans `vps.tfvars`, puis rejouez `plan` et `apply`. C'est
pour cela que ufw laisse le port 22 au pare-feu d'OVHcloud, réglable sans connexion au serveur.

## 8. Vivre avec, puis rendre

- **Lisez chaque plan.** « must be replaced » sur la machine veut dire disque effacé et adresse perdue. `prevent_destroy` l'arrête.
- **Ne changez pas `image` pour mettre à jour** : OVHcloud réinstallerait. Les correctifs passent par le système.
- **Sauvegardez `tofu/terraform.tfstate`** : perdu, OpenTofu ne sait plus qu'il a loué cette machine.
- **Sauvegardez vos données hors du serveur**, et si possible hors de ce compte. Voir [ENSEIGNEMENTS.md](../ENSEIGNEMENTS.md), parties 1 et 2.
- **Continuez avec la [recette](../RECETTE.txt)** : l'étape 1 et les correctifs sont faits, CrowdSec, alertes et SSH par WireGuard restent.

Pour rendre la machine, **données comprises** : passez `prevent_destroy` à `false` dans `tofu/main.tf`, puis

    tofu -chdir=tofu destroy -var-file=vps.tfvars

Vérifiez dans la console qu'il ne reste ni instance, ni volume, ni snapshot. Révoquez ensuite le jeton : console OVHcloud, clés d'API, ou
laissez-le expirer.

## 9. Gamme VPS, ou autre hébergeur

Il n'y a pas de groupe de sécurité : ufw devient le seul filtre. Écrivez `inventaire.ini` à la main :

    [vps]
    mon-vps ansible_host=<adresse> ansible_user=debian

    [vps:vars]
    ports_publics=[80,443]
    ssh_sources_ufw=["<votre adresse>/32"]

Ici, une adresse qui change vous enferme dehors : gardez la console de secours, ou une seconde source. L'empreinte de la clé se lit dans la
console, avant la première connexion, puis `ssh-keyscan -t ed25519 <adresse> > known_hosts` et `ssh-keygen -lf known_hosts` pour comparer.

## Ce qui a été joué, et ce qui ne l'a pas été

Joué une fois, le 28 décembre 2026, avec OpenTofu 1.13.13, le fournisseur OVH 2.27.0 et ansible-core 2.21.7 :

- location en 1 min 40 s ; clé d'hôte vérifiée ; plan suivant sans changement ; adresse absente du fichier d'état, chiffré ;
- Ansible : 15 changements au premier passage, zéro au dernier ; mot de passe et compte root refusés en SSH ;
- depuis une autre machine : 22 muet ; un port publié par Docker ou par Compose sans adresse n'est pas joignable, alors qu'il répond sur le
  serveur ; témoin, le même port publié sur `0.0.0.0` est ouvert ;
- 5432 publié sur `0.0.0.0` par erreur : arrêté par le groupe de sécurité, puisqu'il n'est pas dans `ports_publics` ;
- vrai redémarrage : pare-feu actif, conteneurs revenus ;
- `destroy` refusé par `prevent_destroy`, puis réussi une fois la ligne changée ; rien ne reste au projet.

Pas joué : la création d'un compte ou d'un projet neuf (le nôtre existait), un jeton limité à une adresse, sa révocation, la gamme VPS (partie 9),
le changement de votre adresse, l'accès en IPv6, le mode rescue, et Terraform à la place d'OpenTofu.
