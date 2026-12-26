#!/bin/sh
# Vérifie dès le début du build que GITHUB_TOKEN (groupe « github » de Codemagic) est accepté
# par GitHub : un jeton expiré ne se voyait qu'à la publication, après des minutes de Mac.
# Le jeton n'est jamais affiché.
set -eu
API="${GITHUB_API:-https://api.github.com/repos/popolski/minuit-tv}"
if [ -z "${GITHUB_TOKEN:-}" ]; then
  echo "GITHUB_TOKEN absent (groupe « github » de Codemagic) : rien ne sera publié."
  exit 0
fi
CODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 30 -H "Authorization: Bearer $GITHUB_TOKEN" "$API" || true)
case "$CODE" in
  200) echo "Jeton GitHub accepté." ;;
  401|403|404)
    echo "Jeton GitHub refusé (HTTP $CODE) : expiré, révoqué ou sans accès au dépôt."
    echo "Créer un nouveau jeton (dépôt minuit-tv, Contents : Read and write), puis remplacer"
    echo "GITHUB_TOKEN dans Codemagic, groupe « github »."
    exit 1 ;;
  *) echo "GitHub injoignable pour vérifier le jeton (HTTP $CODE) : on continue." ;;
esac
