#!/bin/bash
#
# Tells Bing and the other IndexNow engines that the site changed. Run after GitHub Pages has deployed it.
set -euo pipefail

# The key must match the file name docs/<key>.txt, or every ping is rejected.
KEY=923d69de59951dd9aec8b456e2fff928
SITE=https://reppden.github.io/dockfixer

curl -sS -o /dev/null -w "IndexNow: HTTP %{http_code}\n" \
  -H "Content-Type: application/json; charset=utf-8" \
  -d "{\"host\":\"reppden.github.io\",\"key\":\"$KEY\",\"keyLocation\":\"$SITE/$KEY.txt\",\"urlList\":[\"$SITE/\",\"$SITE/privacy.html\",\"$SITE/terms.html\"]}" \
  https://api.indexnow.org/indexnow
