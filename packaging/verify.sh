#!/bin/bash
# Whether a folder can go out as a release: everything of ours is signed with the key that the machines have
# (packaging/aevum-keyring), and our list is about the very files beside it.
#   packaging/verify.sh <folder>
# AEVUM_PUBLIC_KEY: another key, only for tests.
set -euo pipefail
shopt -s nullglob
key="${AEVUM_PUBLIC_KEY:-$(cd "$(dirname "$0")" && pwd)/aevum-keyring/aevum.gpg}"
cd "$1"
for list in core extra multilib; do [ -s "$list.db" ] || { echo "Missing: $list.db" >&2; exit 1; }; done
packages=(*.pkg.tar.zst)
[ "${#packages[@]}" -gt 0 ] || { echo "No packages." >&2; exit 1; }
for file in "${packages[@]}" aevum.db aevum.files; do
    gpgv --quiet --keyring "$(realpath "$key")" "$file.sig" "$file" 2>/dev/null || { echo "Not signed with the key of Aevum: $file" >&2; exit 1; }
done
listed() { bsdtar -xOf aevum.db '*/desc' | awk '$0 == "%FILENAME%" { getline; file = $0 } $0 == "%SHA256SUM%" { getline; print $0 "  " file }'; }
[ "$(listed | sort)" = "$(sha256sum "${packages[@]}" | sort)" ] || { echo "The list is about other files." >&2; exit 1; }
echo "Checked: ${#packages[@]} packages"
