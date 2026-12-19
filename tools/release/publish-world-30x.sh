#!/usr/bin/env bash
# Explicit owner action only. Not invoked automatically on pushes or by the APK build.
set -euo pipefail
repo=CanisLegatus/beaver-mayhem-topdown
branch=experiment/world-30x
tag=v0.21.0-world30x-preview.1
workflow=.github/workflows/world-30x-experiment.yml
apk=beaver-mayhem-world-30x-experiment-arm64.apk
run="${1:?Provide the successful run ID}";sha="${2:?Provide the reviewed full 40-digit commit SHA}"
[[ "$sha" =~ ^[0-9a-f]{40}$ && "$run" =~ ^[0-9]+$ ]]
head=$(gh api "repos/$repo/git/ref/heads/$branch" --jq .object.sha)
test "$head" = "$sha" || { echo "Branch moved; re-review the new HEAD instead." >&2; exit 1; }
gh api "repos/$repo/actions/runs/$run" | jq -e --arg sha "$sha" --arg branch "$branch" --arg file "$workflow" '.status=="completed" and .conclusion=="success" and .head_branch==$branch and .head_sha==$sha and .path==$file' >/dev/null
tmp=$(mktemp -d);trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
gh run download "$run" --repo "$repo" --name beaver-mayhem-world-30x-android-arm64
grep -Fxq "commit=$sha" BUILD.txt
grep -Fxq 'package=org.canislegatus.beavermayhem.world30' BUILD.txt
grep -Fxq 'generation=12' BUILD.txt
files=("$apk" stockfish-19-source.tar.gz BUILD.txt QA-10.json QA-30.json)
# Require every file we will publish, not just whatever paths the artifact manifest lists.
sha256sum "${files[@]}" > expected; cmp expected SHA256SUMS
sha256sum -c SHA256SUMS
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
  echo 'Preview release already exists. Never overwrite or retarget published builds.' >&2; exit 1
fi
# The tag itself is the promotion approval; require a lightweight direct ref to the reviewed SHA.
gh api "repos/$repo/git/ref/tags/$tag" | jq -e --arg sha "$sha" '.object.type=="commit" and .object.sha==$sha' >/dev/null
latest=$(gh api --method GET "repos/$repo/actions/runs" -f head_sha="$sha" -f branch="$branch" -f per_page=20 --jq '.workflow_runs|map(select(.path==".github/workflows/world-30x-experiment.yml"))|sort_by(.run_number,.run_attempt)|last|.id')
test "$latest" = "$run" || { echo 'A newer build exists. Review the latest build.' >&2; exit 1; }
printf 'Отдельный тестовый мир ×30. Устанавливайте **%s** из Assets. Обычная версия и её сохранения не меняются. Тестовый ключ сборки изолирован.\n\nИсходный коммит: `%s`. Замеры до первого движения и пиковая память: QA-10.json и QA-30.json (Linux headless, не FPS Android).\n' "$apk" "$sha" > notes
# A failed asset upload can leave at most a draft, never a partial public download.
gh release create "$tag" --repo "$repo" --target "$sha" --draft --prerelease --latest=false --title 'Beaver Mayhem: Fixed World ×30 Preview 1' --notes-file notes "${files[@]}" SHA256SUMS
draft=$(gh api --paginate "repos/$repo/releases?per_page=100" --slurp | jq -ce --arg tag "$tag" '[.[][]|select(.tag_name==$tag and .draft)]|if length==1 then .[0] else error("Expected one matching draft") end')
jq -e --arg tag "$tag" '.draft and .prerelease and .tag_name==$tag' <<< "$draft" >/dev/null
for file in "${files[@]}" SHA256SUMS; do
 sha256=$(sha256sum "$file" | cut -d' ' -f1)
 jq -e --arg name "$file" --arg dg "sha256:$sha256" --argjson size "$(stat -c %s "$file")" '[.assets[]|select(.name==$name and .size==$size and .digest==$dg)]|length==1' <<< "$draft" >/dev/null
done
test "$(gh api "repos/$repo/git/ref/heads/$branch" --jq .object.sha)" = "$sha"
gh api "repos/$repo/git/ref/tags/$tag" | jq -e --arg sha "$sha" '.object.type=="commit" and .object.sha==$sha' >/dev/null
gh release edit "$tag" --repo "$repo" --draft=false --prerelease --latest=false
test "$(gh api "repos/$repo/git/ref/tags/$tag" --jq '.object.sha')" = "$sha"
gh release view "$tag" --repo "$repo" --json isDraft,isPrerelease,url,assets --jq '{isDraft,isPrerelease,url,assets:[.assets[]|{name,url}]}'
