#!/bin/bash
# Fails when a tracked file has Cyrillic outside the Russian localization, the tests, README.ru.md with the links to it, and model output quoted in «» in BENCHMARKS.md.
set -euo pipefail
cd "$(dirname "$0")/.."
# `<<>>` opens each name as a file only: a tracked file named like a command must not run.
found="$(git ls-files -z -- . ':!Packages/Titron/Localization/ru.lproj' ':!Packages/Titron/Tests' ':!README.ru.md' ':!*.icns' ':!docs/images' | xargs -0 perl -CSD -Mutf8 -e '
    while (<<>>) {
        s/«[^»]*»//g if $ARGV eq "docs/BENCHMARKS.md";
        s/\[[^\]]*\]\(README\.ru\.md\)//g if $ARGV =~ /^README/;
        print "$ARGV:$.: $_" if /\p{Cyrillic}/;
        close ARGV if eof;
    }' --)"
[ -z "$found" ] && { echo "No Cyrillic outside the allowed places"; exit 0; }
echo "$found"; exit 1
