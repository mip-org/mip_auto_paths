#!/usr/bin/env bash
# Fetch every sample in manifest.json into cache/<name>@<release>/repo.
#
# git: shallow clone at the pinned branch/tag (default branch when unset),
#      recursing submodules (an automated default, no recipe knowledge needed).
# zip: download and extract as-is (mirrors prepare.py).
# tarball: download and extract, stripping the single top-level wrapper dir
#      when there is one (mirrors prepare.py).
#
# The package root used by the harness is repo/<subdirectory> when the recipe
# sets one. remove_dirs/remove_files are deliberately NOT applied.
#
# A cache entry is complete when cache/<id>/.fetched exists. Failures are
# recorded in cache/<id>/.fetch_error and retried on the next run.
set -u
cd "$(dirname "$0")/.."
MANIFEST=manifest.json

# Normalize an extracted tree in place:
#  - descend into a lone top-level dir (GitHub/FEX zip wrappers)
#  - a .mltbx payload ([Content_Types].xml + fsroot/) -> use fsroot/
#  - a lone archive file (old FEX zips wrapping a tar.Z etc.) -> extract it
normalize_repo() {
    repo="$1"
    find "$repo" -type d -name __MACOSX -prune -exec rm -rf {} + 2>/dev/null
    for _ in 1 2 3; do
        entries=("$repo"/*)
        if [ ${#entries[@]} -eq 1 ] && [ -d "${entries[0]}" ]; then
            inner="${entries[0]}"
            tmp="$repo.unwrap"
            mv "$inner" "$tmp" && rmdir "$repo" && mv "$tmp" "$repo"
            continue
        fi
        if [ -d "$repo/fsroot" ] && [ -e "$repo/[Content_Types].xml" ]; then
            tmp="$repo.unwrap"
            mv "$repo/fsroot" "$tmp" && rm -rf "$repo" && mv "$tmp" "$repo"
            continue
        fi
        if [ ${#entries[@]} -eq 1 ] && [ -f "${entries[0]}" ]; then
            case "${entries[0]}" in
                *.tar|*.tar.gz|*.tgz|*.tar.Z|*.tar.bz2|*.tar.xz)
                    arc="${entries[0]}"
                    tar -xf "$arc" -C "$repo" && rm -f "$arc"
                    continue
                    ;;
            esac
        fi
        break
    done
}

python3 - "$MANIFEST" <<'EOF' | while IFS=$'\t' read -r id type url branch; do
import json, sys
for s in json.load(open(sys.argv[1])):
    print(f"{s['id']}\t{s['source_type']}\t{s['url']}\t{s['branch'] or ''}")
EOF
    dir="cache/$id"
    if [ -f "$dir/.fetched" ]; then
        continue
    fi
    rm -rf "$dir"
    mkdir -p "$dir"
    echo "=== fetching $id ($type $url ${branch:-<default>})"
    ok=0
    case "$type" in
        git)
            args=(--depth 1 --recurse-submodules --shallow-submodules)
            [ -n "$branch" ] && args+=(--branch "$branch")
            git clone "${args[@]}" "$url" "$dir/repo" >"$dir/.fetch_log" 2>&1 && ok=1
            ;;
        zip)
            mkdir -p "$dir/repo"
            curl -fsSL "$url" -o "$dir/download.zip" >"$dir/.fetch_log" 2>&1 \
                && unzip -q "$dir/download.zip" -d "$dir/repo" >>"$dir/.fetch_log" 2>&1 \
                && rm -f "$dir/download.zip" && ok=1
            ;;
        fex)
            # Mirrors mip.install.from_url: ?download=true redirects to the
            # zip; a single top-level wrapper dir is unwrapped.
            case "$url" in
                *\?*) dl="$url&download=true" ;;
                *)    dl="$url?download=true" ;;
            esac
            mkdir -p "$dir/extract"
            if ! curl -fsSL "$dl" -o "$dir/download.zip" >"$dir/.fetch_log" 2>&1; then
                # Some Add-On-packaged entries 500 on ?download=true; their
                # zip lives at an internal UUID path named on the landing page.
                prefix=$(curl -fsSL "$url" 2>>"$dir/.fetch_log" \
                    | grep -oE 'mlc-downloads/downloads/[a-f0-9-]+/[a-f0-9-]+' \
                    | head -1)
                if [ -n "$prefix" ]; then
                    echo "falling back to $prefix/packages/zip" >>"$dir/.fetch_log"
                    curl -fsSL "https://www.mathworks.com/matlabcentral/$prefix/packages/zip" \
                        -o "$dir/download.zip" >>"$dir/.fetch_log" 2>&1
                fi
            fi
            [ -f "$dir/download.zip" ] \
                && unzip -q "$dir/download.zip" -d "$dir/extract" >>"$dir/.fetch_log" 2>&1 \
                && rm -f "$dir/download.zip" && ok=1
            if [ "$ok" = 1 ]; then
                mv "$dir/extract" "$dir/repo"
                normalize_repo "$dir/repo"
            fi
            ;;
        tarball)
            mkdir -p "$dir/extract"
            curl -fsSL "$url" -o "$dir/download.tar" >"$dir/.fetch_log" 2>&1 \
                && tar -xf "$dir/download.tar" -C "$dir/extract" >>"$dir/.fetch_log" 2>&1 \
                && rm -f "$dir/download.tar" && ok=1
            if [ "$ok" = 1 ]; then
                mv "$dir/extract" "$dir/repo"
                normalize_repo "$dir/repo"
            fi
            ;;
        *)
            echo "unknown source type: $type" >"$dir/.fetch_log"
            ;;
    esac
    if [ "$ok" = 1 ]; then
        touch "$dir/.fetched"
    else
        mv "$dir/.fetch_log" "$dir/.fetch_error" 2>/dev/null
        echo "!!! FAILED: $id (see $dir/.fetch_error)"
    fi
done

echo "--- fetch summary"
ok=$(ls cache/*/.fetched 2>/dev/null | wc -l)
bad=$(ls cache/*/.fetch_error 2>/dev/null | wc -l)
echo "fetched: $ok, failed: $bad"
