#!/usr/bin/env sh
set -e
MIRROR=https://github.com/grafana/loki/releases/download

DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT

dl()
{
    ver=$1
    lchecksums=$2
    app=$3
    os=$4
    arch=$5
    suffix=${6-}
    platform="${os}-${arch}"
    file="${app}-${platform}${suffix}.zip"
    url="$MIRROR/v${ver}/$file"

    sum=$(awk -v f="$file" '$2 == f {print $1}' "$lchecksums")
    if ! printf '%s' "$sum" | grep -Eq '^[0-9a-f]{64}$'; then
        echo "ERROR: no valid sha256 for $file in SHA256SUMS of v$ver" >&2
        exit 1
    fi
    printf "      # %s\n" "$url"
    printf "      %s: sha256:%s\n" "$platform" "$sum"
}

dl_app() {
    ver=$1
    lchecksums=$2
    app=$3
    printf "    %s:\n" "$app"
    dl "$ver" "$lchecksums" "$app" linux amd64
    dl "$ver" "$lchecksums" "$app" linux arm
    dl "$ver" "$lchecksums" "$app" linux arm64
    dl "$ver" "$lchecksums" "$app" darwin amd64
    dl "$ver" "$lchecksums" "$app" darwin arm64
    dl "$ver" "$lchecksums" "$app" windows amd64 .exe
}

dl_ver () {
    ver=$1
    lchecksums="$DIR/loki-checksums-${ver}.txt"
    # https://github.com/grafana/loki/releases/download/v2.6.1/SHA256SUMS
    rchecksums="$MIRROR/v${ver}/SHA256SUMS"
    if ! curl -fsSL --proto '=https' --tlsv1.2 -o "$lchecksums" "$rchecksums"; then
        echo "ERROR: failed to download $rchecksums" >&2
        exit 1
    fi

    printf "  '%s':\n" "$ver"
    dl_app "$ver" "$lchecksums" loki
    dl_app "$ver" "$lchecksums" loki-canary
    # upstream stopped publishing promtail binaries during the 3.6 line
    if awk '{print $2}' "$lchecksums" | grep -q '^promtail-'; then
        dl_app "$ver" "$lchecksums" promtail
    else
        echo "NOTE: v$ver publishes no promtail binaries, skipping promtail" >&2
    fi
    dl_app "$ver" "$lchecksums" logcli
}

for v in "${@:-3.7.11}"; do
    dl_ver "$v"
done
