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

SHOTS_BRANCH="${MINUIT_SHOTS_BRANCH:-ci-screenshots}"
case "$SHOTS_BRANCH" in
  ci-screenshots|ci-screenshots-codex|ci-errors-codex) ;;
  *) exit 2 ;;
esac

publish() {
  git -C shots add . || return 1
  git -C shots -c user.name="minuit-ci" -c user.email="minuit-ci@users.noreply.github.com" commit -qm "$1" || return 1
  # Le jeton ne doit pas apparaître dans un message d'erreur de git.
  git -C shots -c http.postBuffer=157286400 push -qf "$REMOTE" "$SHOTS_BRANCH" 2>&1 | sed -E 's#//[^@/]*@#//***@#g'
}

git -C shots init -q && git -C shots checkout -q -b "$SHOTS_BRANCH"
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
  # Blocages : XCTest joint un relevé (spindump) ; seule la pile du fil principal de Minuit
  # est gardée, et affichée dans le journal.
  for f in raw-shots/*.txt; do
    [ -f "$f" ] || continue
    awk -v name="$(basename "$f")" '
      /^Process:/ { mine = ($0 ~ /^Process: +Minuit( \[|$)/); show = 0 }
      mine && /^ *Thread 0x/ { show = ($0 ~ /com.apple.main-thread/ && !done) ; if (show) { done = 1; print "=== " name } }
      show && n < 120 { print; n++ }
      END { if (!done) print "=== " name " : fil principal de Minuit absent du relevé" }' "$f"
  done > shots/blocages.txt
  cat shots/blocages.txt
  du -sh raw-shots shots
  publish "Captures Codemagic ${BUILD_NUMBER:-?}"
fi
