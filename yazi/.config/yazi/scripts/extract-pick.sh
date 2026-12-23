#!/bin/bash
# Pick files or folders inside an archive with fzf and extract only those,
# next to the archive. Never overwrites: "a.txt" becomes "a_1.txt" if taken.
# Usage: extract-pick.sh ARCHIVE

export LC_ALL=en_US.UTF-8
archive=$1

fail() {
	printf '%s\n' "$1" "Press Enter to return"
	read -r _
	exit 1
}

[ -f "$archive" ] || fail "Not a file: $archive"
case $archive in /*) ;; *) archive=$PWD/$archive ;; esac
dest=$(dirname "$archive")

# 7-Zip sees only the .tar inside a .tar.gz, so tarballs go through bsdtar
shopt -s nocasematch
case $archive in
*.tar | *.tar.* | *.tgz | *.tbz | *.tbz2 | *.txz | *.tzst) tar=1 ;;
*) tar= ;;
esac
shopt -u nocasematch

tmp=$(mktemp -d "$dest/.extract-pick.XXXXXX") || fail "Cannot write to $dest"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM
mkdir "$tmp/out"

if [ -n "$tar" ]; then
	bsdtar -tf "$archive" >"$tmp/names" || fail "Cannot read this archive"
else
	7zz l -slt -ba -sccUTF-8 -- "$archive" >"$tmp/raw" || fail "Cannot read this archive"
	awk 'function out() {if (p != "") print p (dir ? "/" : ""); p = ""; dir = 0}
		/^Path = /{p = substr($0, 8)} /^Folder = \+/ || /^Attributes = D/{dir = 1} /^$/{out()}
		END{out()}' "$tmp/raw" >"$tmp/names"
fi

# Add folders the archive does not list itself; drop macOS clutter and ".." paths
sed 's|^\./||' "$tmp/names" | awk '
	$0 == "" || /^__MACOSX\// || /(^|\/)\.DS_Store$/ || /(^|\/)\.\.(\/|$)/ {next}
	{print; n = split($0, a, "/"); d = ""; for (i = 1; i < n; i++) {d = d a[i] "/"; print d}}
' | LC_ALL=C sort -u >"$tmp/list"
[ -s "$tmp/list" ] || fail "Nothing to extract in this archive"

fzf --multi --reverse --prompt='Extract> ' --bind 'space:toggle+down,ctrl-a:toggle-all' \
	--header='Space: mark   Ctrl-a: mark all   Enter: extract   Esc: cancel' \
	<"$tmp/list" >"$tmp/picked" || exit 0

if [ -n "$tar" ]; then
	# Unpack everything into the temporary folder: bsdtar cannot reliably pick
	# non-ASCII names, and has to read the whole file anyway
	bsdtar -xf "$archive" -C "$tmp/out" || fail "Extraction failed"
else
	sed 's|/$||' "$tmp/picked" >"$tmp/args"
	7zz x -y -bso0 -bsp0 -spd -scsUTF-8 -o"$tmp/out" -i@"$tmp/args" -- "$archive" || fail "Extraction failed"
fi

last=
while IFS= read -r item; do
	src=$tmp/out/${item%/}
	# already moved together with a picked parent folder
	[ -e "$src" ] || [ -L "$src" ] || continue
	name=$(basename "$src")
	stem=$name ext=
	if [ ! -d "$src" ]; then
		case $name in ?*.*) stem=${name%.*} ext=.${name##*.} ;; esac
	fi
	target=$dest/$name n=0
	while [ -e "$target" ] || [ -L "$target" ]; do
		n=$((n + 1))
		target=$dest/${stem}_$n$ext
	done
	mv "$src" "$target" || fail "Could not move $name"
	last=$target
done <"$tmp/picked"

[ -n "$last" ] || fail "Nothing was extracted"
# Put yazi's cursor on the last extracted item
[ -z "$YAZI_ID" ] || ya emit reveal "$last"
