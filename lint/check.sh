#!/usr/bin/env bash
# The checks of every repo of ours, the same on a developer's machine and in CI. Run it from anywhere inside the repo:
#
#   ../swift-multiplatform-tools/lint/check.sh          all checks
#   ../swift-multiplatform-tools/lint/check.sh --all    ... and print every warning, not only their count
#   ../swift-multiplatform-tools/lint/check.sh --sync   copy the shared files into this repo
#   ../swift-multiplatform-tools/lint/check.sh fix      format and correct the changed files; fix --all: every file
#   ../swift-multiplatform-tools/lint/check.sh explain  each Compose lint finding with why and how; explain Rule: that rule
#
# fix leaves generated files alone, and what .github/no-format.txt lists (one shell pattern a line). In files translated from
# Google's it changes whitespace only. Build and test after it: a correction is not checked by the compiler here.
#
# It fails only for what was clean when it came: SwiftLint rules in error-rules.txt, Compose lint errors, format in files that
# were formatted (new files too, once the repo is reformatted), license headers where a repo has them, and secrets or agent files. It changes no source.
# LINT_BASE: what "changed" is measured against (default origin/main).
set -euo pipefail

swiftlint_version=0.65.1
# Compose lint lives in swift-multiplatform. A repo that has no copy gets this one.
composelint_commit=cd60ce3003578e1f26435a65fdfe4ff14c54af36
composelint_sha256=410452f290a87f8db1f6ac4711a25e9206608f0c8a06b197094309739fa5ad72

here=$(cd "$(dirname "$0")" && pwd)
cd "$(git rev-parse --show-toplevel)"
cache=${XDG_CACHE_HOME:-$HOME/.cache}/swift-multiplatform-lint
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

shared=".swiftlint.yml .swift-format .editorconfig"
skill=.claude/skills/compose-ui/SKILL.md
# The lint's own fixtures are wrong on purpose.
compose_files() { git grep --untracked -lE '@Composable|^import SwiftMultiplatform(Runtime)?$' -- '*.swift' ':!Tools/ComposeLintTests' || true; }

show_all=0 command=check rule=""
for arg in "$@"; do
    case $arg in
        --all) show_all=1 ;;
        fix | explain) command=$arg ;;
        --sync)
            for f in $shared; do cp "$here/$f" "$f"; done
            if [ -n "$(compose_files)" ] || [ -f "$skill" ]; then mkdir -p "$(dirname "$skill")"; cp "$here/compose-ui/SKILL.md" "$skill"; fi
            exit 0 ;;
        *) [ $command = explain ] || { echo "usage: check.sh [--all | --sync | fix [--all] | explain [Rule]]" >&2; exit 2; }; rule=$arg ;;
    esac
done

get_swiftlint() {
    if command -v swiftlint >/dev/null && [ "$(swiftlint version)" = $swiftlint_version ]; then
        swiftlint=$(command -v swiftlint)
    else
        case "$(uname -s)-$(uname -m)" in
            Darwin-*) name=portable_swiftlint sum=c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0 ;;
            Linux-x86_64) name=swiftlint_linux_amd64 sum=caeed6f4a679c35539ffaf124f6c4ab4a8416917f7d8796279dc52b74026059d ;;
            Linux-aarch64) name=swiftlint_linux_arm64 sum=9ffa52f478e6d8eb485d37d14715ffac90abc81c58f3370d598bf75be05605f8 ;;
            *) echo "No SwiftLint for $(uname -s) $(uname -m)." >&2; exit 1 ;;
        esac
        dir=$cache/swiftlint-$swiftlint_version
        # Linux takes the static build: the other one needs libraries that not every distribution has (libxml2.so.2). It has
        # no SourceKit, so it skips the custom rules and statement_position: warnings only, and Compose lint covers the former.
        binary=swiftlint
        [ "$(uname -s)" != Linux ] || binary=swiftlint-static
        if [ ! -x "$dir/$binary" ]; then
            mkdir -p "$dir"
            download "https://github.com/realm/SwiftLint/releases/download/$swiftlint_version/$name.zip" $sum "$dir/$name.zip"
            unzip -oq "$dir/$name.zip" -d "$dir"
            chmod +x "$dir/$binary"
        fi
        swiftlint=$dir/$binary
    fi
}

