#!/bin/bash
#
# simulate_ambe_events.sh <port 1-5> <Z position in mm> <Z offset in mm> <number of events> [sim number]
#
# Runs one (port, Z) point of the AmBe source 2.0 scan:
#   1. writes a RAT macro for this point to macros/ambe_scan/ (named like the output
#      file). The macro loads the AmBe source 2.0 geometry, ratdb/ANNIE/ANNIE_AmBesource_v2.geo,
#      and moves it to this point with /rat/db/set, so the geometry file is never rewritten;
#   2. runs make to install code/ratdb changes;
#   3. runs annie on the macro from install/bin (the output file is written there).
# Every point has its own macro, so several points can run at the same time.
#
# The script lives in utilities/ambe/ and works on the repository it sits in, so
# it can be started from any directory. Set DRY_RUN=1 to only write the macro.

set -euo pipefail
export LC_ALL=C   # numbers must be written with '.' as decimal separator in any locale

usage() {
    echo "Usage: $0 <Port number 1-5> <Z position in mm: -1000,-500,0,500,1000> <Z offset in mm> <event number> [sim number]"
    echo "Example: $0 1 -1000 -50 164400"
    echo "         $0 1 -1000 -50 164400 3    (appends _3 to the output name)"
    exit 1
}

#  arguments
(( $# == 4 || $# == 5 )) || usage

PORT="$1"
Z="$2"
ZDiff="$3"
EventNum="$4"
SimNum="${5:-}"

[[ "$PORT"     =~ ^[1-5]$       ]] || { echo "Error: port must be 1, 2, 3, 4 or 5."; exit 1; }
[[ "$Z"        =~ ^-?[0-9]+$    ]] || { echo "Error: Z must be an integer (mm)."; exit 1; }
[[ "$ZDiff"    =~ ^-?[0-9]+$    ]] || { echo "Error: ZDiff must be an integer (mm)."; exit 1; }
[[ "$EventNum" =~ ^[1-9][0-9]*$ ]] || { echo "Error: event number must be a positive integer."; exit 1; }
[[ -z "$SimNum" || "$SimNum" =~ ^[A-Za-z0-9._-]+$ ]] ||
    { echo "Error: sim number may only contain letters, digits, '.', '_' and '-'."; exit 1; }

# force base 10 (bash would read e.g. 0500 as octal)
if [[ "$Z" == -* ]]; then Z=$(( -10#${Z#-} )); else Z=$(( 10#$Z )); fi

if (( Z < -1000 || Z > 1000 || (Z + 1000) % 500 != 0 )); then
    echo "Error: Z must be one of -1000, -500, 0, 500, 1000 (mm)."
    exit 1
fi

#  settings
# top of the repository: two levels above utilities/ambe/, where this script is.
# Work from there, as make and install/bin/ are relative to it.
topdir=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../.." && pwd)
cd "$topdir"
scandir="${topdir}/macros/ambe_scan"                      # one macro per scan point

# Port positions, index 0 = port 1 ... index 4 = port 5  (bash arrays start at 0)
PORTXPOS=(0 0 0 750 0)
PORTYPOS=(-750 750 1020 0 0)

# The AmBe pellet is placed at z = Z + SOURCE_Z_OFFSET in the detector frame. 7.7 mm is the
# offset the old (source 1.0) script used; re-derive it for 2.0 if it depended on where the
# deployment reference sits on the housing. Can be overridden from the environment.
#SOURCE_Z_OFFSET=-42.3

ZNames=("M1000" "M500" "P0" "P500" "P1000")

# derived
PORTBIN=$(( PORT - 1 ))
ZPosBin=$(( (Z + 1250) / 500 ))
ZName="${ZNames[ZPosBin]}"

outprefix="ANNIE_AmBeSourceV2_QEx1_v16eMinus5cm"
outsuffix="wTyvek090_wPE020_wPVC000_bPE007_bPVC007"
[ -n "$SimNum" ] && outsuffix="${outsuffix}_${SimNum}"

# RATDB distinguishes integer arrays from double arrays, so the coordinates
# must be written with a decimal point.
XPOS=$(awk -v v="${PORTXPOS[PORTBIN]}" 'BEGIN { printf "%.1f", v }')
YPOS=$(awk -v v="${PORTYPOS[PORTBIN]}" 'BEGIN { printf "%.1f", v }')
ZPOS=$(awk -v z="${Z}" -v o="$ZDiff" 'BEGIN { printf "%.1f", z + o }')

if (( ZDiff < 0 )); then
    ZDiffTag="yDiffM${ZDiff#-}"
else
    ZDiffTag="yDiffP${ZDiff#+}"
fi
name="${outprefix}_P${PORT}_y${ZName}mm_${ZDiffTag}mm_${outsuffix}"
macfile="${scandir}/${name}.mac"

# checks
[[ -f "${topdir}/Makefile" && -d "${topdir}/ratdb/ANNIE" ]] ||
    { echo "Error: ${topdir} is not the top of the repository (no Makefile or ratdb/ANNIE); keep this script in utilities/ambe/."; exit 1; }
[[ "$topdir" != *[[:space:]]* ]] ||
    { echo "Error: the repository path contains whitespace, which RAT macro commands cannot handle."; exit 1; }

mkdir -p "$scandir"

# mac file
cat > "$macfile" <<EOF
/tracking/verbose 0
/event/verbose 0

/tracking/storeTrajectory 0
#/tracking/discardParticleTrajectory opticalphoton

/process/had/particle_hp/use_photo_evaporation true
/process/had/particle_hp/do_not_adjust_final_state true

/rat/db/set DETECTOR experiment "ANNIE"
/rat/db/set DETECTOR geo_file "ANNIE/ANNIE.geo"
/rat/db/load ANNIE/ANNIE_AmBesource_v2.geo
# AmBe source 2.0 at port ${PORT}, Z = ${Z} mm: both top-level volumes have their origin at the
# AmBe pellet, so they get the same position = pellet position (no spaces inside [...]).
/rat/db/set GEO[AmBe_housing_body] position [${XPOS},${YPOS},${ZPOS}]

/annie/physics/annriGd true  
/annie/physics/annriGdCascade full

#/annie/physics/hpCaptureIsotopeFix true|false          # unchanged, default true
#/annie/physics/annriGd true|false                      # default true; false = previous behaviour (DICEBOX)
#/annie/physics/annriGdCascade full|discrete|continuum  # default full


/run/initialize
#/rat/physics/scintillation/meanPhotonsPerSecondary 1
/rat/proc splitevdaq
/rat/proclast outanniecluster
#/rat/proclast outntuple
/rat/procset file "${name}.ntuple.root"

#/generator/add combo spectrum:point
#/generator/vtx/set neutron ambe_neutron_spectrum
#/generator/pos/set ${XPOS} ${YPOS} ${ZPOS}

/generator/add combo spectrum:regexfill
/generator/vtx/set neutron AmBe_neutron_with_gamma
/generator/pos/set ^AmBeSource\$

/run/beamOn ${EventNum}
EOF

echo "Wrote $macfile"
echo "  port $PORT -> x=$XPOS y=$YPOS mm, Z=$Z mm ($ZName) -> AmBe pellet at z=$ZPOS mm, $EventNum events"
echo "  output: install/bin/${name}.ntuple.root"

if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "DRY_RUN=1: not building or running."
    exit 0
fi

# build & run
make

cd install/bin/
source annie.sh
./annie "$macfile"