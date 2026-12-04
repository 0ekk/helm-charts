#!/usr/bin/env bash
# Bumps appVersion/version on every charts/*/Chart.yaml that opts in via the
# upstream annotation, when a newer stable tag exists within the same major.
# Edits the working tree only; prints the path of each changed Chart.yaml.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
source scripts/lib.sh

ANNOTATION_KEY="0ekk.github.io/upstream-repo"

for chart_yaml in charts/*/Chart.yaml; do
  [[ -f "$chart_yaml" ]] || continue

  upstream_repo="$(yq ".annotations[\"${ANNOTATION_KEY}\"] // \"\"" "$chart_yaml")"
  [[ -n "$upstream_repo" ]] || continue

  current_app="$(yq '.appVersion' "$chart_yaml")"
  current_chart="$(yq '.version' "$chart_yaml")"
  current_major="${current_app%%.*}"

  latest_any="$(latest_stable_tag "$upstream_repo")"
  if [[ -n "$latest_any" ]]; then
    latest_any_major="${latest_any#v}"
    latest_any_major="${latest_any_major%%.*}"
    if [[ "$latest_any_major" != "$current_major" ]]; then
      echo "::warning::${chart_yaml}: newer major ${latest_any} available upstream (current ${current_app}); not auto-bumping across majors" >&2
    fi
  fi

  latest_in_major="$(latest_stable_tag "$upstream_repo" "$current_major")"
  [[ -n "$latest_in_major" ]] || continue

  new_app="${latest_in_major#v}"
  [[ "$new_app" != "$current_app" ]] || continue

  upstream_image="$(yq '.annotations["0ekk.github.io/upstream-image"] // ""' "$chart_yaml")"
  if [[ -n "$upstream_image" ]]; then
    # Keep registry/JSON errors fatal. Only a successful lookup can defer a bump.
    image_tags="$(skopeo list-tags "docker://${upstream_image}" | jq -r '.Tags[]')"
    if ! grep -Fxq -- "$new_app" <<< "$image_tags"; then
      echo "Deferring ${chart_yaml}: image ${upstream_image}:${new_app} is not published yet" >&2
      continue
    fi
  fi

  new_chart="$(next_chart_version "$current_chart" "$current_app" "$new_app")"

  yq -i ".appVersion = \"${new_app}\" | .version = \"${new_chart}\"" "$chart_yaml"
  echo "$chart_yaml"
done
