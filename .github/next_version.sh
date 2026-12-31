#!/usr/bin/env bash
# Which version comes next? Compares this commit with the last release, and prints two lines for GitHub:
#   version=0.3.0      empty if nothing changed that players would get
#   why=a new level
#
# 0.2.4 -> 0.3.0 for something big: a new level, 500 changed lines or more, or old and new can't play online together.
# 0.2.4 -> 0.2.5 for everything else.
# 0.2.4 -> 1.0.0 only if somebody says so. [major] or [minor] in a commit message or in the title of a pull request
# decides it by hand, and so does a number after the script's name.
set -euo pipefail
cd "$(dirname "$0")/.."

BIG=500                                 # lines. New features had more than that so far, and fixes at most about 300
CODE=(src scenes shaders songs)         # where lines are counted
NOT_IN_THE_GAME=(':(exclude)tests' ':(exclude)docs' ':(exclude)tools' ':(exclude).*' ':(exclude)*.md')

say() {
	echo "version=$1"
	echo "why=$2"
	exit 0
}

wanted="${1:-}"
last=$(git tag --list 'v*' --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1 || true)

if [ -n "$wanted" ]; then
	[[ "$wanted" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "A version looks like 1.0.0, not like $wanted" >&2; exit 1; }
	newest=$(printf '%s\n' "${last#v}" "$wanted" | sort -V | tail -n 1)
	[ "$newest" = "$wanted" ] && [ "v$wanted" != "$last" ] || { echo "$wanted has to be higher than the last release, $last" >&2; exit 1; }
	say "$wanted" "chosen by hand"
fi
[ -n "$last" ] || say "$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)" "the first release"

[ -n "$(git diff --name-only "$last" HEAD -- . "${NOT_IN_THE_GAME[@]}")" ] || say "" "nothing changed in the game since $last"

IFS=. read -r major minor patch <<< "${last#v}"
messages=$(git log --format=%B "$last..HEAD")
lines=$(git diff --numstat "$last" HEAD -- "${CODE[@]}" ':(exclude)*.uid' | awk '{ sum += $1 + $2 } END { print sum + 0 }')
levels=$(git diff --diff-filter=A --name-only "$last" HEAD -- 'songs/*.json')
protocol=$(git diff "$last" HEAD -- src/online/same_game.gd | grep -E '^[+-]const PROTOCOL' || true)

[[ "$messages" != *"[major]"* ]] || say "$((major + 1)).0.0" "a commit says [major]"
[[ "$messages" != *"[minor]"* ]] || say "$major.$((minor + 1)).0" "a commit says [minor]"
[ -z "$levels" ] || say "$major.$((minor + 1)).0" "a new level"
[ -z "$protocol" ] || say "$major.$((minor + 1)).0" "it can't play online with $last"
[ "$lines" -lt "$BIG" ] || say "$major.$((minor + 1)).0" "a big change (lines: $lines)"
say "$major.$minor.$((patch + 1))" "a small change (lines: $lines)"
