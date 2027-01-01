#!/bin/bash

# Checks that every feature that changed since its release has a new version. The release skips
# a version that already exists and still succeeds, so a forgotten version goes unnoticed.
#
# It needs jq, and a clone with the full history and the release tags (feature_<id>_<version>).
#
# Run it with:
#   .github/scripts/check-versions.sh

set -u

cd "$(dirname "$0")/../.." || exit 1

# A shallow clone can lack the tags, and would then pass as a repo without releases.
shallow="$(git rev-parse --is-shallow-repository)" || exit 1
if [ "$shallow" != "false" ]; then
    echo "FAIL: this is a shallow clone. Get the full history and the tags first: git fetch --unshallow --tags"
    exit 1
fi

tags="$(git tag --list 'feature_*')" || exit 1
if [ -z "$tags" ]; then
    echo "SKIPPED: this clone has no release tags (a fork can lack them), so there is nothing to compare with"
    exit 0
fi

failures=0

for metadata in src/*/devcontainer-feature.json; do
    folder="$(dirname "$metadata")"
    if ! id="$(jq -er .id "$metadata")" || ! version="$(jq -er .version "$metadata")"; then
        echo "FAIL: can't read the id and version in $metadata"
        failures=$((failures + 1))
        continue
    fi

    tag="feature_${id}_${version}"
    if ! git show-ref --verify --quiet "refs/tags/$tag"; then
        echo "PASS: $id $version is not released yet"
        continue
    fi

    # The release generates README.md after it made the tag, so that file can differ.
    git diff --quiet "refs/tags/$tag" -- "$folder" ":(exclude)$folder/README.md"
    case $? in
        0) echo "PASS: $id didn't change since $version was released" ;;
        1)
            echo "FAIL: $id changed, but $version is already released. Raise the version in $metadata. Changed files:"
            git diff --stat "refs/tags/$tag" -- "$folder" ":(exclude)$folder/README.md"
            failures=$((failures + 1))
            ;;
        *)
            echo "FAIL: can't compare $folder with the tag $tag"
            failures=$((failures + 1))
            ;;
    esac
done

if [ "$failures" -gt 0 ]; then
    echo "$failures failed"
    exit 1
fi
echo "Every changed feature has a new version"
