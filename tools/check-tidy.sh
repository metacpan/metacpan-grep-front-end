#!/bin/bash
# Perltidy ratchet for the Perl files a branch changes against BASE (default origin/master).
# A file tidy on BASE, or new, must be tidy now (exit 1); a file already untidy on BASE only warns.
set -euo pipefail

base=${1:-origin/master}
profile=.perltidyrc
status=0

while IFS= read -r file; do
    [[ -f "$file" ]] || continue
    if ! perltidy --profile="$profile" -st "$file" | cmp -s - "$file"; then
        if git cat-file -e "$base:$file" 2>/dev/null; then
            tmp=$(mktemp)
            git show "$base:$file" > "$tmp"
            if ! perltidy --profile="$profile" -st "$tmp" | cmp -s - "$tmp"; then
                echo "::warning file=$file::not tidy (already untidy on $base); run: perltidy --profile=$profile -b -bext=/ $file"
                rm -f "$tmp"
                continue
            fi
            rm -f "$tmp"
        fi
        echo "::error file=$file::not tidy; run: perltidy --profile=$profile -b -bext=/ $file"
        status=1
    fi
done < <(git diff --name-only --diff-filter=ACMR "$base"...HEAD -- \
    'src/*.pm' 'src/*.pl' 'src/*.t' 'src/*.psgi' 'tools/*.pl')

exit "$status"
