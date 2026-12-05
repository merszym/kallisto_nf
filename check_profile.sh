#!/usr/bin/env bash
# Check consistency between labels.tsv and genomes.fasta of a profile.
#
# Usage: ./check_profile.sh <profile>     e.g. ./check_profile.sh Equidae
#        ./check_profile.sh <path/to/profile_dir>
#
# Exit code 1 if a label has no genome or names are duplicated, 0 otherwise.
# Unlabelled genomes (numts, outgroups) are reported but not treated as errors.

set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <profile name | profile directory>" >&2
    exit 2
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dir="$1"
[[ -d "$dir" ]] || dir="$root/assets/$1"
labels="$dir/labels.tsv"
fasta="$dir/genomes.fasta"

for f in "$labels" "$fasta"; do
    [[ -f "$f" ]] || { echo "ERROR: missing $f" >&2; exit 2; }
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

status=0

# --- labels: header & Name column -------------------------------------------
header="$(head -n1 "$labels" | tr -d '\r')"
name_col="$(awk -F'\t' '{for(i=1;i<=NF;i++) if($i=="Name"){print i; exit}}' <<<"$header")"
if [[ -z "$name_col" ]]; then
    echo "ERROR: no 'Name' column in header of $labels" >&2
    exit 2
fi

awk -F'\t' -v c="$name_col" 'NR>1 && NF {n=$c; gsub(/\r|^[ \t]+|[ \t]+$/,"",n); print n}' \
    "$labels" | sort > "$tmp/labels"
grep '^>' "$fasta" | sed 's/^>//; s/[[:space:]].*//' | tr -d '\r' | sort > "$tmp/fasta"

sort -u "$tmp/labels" > "$tmp/labels.u"
sort -u "$tmp/fasta"  > "$tmp/fasta.u"

echo "Profile:  $(basename "$dir")"
echo "Labels:   $(wc -l < "$tmp/labels") rows   ($labels)"
echo "Genomes:  $(wc -l < "$tmp/fasta") sequences ($fasta)"
echo

report() {  # title, file
    local n; n=$(wc -l < "$2")
    if (( n > 0 )); then
        echo "$1 ($n):"
        sed 's/^/  /' "$2"
        echo
    fi
}

# --- checks -----------------------------------------------------------------
grep -c $'\r' "$labels" >/dev/null && echo "WARNING: labels.tsv contains Windows line endings (\\r)" && echo

uniq -d "$tmp/labels" > "$tmp/dup_labels"
uniq -d "$tmp/fasta"  > "$tmp/dup_fasta"
grep -c '^$' "$tmp/labels" >/dev/null && echo "ERROR: labels.tsv has rows with an empty Name" && echo && status=1
comm -23 "$tmp/labels.u" "$tmp/fasta.u" | grep -v '^$' > "$tmp/missing_genome" || true
comm -13 "$tmp/labels.u" "$tmp/fasta.u" > "$tmp/unlabelled"

[[ -s "$tmp/dup_labels" ]]     && status=1 && report "ERROR: duplicate Names in labels.tsv" "$tmp/dup_labels"
[[ -s "$tmp/dup_fasta" ]]      && status=1 && report "ERROR: duplicate sequence IDs in genomes.fasta" "$tmp/dup_fasta"
[[ -s "$tmp/missing_genome" ]] && status=1 && report "ERROR: labels without a genome" "$tmp/missing_genome"

# unlabelled genomes: split numts (summarised) from the rest (listed with FASTA header)
grep -i 'numt' "$tmp/unlabelled" > "$tmp/numts" || true
grep -vi 'numt' "$tmp/unlabelled" > "$tmp/other" || true
if [[ -s "$tmp/numts" ]]; then
    echo "INFO: $(wc -l < "$tmp/numts") unlabelled numt sequences in genomes.fasta (not listed)"
    echo
fi
if [[ -s "$tmp/other" ]]; then
    grep '^>' "$fasta" | sed 's/^>//' | awk 'NR==FNR{want[$1]; next} ($1 in want)' "$tmp/other" - \
        > "$tmp/other_headers"
    report "WARNING: genomes without a label (outgroups?)" "$tmp/other_headers"
fi

# --- DataSource column ------------------------------------------------------
ds_col="$(awk -F'\t' '{for(i=1;i<=NF;i++) if($i=="DataSource"){print i; exit}}' <<<"$header")"
if [[ -z "$ds_col" ]]; then
    echo "WARNING: no 'DataSource' column in labels.tsv"
    echo
else
    awk -F'\t' -v c="$ds_col" -v n="$name_col" 'NR>1 && NF {v=$c; gsub(/\r|^ +| +$/,"",v); if(v=="") print $n}' \
        "$labels" > "$tmp/empty_ds"
    report "WARNING: rows with empty DataSource" "$tmp/empty_ds"
    echo "DataSource counts:"
    awk -F'\t' -v c="$ds_col" 'NR>1 && NF {v=$c; gsub(/\r|^ +| +$/,"",v); print (v==""?"(empty)":v)}' \
        "$labels" | sort | uniq -c | sed 's/^/ /'
    echo
fi

if (( status == 0 )); then
    echo "OK: every label has exactly one genome."
else
    echo "FAILED: see errors above."
fi
exit $status