# Leaves the findings in $tmp/composelint and the exit status in $status.
run_compose_lint() {
    composelint=Tools/ComposeLint.swift
    if [ ! -f $composelint ]; then
        composelint=$cache/ComposeLint-$composelint_commit.swift
        if [ ! -f "$composelint" ]; then
            mkdir -p "$cache"
            download "https://raw.githubusercontent.com/CubanAzcuy/swift-multiplatform/$composelint_commit/Tools/ComposeLint.swift" $composelint_sha256 "$composelint"
        fi
    fi
    files=()
    while IFS= read -r f; do files+=("$f"); done <"$tmp/compose"
    # What was there when a rule arrived is listed in the repo, and only what is new is reported.
    options=()
    [ ! -f .composelint-baseline ] || options=(--baseline .composelint-baseline)
    status=0
    swift "$composelint" ${options[@]+"${options[@]}"} "${files[@]}" >"$tmp/composelint" 2>"$tmp/err" || status=$?
}

base=${LINT_BASE:-origin/main}
# "status<tab>path" or "R<n><tab>old<tab>new" of the Swift files changed against $mb, and the new ones.
changed_files() {
    git diff --name-status -M --diff-filter=AMR "$mb" -- '*.swift'
    git ls-files --others --exclude-standard -- '*.swift' | sed 's/^/A	/'
}

# Never formatted: generated files, the linter's own wrong-on-purpose fixtures, and what the repo lists.
left_alone() {
    case $1 in *.generated.swift | Tools/ComposeLintTests/*) return 0 ;; esac
    if [ -f .github/no-format.txt ]; then
        while IFS= read -r pattern; do
            case $pattern in "" | "#"*) continue ;; esac
            # shellcheck disable=SC2254
            case $1 in $pattern) return 0 ;; esac
        done <.github/no-format.txt
    fi
    head -n 20 "$1" | grep -qE '^//.*(GENERATED|@generated|[Dd]o not edit)'
}
translated() { head -c 1600 "$1" | grep -q 'Android Open Source Project'; }

if [ $command = explain ]; then
    explain() { awk -v r="## $1" '$0 == r {on=1; print; next} /^## / {on=0} on' "$here/compose-explain.md"; }
    if [ -n "$rule" ]; then explain "$rule"; exit 0; fi
    compose_files >"$tmp/compose"
    [ -s "$tmp/compose" ] || { echo "no Compose code"; exit 0; }
    run_compose_lint
    [ -s "$tmp/composelint" ] || { cat "$tmp/err"; exit "$status"; }
    sed -n 's/.*: [a-z]*: \[\([A-Za-z]*\)\].*/\1/p' "$tmp/composelint" | sort -u >"$tmp/rules"
    while IFS= read -r r; do
        echo; explain "$r"; grep -F "[$r]" "$tmp/composelint" | sed 's/: \[[A-Za-z]*\] / /'
    done <"$tmp/rules"
    exit 0
fi

if [ $command = fix ]; then
    if [ $show_all = 1 ]; then
        git ls-files -- '*.swift' >"$tmp/scope"
    else
        mb=$(git merge-base "$base" HEAD) || { echo "$base is not in this clone: fetch it, set LINT_BASE, or use fix --all" >&2; exit 1; }
        changed_files | awk -F'\t' '{print $NF}' >"$tmp/scope"
    fi
    ours=() google=() skipped=0
    while IFS= read -r f; do
        [ -f "$f" ] || continue
        if left_alone "$f"; then skipped=$((skipped + 1)); elif translated "$f"; then google+=("$f"); else ours+=("$f"); fi
    done <"$tmp/scope"
    if [ ${#ours[@]} -gt 0 ]; then
        # First what changes the code's shape, then the linter and the formatter over the result.
        printf '%s\n' "${ours[@]}" >"$tmp/compose"
        run_compose_lint
        swift "$here/fix.swift" defaults "$tmp/composelint"
        swift "$here/fix.swift" chains "${ours[@]}"
        get_swiftlint
        printf '%s\0' "${ours[@]}" | xargs -0 "$swiftlint" lint --fix --config "$here/.swiftlint.yml" --quiet >/dev/null
        printf '%s\0' "${ours[@]}" | xargs -0 swift format format --in-place --configuration "$here/.swift-format"
        swift "$here/fix.swift" join "${ours[@]}"
    fi
    kept=0
    for f in ${google[@]+"${google[@]}"}; do
        swift format format --configuration "$here/swift-format-translated.json" "$f" >"$tmp/formatted"
        if [ "$(tr -d '[:space:]' <"$f" | cksum)" = "$(tr -d '[:space:]' <"$tmp/formatted" | cksum)" ]; then
            cat "$tmp/formatted" >"$f"
        else
            kept=$((kept + 1)); echo "left as it is (formatting would change more than whitespace): $f"
        fi
    done
    echo "fixed ${#ours[@]} of our files and ${#google[@]} translated ones (whitespace only, $kept of them left); $skipped left alone"
    echo "Now build, test, and run check.sh. What is left needs a person: check.sh --all lists it, check.sh explain says how."
    exit 0
fi

failed=""
fail() { failed="$failed $1"; }
section() { printf '\n== %s\n' "$1"; }

sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -c1-64; }
# download URL SHA256 FILE
download() {
    curl -fsSL --retry 3 -o "$3.part" "$1"
    [ "$(sha256 "$3.part")" = "$2" ] || { echo "Checksum of $1 is wrong." >&2; exit 1; }
    mv "$3.part" "$3"
}

# --- the shared files are the shared ones
section "Shared files"
bad=0
for f in $shared; do
    cmp -s "$here/$f" "$f" || { echo "error: $f differs from swift-multiplatform-tools/lint/$f, or is missing"; bad=1; }
done
if [ -f "$skill" ]; then
    cmp -s "$here/compose-ui/SKILL.md" "$skill" || { echo "error: $skill differs from swift-multiplatform-tools/lint/compose-ui/SKILL.md"; bad=1; }
elif [ -n "$(git grep -l '@Composable' -- '*.swift' || true)" ]; then
    echo "error: this repo has Compose code and no $skill"; bad=1
fi
if [ $bad = 0 ]; then echo "ok"; else echo "check.sh --sync copies them."; fail shared-files; fi

# --- SwiftLint
section "SwiftLint $swiftlint_version"
get_swiftlint

if ! "$swiftlint" version >/dev/null 2>"$tmp/err"; then
    cat "$tmp/err"; echo "error: SwiftLint did not run: no count"; fail swiftlint
elif [ -n "$(git ls-files -- '*.swift')" ]; then
    only=()
    while IFS= read -r rule; do
        case $rule in "" | "#"*) ;; *) only+=(--only-rule "$rule") ;; esac
    done <"$here/error-rules.txt"
    lint() { git ls-files -z -- '*.swift' | xargs -0 "$swiftlint" lint --config "$here/.swiftlint.yml" --quiet --force-exclude "$@"; }
    if lint --strict "${only[@]}" >"$tmp/errors" 2>"$tmp/err"; then
        echo "no errors"
    else
        cat "$tmp/errors" "$tmp/err"; fail swiftlint
    fi
    if lint --lenient >"$tmp/warnings" 2>"$tmp/err"; then
        echo "warnings: $(grep -c ': warning: ' "$tmp/warnings" || true)"
        if [ $show_all = 1 ]; then
            cat "$tmp/warnings"
        else
            sed -n 's/.*: warning: .* (\([a-z_]*\))$/\1/p' "$tmp/warnings" | sort | uniq -c | sort -rn | head -8
        fi
    else
        cat "$tmp/err"; echo "error: SwiftLint did not run: no count"; fail swiftlint
    fi
