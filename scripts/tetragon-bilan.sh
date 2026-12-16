#!/usr/bin/env bash
# Bilan des événements Tetragon (mode audit). Lecture seule.
# Relit le journal JSON exporté (/opt/tetragon/journal) et compte par politique, conteneur
# et binaire, plus les shells lancés dans les conteneurs. Usage : sudo tetragon-bilan.sh [heures, défaut 24]
set -euo pipefail

heures=${1:-24}
[[ $heures =~ ^[0-9]+$ ]] || { echo "durée invalide : $heures (nombre d'heures)" >&2; exit 2; }
journal=${TETRAGON_JOURNAL:-/opt/tetragon/journal}
compgen -G "$journal/tetragon*.log*" >/dev/null || { echo "aucun journal dans $journal" >&2; exit 1; }

noms=$(mktemp); trap 'rm -f "$noms"' EXIT
docker ps -a --no-trunc --format '{{.ID}} {{.Names}}' > "$noms"

cat "$journal"/tetragon*.log* | python3 -I -c '
import sys, json, collections, datetime
heures, fnoms = int(sys.argv[1]), sys.argv[2]
noms = [l.split() for l in open(fnoms) if l.strip()]
def nom(cid):
    if not cid: return "hôte"
    return next((n for i, n in noms if i.startswith(cid)), cid[:12])
limite = datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(hours=heures)
pol, shells, total = collections.Counter(), collections.Counter(), 0
derniers = []
for l in sys.stdin:
    try: e = json.loads(l)
    except ValueError: continue
    t = datetime.datetime.fromisoformat(e.get("time", "1970-01-01T00:00:00Z").replace("Z", "+00:00")[:26] + "+00:00")
    if t < limite: continue
    if "process_kprobe" in e:
        k = e["process_kprobe"]; p = k.get("process", {})
        cible = next((a.get("file_arg", {}).get("path") or a.get("sock_arg", {}).get("daddr") for a in k.get("args", []) if "file_arg" in a or "sock_arg" in a), "-")
        cle = (k.get("policy_name"), nom(p.get("docker")), p.get("binary"))
        pol[cle] += 1; total += 1
        derniers.append((e["time"][:19], k.get("policy_name"), nom(p.get("docker")), p.get("binary"), str(cible), k.get("action")))
    elif "process_exec" in e:
        p = e["process_exec"].get("process", {}); par = e["process_exec"].get("parent", {})
        shells[(nom(p.get("docker")), p.get("binary"), par.get("binary", "-"))] += 1
print("Tetragon : %d événement(s) de politique, %d exec de shell ou outil réseau dans un conteneur, sur %d h" % (total, sum(shells.values()), heures))
print("\nPar politique, conteneur et binaire")
for (a, b, c), n in pol.most_common(30): print("%6d  %-28s  %-24s  %s" % (n, a, b, c))
print("\nShells et outils réseau lancés dans les conteneurs (conteneur, binaire, parent)")
for (a, b, c), n in shells.most_common(30): print("%6d  %-24s  %-16s  %s" % (n, a, b, c))
print("\nDerniers événements de politique (8)")
for d in derniers[-8:]: print("  " + "  ".join(d))
' "$heures" "$noms"
