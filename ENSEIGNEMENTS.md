# Ce que nos essais nous ont appris

Point du 28 décembre 2026. Ces leçons complètent la recette. Elles viennent d'essais joués sur de petites machines
louées puis rendues, avec des données fictives. Elles valent pour un seul serveur, sans outil particulier.

Aucun de ces essais n'a tourné sous une charge réelle, et aucun tiers ne les a relus. Un constat sur un fournisseur vaut
pour lui, à cette date : rejouez l'épreuve chez le vôtre.

## 1. Sauvegarder hors du serveur

**Un droit que vous n'avez pas donné n'est pas toujours refusé.** Chez l'hébergeur testé, le propriétaire de l'espace S3
gardait des droits absents de la politique. Écrivez des refus explicites.
*Vérifier :* avec la clé du serveur, lire et effacer une copie doivent être refusés, version précise comprise. Écraser est
accepté, car c'est un dépôt : il faut donc des versions activées, et la première doit rester lisible et identique.

**Un verrou « governance » peut céder au simple droit d'effacer.** Préférez le mode strict (« compliance »).
*Attention :* un verrou strict ne se retire plus, même par vous. Essayez-le un jour avant de le poser pour trente, et
comptez le prix du stockage jusqu'à la fin du verrou.

**Une copie ne s'ouvre pas avec une clé ajoutée après elle.** Avec [age](https://github.com/FiloSottile/age), chiffrez dès
le premier jour vers plusieurs clés, gardées par des personnes ou dans des lieux différents :

    age -R destinataires.txt -o copie.age copie.tar

Une seule clé privée suffit pour ouvrir. Aucune ne doit se trouver sur le serveur.

**Une copie qui s'arrête ne fait pas de bruit.** Alertez sur l'âge du dernier dépôt réussi, pas seulement sur un échec.

## 2. Restaurer pour de vrai

**Les données ne suffisent pas à redémarrer.** Il nous manquait l'adresse exacte de l'image en service. Sauvegardez aussi
la configuration, l'empreinte des images et la liste des volumes.
*Vérifier :* repartez d'une machine neuve, avec les seuls objets sauvegardés. Chronométrez.

**Une restauration ramène les personnes effacées.** Si quelqu'un a demandé l'effacement de ses données, une copie plus
ancienne les fait revenir. Tenez un journal des effacements hors de la base, et rejouez-le après chaque restauration.

**Revenir à l'ancienne image ne suffit pas après une migration.** Le schéma de la base a changé. Copiez la base juste
avant de migrer, et rendez ensemble le schéma, les données et l'image.

## 3. Redémarrer avec un disque chiffré

**Un serveur verrouillé peut sembler en vie.** Il répond au réseau, mais ne sert plus et ne copie plus. Prévoyez qui le déverrouille,
comment, et une alerte qui le dit.
*Vérifier :* redémarrez exprès, un jour calme, et notez ce qui revient seul.

## 4. Durcir l'application

- **Un compte de base de données limité.** Une application propriétaire de sa base peut tout y casser. Un compte pour le
  service, un autre pour les migrations.
- **TLS jusqu'à la base, certificat vérifié.** Essayez une connexion en clair avec le bon mot de passe : elle doit échouer.
- **Des images par empreinte** (`nom@sha256:…`), pas par étiquette seule.
- **Une copie locale des images indispensables.** Un registre public a répondu 403 à notre hébergeur : un correctif urgent
  n'aurait pas pu partir.

## 5. Filtrer les entrées

**Un filtre en service n'est pas un filtre qui filtre.** Le nôtre tournait sans avoir chargé ses règles.
*Vérifier :* après chaque pose, envoyez du dehors une requête permise et une interdite. La première doit passer, la seconde
être refusée. Il faut les deux : avec un contrat illisible, CrowdSec 1.8.3 se disait en bonne santé et refusait tout, donc la
requête interdite seule semblait donner raison au filtre.

**Le message complet du filtre recopie la valeur refusée.** Un mot de passe mal placé peut finir dans vos journaux. Ne
journalisez que le nom du champ. Cela ne suffit pas : le journal d'accès du proxy et la base d'alertes de CrowdSec gardent
aussi l'adresse complète, donc ce qui suit le « ? ».
*Vérifier :* envoyez une valeur témoin inventée, puis cherchez-la dans tous les journaux et dans cette base.

**Le filtre télécharge ses règles au démarrage.** Gardez-en une copie, pour repartir sans réseau.

**Décidez ce qui se passe quand le filtre tombe,** site ouvert ou fermé, puis essayez-le.

## 6. Prévenir la bonne personne

**Un seul chemin d'alerte peut tomber avec le reste.** Ayez-en deux, indépendants. Idéalement, un témoin extérieur
signale aussi que le serveur ne répond plus.

**Un gestionnaire d'alertes redémarré peut taire la panne suivante.** Essayez : coupez, laissez alerter, redémarrez-le,
coupez de nouveau.

**Rien ne doit rouvrir seul une application isolée après une intrusion,** pas même une mise à jour automatique.

## 7. Tester sans se tromper soi-même

La plupart de nos faux résultats venaient de l'épreuve, pas du serveur.

- **Sondez depuis une autre machine.** Testez aussi un port que vous savez ouvert et un que vous savez fermé : sans ces
  deux témoins, le résultat ne veut rien dire.
- **Montrez d'abord que l'attaque réussit sans la défense.** Sinon, un refus ne prouve rien.
- **Pas de `commande | grep -q motif` sous `set -o pipefail`** pour prouver une absence (voir l'étape 12). Passez par un fichier :

      commande > sortie.txt
      if grep -q motif sortie.txt; then echo "présent"; exit 1; fi

  N'écrivez pas `! grep …` seul : sous `set -e`, une commande précédée de `!` n'arrête jamais le script.

- **Attendez un état, pas une durée.** Un délai fixe trop court donne un échec sans panne.
- **Une seule connexion SSH partagée à la fois.** Deux connexions maîtresses sur la même prise, et l'ancienne coupe la
  nouvelle en expirant. Pour voir, puis fermer :

      ssh -O check -o ControlPath=/chemin/de/la/prise utilisateur@serveur
      ssh -O exit  -o ControlPath=/chemin/de/la/prise utilisateur@serveur

- **Ne touchez à rien pendant un contrôle.** Un geste à côté fausse le résultat.
- **Gardez la sortie, rouge ou verte.** Un essai sans sortie conservée ne compte pas.
- **Rejouez.** Une configuration appliquée deux fois ne doit rien changer la seconde fois.

## Pour aller plus loin

[Sluis](https://github.com/gilmry/sluis) automatise ces gestes et tient ses propres enseignements, avec les mesures, dont
ceux d'un cluster de plusieurs machines. Rien ici n'en dépend.
