#!/bin/sh
# Publie le résumé des tests d'interface et les captures d'écran sur la branche ci-screenshots
# (Codemagic, workflow « captures »). Appelé aussi quand la compilation échoue : les erreurs
# sont alors lisibles sans ouvrir Codemagic. Mode démonstration : aucune donnée personnelle.
#
# Deux envois : le résumé d'abord, seul, pour qu'il arrive même si celui des images échoue.
set -u
REMOTE="${CAPTURES_REMOTE:-https://x-access-token:${GITHUB_TOKEN:-}@github.com/popolski/minuit-tv.git}"
rm -rf shots raw-shots && mkdir shots raw-shots
{
  echo "Captures Codemagic ${BUILD_NUMBER:-?} — commit ${CM_COMMIT:-?}"
  echo
  echo '```'
  [ -f build.log ] && grep -E "error:|warning:.*App/(Sources|UITests)" build.log | sort -u | head -n 80
  [ -f ui-tests.log ] && grep -E "MINUIT-UITEST|Test Case .*(passed|failed)|error:|exceeded|TEST (EXECUTE )?(SUCCEEDED|FAILED)" ui-tests.log | head -n 300
  [ -f ui-tests.log ] && { echo "--- fin du journal"; tail -n 25 ui-tests.log; }
  echo '```'
} > shots/README.md

publish() {
  git -C shots add . || return 1
  git -C shots -c user.name="minuit-ci" -c user.email="minuit-ci@users.noreply.github.com" commit -qm "$1" || return 1
  # Le jeton ne doit pas apparaître dans un message d'erreur de git.
  git -C shots -c http.postBuffer=157286400 push -qf "$REMOTE" ci-screenshots 2>&1 | sed -E 's#//[^@/]*@#//***@#g'
}

git -C shots init -q && git -C shots checkout -q -b ci-screenshots
publish "Résumé des tests, Codemagic ${BUILD_NUMBER:-?}"

if [ -d ui-tests.xcresult ]; then
  xcrun xcresulttool export attachments --path ui-tests.xcresult --output-path raw-shots > /dev/null || true
  [ -f raw-shots/manifest.json ] && cp raw-shots/manifest.json shots/
  # Captures 4K ramenées à 1920 px en JPEG (le contrôle visuel n'en demande pas plus) ;
  # vidéos et autres pièces jointes ignorées.
  for f in raw-shots/*.png raw-shots/*.jpg raw-shots/*.jpeg raw-shots/*.heic; do
    [ -f "$f" ] || continue
    name=$(basename "$f")
    sips -s format jpeg -s formatOptions 80 -Z 1920 "$f" --out "shots/${name%.*}.jpg" > /dev/null 2>&1 || true
  done
  du -sh raw-shots shots
  publish "Captures Codemagic ${BUILD_NUMBER:-?}"
fi
