# ARGUS-BOT v1.0 — le crawler-indexeur nouvelle génération

**L'Œil Universel du web** — crawler, indexeur et moteur de recherche local, plus
intelligent que l'ancien bot, testable 100 % en local, prêt pour le centre de
données.

**Aissa Mohammedi DGK** — projet indépendant, non affilié à Google.

---

## 1. Comment le « vieux » GoogleBot est fabriqué (recherche)

Faits vérifiés dans la documentation officielle Google Search Central (robots.txt
spec, vérification des crawlers, Crawling December : HTTP caching) et analyse
Ahrefs 2026 :

| Mécanisme du vrai GoogleBot | Détail |
|---|---|
| **Robots Exclusion Protocol** | RFC 9309 ; télécharge `/robots.txt` avant chaque site ; le motif **le plus long** gagne, égalité → `Allow` ; wildcards `*` et `$` ; robots.txt plafonné à 500 KiB |
| **Cache HTTP conditionnel** | Requêtes `If-None-Match` / ETag et `If-Modified-Since` exactement comme le standard HTTP → réponses **304** quasi gratuites |
| **Transferts** | HTTP/1.1 **et** HTTP/2 (choisi selon les perfs), gzip / deflate / **Brotli** |
| **Plafond** | ~**15 Mo** par ressource |
| **Rendu JS** | Service de rendu « evergreen » Chromium (WRS) : exécute JS/CSS/XHR avant indexation |
| **Budget de crawl** | = capacité × demande ; ressources de rendu débitées du budget de l'hôte |
| **Anti-spoofing** | Vérification par **reverse DNS** (`crawl-*.googlebot.com`) + forward DNS de confirmation, ou plages IP publiées |
| **Distribution** | Des milliers de machines ; index temps réel depuis **Caffeine** ; PageRank au classement |

## 2. Ce qu'ARGUS fait de PLUS intelligent

| Capacité | GoogleBot | ARGUS-BOT |
|---|---|---|
| robots.txt (match le plus long, wildcards, `$`) | ✔ | ✔ identique |
| **Crawl-delay** | ✘ ignoré | ✔ **honoré par hôte** — plus poli que Google |
| ETag / If-Modified-Since → 304 | ✔ | ✔ |
| gzip / deflate | ✔ | ✔ (Brotli : roadmap) |
| Plafond 15 Mo | ✔ | ✔ |
| Sitemap auto-découvert depuis robots.txt | ✔ | ✔ + bonus de priorité |
| Reverse DNS + forward (anti-spoof) | sur ses propres bots | ✔ sur **chaque hôte visité** (journalisé) |
| Rendu JavaScript | ✔ Chromium | ✘ mais **détection** `RENDU_JS_REQUIS` (scripts > 5 et peu de texte) |
| PageRank | au classement | ✔ calculé en local, visible sur l'écran |
| Recherche intégrée | — (Google Search, séparé) | ✔ **BM25 + extraits surlignés** dans l'index même |
| Détection langue / sujet | interne | ✔ FR/EN + sujets (tech, commerce, presse, docs) |
| Détection de spam | interne | ✔ densité de mots-clés > 8 % → `SPAM_DENSITE` |
| Doublons de contenu | interne | ✔ empreinte SHA-1 du texte → `DOUBLON` filtré |
| Qualité / SmartScore | interne | ✔ 0–1 (longueur, structure, lisibilité Flesch FR, données structurées) |
| JSON-LD + OpenGraph | ✔ | ✔ extraits et comptés |
| **Mode centre de données** | milliers de machines | ✔ protocole **workers** join/claim/results avec token |
| Grand écran temps réel | — | ✔ dashboard HD + SSE |
| Selftest | — | ✔ **27 contrôles** automatiques |

## 3. Démarrage rapide (100 % local, zéro internet)

```bash
python argus.py demo --port 8090
```

ARGUS construit un mini-web de démo (3 sites : journal, boutique, docs — 20 pages
avec robots.txt, sitemap.xml, piège à doublon, page gzip, page anglaise), le
crawl en respectant tout, puis affiche le **grand écran HD** :
`http://127.0.0.1:8090/` — recherche, KPI, hôtes, journal temps réel.

## 4. Vrai crawl internet

```bash
python argus.py crawl --seeds https://example.org,https://www.python.org \
       --pages 100 --delai 1.0 --profondeur 2 --port 8090
```

Preuve exécutée : 19 pages réelles de python.org / docs.python.org / pypi.org /
wiki.python.org / pyfound.blogspot.com indexées, 2 refus robots.txt réels
respectés, 1 doublon réel filtré, DNS vérifié (151.101.192.223).

