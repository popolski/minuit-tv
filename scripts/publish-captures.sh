#!/bin/sh
# Publie les captures d'écran et le résumé des tests d'interface sur la branche ci-screenshots
# (Codemagic, workflow « captures »). Appelé aussi quand la compilation échoue : les erreurs
# sont alors lisibles sans ouvrir Codemagic. Mode démonstration : aucune donnée personnelle.
set -eu
rm -rf shots && mkdir shots
[ -d ui-tests.xcresult ] && xcrun xcresulttool export attachments --path ui-tests.xcresult --output-path shots || true
{
  echo "Captures Codemagic ${BUILD_NUMBER:-?} — commit ${CM_COMMIT:-?}"
  echo
  echo '```'
  [ -f build.log ] && grep -E "error:|warning:.*App/(Sources|UITests)" build.log | sort -u | head -n 80
  [ -f ui-tests.log ] && grep -E "MINUIT-UITEST|Test Case .*(passed|failed)|error:|TEST (EXECUTE )?(SUCCEEDED|FAILED)" ui-tests.log | head -n 300
  echo '```'
} > shots/README.md || true
cd shots
git init -q && git checkout -q -b ci-screenshots
git add .
git -c user.name="minuit-ci" -c user.email="minuit-ci@users.noreply.github.com" commit -qm "Captures Codemagic ${BUILD_NUMBER:-?}"
git push -qf "https://x-access-token:${GITHUB_TOKEN}@github.com/popolski/minuit-tv.git" ci-screenshots
echo "Captures publiées sur la branche ci-screenshots."