fi

# --- Compose lint
section "Compose lint"
compose_files >"$tmp/compose"
if [ ! -s "$tmp/compose" ]; then
    echo "no Compose code"
else
    run_compose_lint
    if [ $show_all = 1 ]; then cat "$tmp/composelint"; else grep ': error: ' "$tmp/composelint" || true; fi
    if [ $status != 0 ] && ! grep -q ': error: ' "$tmp/composelint"; then
        cat "$tmp/err"; echo "error: Compose lint did not run: no count"; fail compose-lint
    else
        echo "warnings: $(grep -c ': warning: ' "$tmp/composelint" || true)"
        [ $status = 0 ] || { cat "$tmp/err"; fail compose-lint; }
    fi
fi

# --- one .call() per line: a warning, which check.sh fix puts right
section "Chains of calls"
ours=()
while IFS= read -r f; do
    [ ! -f "$f" ] || left_alone "$f" || translated "$f" || ours+=("$f")
done < <(git ls-files -co --exclude-standard -- '*.swift')
if [ ${#ours[@]} = 0 ]; then
    echo "warnings: 0"
elif swift "$here/fix.swift" chains --check "${ours[@]}" >"$tmp/chains" 2>"$tmp/err"; then
    echo "warnings: $(grep -c 'warning:' "$tmp/chains" || true)"
    [ $show_all = 0 ] || cat "$tmp/chains"
else
    cat "$tmp/err"; echo "error: the chain check did not run: no count"; fail chains
fi

# --- format, of the files changed against the base
section "swift format (changed files)"
if ! mb=$(git merge-base "$base" HEAD 2>/dev/null); then
    echo "not checked: $base is not in this clone"
else
    changed_files >"$tmp/changed"
    checked=0 old=0 new=0 bad=0
    # A new file that is not formatted only warns until the repo has had its reformat commit, which this file names.
    strict=0
    [ ! -f .git-blame-ignore-revs ] || strict=1
    # Formatted: swift format has nothing to say, or the file is what check.sh fix makes of it.
    format() {
        swift format lint --strict --configuration "$config" "$1" && return
        swift format format --configuration "$config" "$1" >"$tmp/again.swift"
        swift "$here/fix.swift" join "$tmp/again.swift"
        cmp -s "$1" "$tmp/again.swift"
    }
    while IFS=$'\t' read -r status from to; do
        file=${to:-$from}
        ! left_alone "$file" || continue
        checked=$((checked + 1))
        config=$here/.swift-format
        ! translated "$file" || config=$here/swift-format-translated.json
        format "$file" >"$tmp/format" 2>&1 && continue
        # A file that was not formatted before the change only warns.
        if [ "${status:0:1}" = A ] && [ $strict = 0 ]; then
            new=$((new + 1))
            [ $show_all = 0 ] || cat "$tmp/format"
        elif [ "${status:0:1}" != A ] && git show "$mb:$from" >"$tmp/before.swift" && ! format "$tmp/before.swift" >/dev/null 2>&1; then
            old=$((old + 1))
            [ $show_all = 0 ] || cat "$tmp/format"
        else
            cat "$tmp/format"; bad=1
        fi
    done <"$tmp/changed"
    echo "$checked changed; warnings: $new new and not formatted, $old not formatted before either"
    [ $bad = 0 ] || { echo "Fix with: check.sh fix"; fail format; }
fi

# --- license headers
section "License headers"
list=.github/original-files.txt
if [ -f Tools/CheckLicenseHeaders.swift ]; then
    swift Tools/CheckLicenseHeaders.swift || fail headers
else
    missing=() bad=0
    while IFS= read -r f; do
        case $(head -c 1600 "$f") in *"SPDX-License-Identifier: Apache-2.0"* | *"Licensed under the Apache License"*) continue ;; esac
        ! grep -qxF "$f" "$list" 2>/dev/null || continue
        missing+=("$f")
    done < <(git ls-files -- 'Sources/*.swift' 'Sources/*.kt' 'Android/*.kt' 'Android/*.java' 'android/*.kt' 'android/*.java')
    # Enforced where the repo says it keeps headers: it has the list, or switches the CI job on.
    if [ -f $list ] || grep -qE '^ *headers: true' .github/workflows/checks.yml 2>/dev/null; then
        for f in ${missing[@]+"${missing[@]}"}; do echo "error: no license header: $f (a translated file needs its header; our own goes in $list)"; bad=1; done
        while IFS= read -r f; do
            case $f in "" | "#"*) ;; *) [ -f "$f" ] || { echo "error: $list names a file that is not there: $f"; bad=1; } ;; esac
        done < <(cat $list 2>/dev/null)
        if [ $bad = 0 ]; then echo "ok"; else fail headers; fi
    else
        echo "warnings: ${#missing[@]} source files without a header (this repo does not require them)"
        [ $show_all = 0 ] || for f in ${missing[@]+"${missing[@]}"}; do echo "  $f"; done
    fi