L'User-Agent est identifiable et honnête :
`Mozilla/5.0 (compatible; ArgusBot/1.0; +http://argus.dgk/bot; Aissa Mohammedi DGK)`

## 5. Mode centre de données

Le CENTRE garde l'index, la frontière et l'écran ; les WORKERS (machines du
datacenter) crawlent et renvoient les pages :

```bash
# Machine A — le centre
python argus.py server --port 8090
curl -X POST -d '{"seeds":["https://example.org"]}' http://centA:8090/api/crawl

# Machines B, C, D — les workers
python argus.py worker --center http://centA:8090 --name datacenter-1 --pages 500
python argus.py worker --center http://centA:8090 --name datacenter-2
```

Protocole (token automatique) :
- `POST /api/worker/join {"name":...}` → `{"token":...}`
- `GET /api/worker/claim?token=...&n=4` → tâches de la frontière
- `POST /api/worker/results {"token":...,"pages":[...]}` → pages indexées au
  centre (politesse + robots.txt gérés par chaque worker, doublons détectés au
  centre).

## 6. API

| Route | Type | Rôle |
|---|---|---|
| `/api/health` | GET | vie du bot + signature |
| `/api/state` | GET | état complet (moteur, index, hôtes, PageRank) |
| `/api/search?q=` | GET | **recherche BM25** + extraits |
| `/api/pages?limit&topic&lang` | GET | dernières pages |
| `/api/hosts` | GET | politesse / erreurs / DNS par hôte |
| `/api/pagerank` | GET | top PageRank |
| `/api/events?since=` | GET | journal d'événements |
| `/api/stream` | GET | **SSE** : `tick` 1 s + `evt` temps réel |
| `/api/crawl` | POST | `{"seeds":[...]}` démarrer / enrichir |
| `/api/crawl/stop`, `/api/crawl/resume` | POST | pause / reprise (reprise d'un crawl fini = 2e passe → 304) |
| `/api/limit` | POST | `{"pages":200}` budget |
| `/api/worker/join`, `claim`, `results` | mixte | protocole datacenter |

## 7. Selftest — 27 contrôles

```bash
python argus.py selftest
```

9 sections : identité, URL & robots.txt, frontière & politesse, réseau (gzip,
ETag→304, anti-spoof DNS), analyse intelligente (langue, spam, SmartScore),
index (BM25, doublons, PageRank), crawl de bout en bout (robots respecté,
sitemap découvert, 2e passe 304), centre de données (worker complet), API &
écran. Résultat attendu : **27/27 TOUT PASSE (~3 s)**.

## 8. Limites honnêtes

- HTTP/1.1 keep-alive uniquement (HTTP/2 et Brotli : roadmap — stdlib Python).
- Pas d'exécution JavaScript (les pages JS-lourdes sont marquées `RENDU_JS_REQUIS`).
- Index mono-fichier SQLite WAL (millions de pages → sharding à prévoir).
- Grand écran sans authentification (ne pas exposer en public sans proxy).
- Crawl par hôte au plafond 15 Mo ; les pages non-200 ne sont pas re-tentées
  (les 5xx mériteraient une file de retry).

## 9. Architecture

```
argus_bot/
├── argus.py              lanceur : demo · crawl · server · worker · selftest · rapport
├── selftest.py           27 contrôles automatiques
└── argus/
    ├── robots.py         RFC 9309 : match le plus long, wildcards, Crawl-delay, Sitemap, cache TTL
    ├── fetcher.py        keep-alive pool, gzip/deflate, ETag→304, 15 Mo, redirects, verify_host DNS
    ├── parser.py         HTML → PageData + langue FR/EN, Flesch FR, sujet, spam, SmartScore
    ├── scheduler.py      frontière prioritaire (heapq), politesse par hôte, canonisation
    ├── indexer.py        SQLite WAL : pages/terms/links/hosts, BM25, PageRank, doublons SHA-1
    ├── search.py         BM25 + extraits
    ├── engine.py         EventBus + CrawlerEngine (N workers, robots cache, sitemaps, nofollow)
    ├── worker.py         worker datacenter (join/claim/results)
    ├── api.py            API HTTP + SSE + protocole workers
    ├── demo_sites.py     mini-web de démo local (3 sites, pièges pédagogiques)
    └── dashboard.html    grand écran HD (recherche, capteurs, carte, journal, contrôles)
```

---
ARGUS-BOT v1.0.0 — *voir tout, tout indexer, tout comprendre* — **Aissa Mohammedi DGK**
