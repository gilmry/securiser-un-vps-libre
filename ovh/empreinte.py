#!/usr/bin/env python3
"""Vérifie la clé d'hôte SSH du serveur avant la première connexion.

    empreinte.py <identifiant> <adresse>

L'empreinte attendue est lue dans le journal de démarrage, par l'API d'OVHcloud ; la clé présentée est lue par le réseau.
Si elles sont égales, la clé est écrite dans ./known_hosts. Lecture seule chez OVHcloud ; rien de secret n'est affiché.
"""
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

API = "https://eu.api.ovh.com"


def ouvrir(url, entetes=None):
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=entetes or {}), timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"🔴 l'API d'OVHcloud répond {e.code} : droits du jeton, projet ou identifiant à revoir")


def lire(chemin):
    e = os.environ
    url, heure = f"{API}/v2{chemin}", str(ouvrir(f"{API}/1.0/auth/time"))
    signe = "+".join([e["OVH_APPLICATION_SECRET"], e["OVH_CONSUMER_KEY"], "GET", url, "", heure])
    return ouvrir(url, {"X-Ovh-Application": e["OVH_APPLICATION_KEY"], "X-Ovh-Consumer": e["OVH_CONSUMER_KEY"],
                        "X-Ovh-Timestamp": heure, "X-Ovh-Signature": "$1$" + hashlib.sha1(signe.encode()).hexdigest()})


def attendue(machine):
    chemin = f"/publicCloud/project/{os.environ['OVH_CLOUD_PROJECT_SERVICE']}/compute/instance/{machine}/consoleOutput"
    for _ in range(20):
        vues = set(re.findall(r"SHA256:[A-Za-z0-9+/]{43}(?= [^()]{0,80}\(ED25519\))", json.dumps(lire(chemin))))
        if len(vues) == 1:
            return vues.pop()
        time.sleep(15)  # le premier démarrage prend une à trois minutes
    sys.exit("🔴 empreinte absente du journal de démarrage : ne vous connectez pas")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    machine, adresse = sys.argv[1:]
    voulue = attendue(machine)
    cle = subprocess.run(["ssh-keyscan", "-T", "10", "-t", "ed25519", adresse], capture_output=True, text=True).stdout
    if not cle:
        sys.exit("🔴 le serveur ne répond pas en SSH : votre adresse est-elle bien dans ssh_sources ?")
    vue = subprocess.run(["ssh-keygen", "-lf", "-"], input=cle, capture_output=True, text=True).stdout.split()[1]
    if vue != voulue:
        sys.exit("🔴 la clé présentée n'est pas celle du journal de démarrage : NE VOUS CONNECTEZ PAS")
    with open("known_hosts", "w", encoding="utf-8") as f:
        f.write(cle)
    print("🟢 clé d'hôte vérifiée, écrite dans known_hosts")


main()
