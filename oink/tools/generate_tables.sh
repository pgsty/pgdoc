#!/usr/bin/env bash
# Regenerate the six build-time SGML tables the docs need, then produce the
# Chinese variants through the localizer and checksum map from the same edition.
#
# Inputs are fetched once into tools/pgsrc/ from the official postgres git
# (REL_18_6).  Outputs land in tools/generated/ (English) and
# tools/generated-zh/ (Chinese).  Nothing touches the frozen en/ zh/ trees.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
DOC="$REPO/en/18.6"
PGSRC="$HERE/pgsrc"
REV=$(cat "$HERE/pg18.6.rev")
WORK=$(mktemp -d "${TMPDIR:-/tmp}/pgdoc-18.6-tables.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
GEN="$WORK/generated"
GENZH="$WORK/generated-zh"
mkdir -p "$GEN" "$GENZH"

# inputs are fetched from the official postgres git on first use
if [ ! -s "$PGSRC/errcodes.txt" ] || [ ! -s "$PGSRC/kwlist.h" ] \
   || [ ! -s "$PGSRC/wait_event_names.txt" ] \
   || [ ! -s "$PGSRC/generate-wait_event_types.pl" ] \
   || [ ! -s "$PGSRC/sql_feature_packages.txt" ] \
   || [ ! -s "$PGSRC/sql_features.txt" ]; then
  python3 "$HERE/fetch_pgsrc.py"
fi

# generate-keywords-table.pl reads $srcdir/../../../src/include/parser/kwlist.h
PGTREE="$WORK/pgtree"
mkdir -p "$PGTREE/doc/src/sgml" "$PGTREE/src/include/parser"
ln -s "$DOC/keywords" "$PGTREE/doc/src/sgml/keywords"
cp "$PGSRC/kwlist.h" "$PGTREE/src/include/parser/kwlist.h"

echo "[1/6] errcodes-table.sgml"
perl "$DOC/generate-errcodes-table.pl" "$PGSRC/errcodes.txt" \
    > "$GEN/errcodes-table.sgml"

echo "[2/6] keywords-table.sgml"
perl "$DOC/generate-keywords-table.pl" "$PGTREE/doc/src/sgml" \
    > "$GEN/keywords-table.sgml"

echo "[3/6] wait_event_types.sgml"
(cd "$GEN" && perl "$PGSRC/generate-wait_event_types.pl" --docs \
    --outdir . "$PGSRC/wait_event_names.txt")

echo "[4/6] features tables"
perl "$DOC/mk_feature_tables.pl" YES \
    "$PGSRC/sql_feature_packages.txt" "$PGSRC/sql_features.txt" \
    > "$GEN/features-supported.sgml"
perl "$DOC/mk_feature_tables.pl" NO \
    "$PGSRC/sql_feature_packages.txt" "$PGSRC/sql_features.txt" \
    > "$GEN/features-unsupported.sgml"

echo "[5/6] targets-meson.sgml"
perl "$DOC/generate-targets-meson.pl" "$DOC/targets-meson.txt" \
    "$DOC/generate-targets-meson.pl" > "$GEN/targets-meson.sgml"

echo "[6/6] Chinese localization (hash-pinned)"
for input in localize-generated.py generated-translations.json; do
    git -C "$REPO" cat-file blob "$REV:zh/18/$input" > "$WORK/$input"
done
cp "$GEN"/*.sgml "$GENZH/"
python3 "$WORK/localize-generated.py" "$GENZH"

# Publish only after all four input and output checksum pairs pass.
for group in generated generated-zh; do
    mkdir -p "$HERE/$group"
    for f in "$WORK/$group"/*.sgml; do
        dest="$HERE/$group/${f##*/}"
        if ! cmp -s "$f" "$dest"; then
            tmp=$(mktemp "$HERE/$group/.table.XXXXXX")
            cp -p "$f" "$tmp"
            mv -f "$tmp" "$dest"
        fi
    done
done

wc -l "$GEN"/*.sgml
echo "done."
