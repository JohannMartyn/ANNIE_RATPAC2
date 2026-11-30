#!/bin/bash
# Write per-PMT efficiency_corr values into a PMTINFO .ratdb table.
# Values are matched by channel_number; PMTs not in the QE list get 0.
# The efficiency_corr line is (re)written right after each channel_number line.
#
# QE file: C arrays as in preliminary_PMTQE.txt,
#     int iPMTID[N] = {332, 334, ...};
#     double fPMTQE[N] = {0.64407, 0.42091, ...};
#
# usage: set_pmt_efficiency.sh <QE file> <PMTINFO.ratdb> [output.ratdb]
#        (writes the input table in place if no output is given)

export LC_ALL=C    # so printf uses "." as the decimal point

qe_file=$1
src=$2
dst=${3:-$2}

# the values of C array $1 in the QE file, separated by spaces
c_array() { tr '\n' ' ' < "$qe_file" | grep -o "$1[^{]*{[^}]*" | head -1 | cut -d'{' -f2 | tr ',' ' '; }

ids=($(c_array iPMTID))
vals=($(c_array fPMTQE))
declare -A qe
for i in "${!ids[@]}"; do qe[${ids[i]}]=${vals[i]}; done

while IFS= read -r line || [[ -n $line ]]; do
    [[ $line == *efficiency_corr:* ]] && continue    # rewritten below
    echo "$line"
    if [[ $line == *channel_number:* ]]; then
        chans=${line#*\[}
        chans=${chans%%\]*}
        printf 'efficiency_corr: ['
        for c in ${chans//,/ }; do printf '%.5f, ' "${qe[$c]:-0}"; done
        echo '],'
    fi
done < "$src" > "$dst.tmp" && mv "$dst.tmp" "$dst"