fi

# --- no secrets, no agents' working files
section "Secrets and agent files"
bad=0
if git grep -nIE -e '-----BEGIN [A-Z ]*PRIVATE KEY-----|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{50}|sk-ant-[A-Za-z0-9_-]{20}|xox[baprs]-[0-9A-Za-z-]{20}|AIza[0-9A-Za-z_-]{35}' >"$tmp/secrets"; then
    # Where, not what: the log of a public repo must not repeat it.
    cut -d: -f1,2 "$tmp/secrets" | sed 's/^/error: looks like a secret: /'; bad=1
fi
if git ls-files | grep -E '(^|/)(\.env|\.env\.local|\.netrc|id_(rsa|ed25519|ecdsa)|[^/]*\.(p12|pfx|jks|keystore|mobileprovision|p8|pem))$' >"$tmp/keys"; then
    sed 's/^/error: a key or credential file: /' "$tmp/keys"; bad=1
fi
if git ls-files | grep -E '(^|/)((CLAUDE|AGENTS|PLAN|HANDOFF|TODO|NOTES)[^/]*\.md$|\.claude/)' | grep -vxF "$skill" >"$tmp/agents"; then
    sed "s/^/error: an agent's or planning file: /" "$tmp/agents"; bad=1
fi
if [ $bad = 0 ]; then echo "ok"; else fail secrets; fi

section "Result"
if [ -n "$failed" ]; then echo "failed:$failed"; exit 1; fi
echo "passed"
