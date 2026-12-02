#!/bin/bash
# Johann Martyn
#
# submit_grid_job_AmBe_scan.sh <5 reflectivities> <ZDiff in mm> <sim number>
#     all preset positions (utilities/ambe/run_preset_ambe_positions.sh)
# submit_grid_job_AmBe_scan.sh <5 reflectivities> <port> <Z in mm> <ZDiff in mm> <events> [sim number]
#     one position (utilities/ambe/simulate_ambe_events.sh)
# <5 reflectivities> = tyvek_wrapper_ANNIE polyethylene_white pvc_white polyethylene_black pvc_black
#
# e.g.  ./submit_grid_job_AmBe_scan.sh 0.95 0.9 0.8 0.1 0.05 -50 3            all preset positions with a MC data difference of ZDiff = -50 mm, sim 3
#       ./submit_grid_job_AmBe_scan.sh 0.95 0.9 0.8 0.1 0.05 1 0 -50 4000 3   port 1, Z = 0 mm, ZDiff = -50 mm, 4000 events, sim 3

export SCRIPT_PATH=/exp/annie/app/users/jomartyn/RATPAC2/ANNIE_RATPAC2/utilities/grid/ambe/scan_reflectivity_and_offset
export INPUT_PATH=/pnfs/annie/scratch/users/jomartyn/input
OUTPUT_FOLDER=/pnfs/annie/scratch/users/jomartyn/output

usage() {
    echo "Usage: $0 <5 reflectivities> <ZDiff in mm> <sim number>                       all preset positions"
    echo "       $0 <5 reflectivities> <port 1-5> <Z in mm: -1000|-500|0|500|1000> <ZDiff in mm> <events> [sim number]"
    echo "       <5 reflectivities> = tyvek_wrapper_ANNIE polyethylene_white pvc_white polyethylene_black pvc_black, numbers >= 0"
    exit 1
}

# Same rules as set_material_optics.sh (the 5 reflectivities) and
# simulate_ambe_events.sh, so a typo doesn't cost a grid job.
# No defaults: the number of arguments decides what runs.
SIMNUM_RE='^[A-Za-z0-9._-]+$'
REFL_RE='^[0-9]+([.][0-9]+)?$'
for r in "${@:1:5}"; do [[ $r =~ $REFL_RE ]] || usage; done
case $# in
    7)  [[ $6 =~ ^-?[0-9]+$ && $7 =~ $SIMNUM_RE ]] || usage
        WHAT="all preset positions, ZDiff = $6 mm, sim $7"
        ;;
    9|10)
        [[ $6 =~ ^[1-5]$ && $7 =~ ^(-1000|-500|0|500|1000)$ && $8 =~ ^-?[0-9]+$ && $9 =~ ^[1-9][0-9]*$ ]] || usage
        [[ $# == 9 || ${10} =~ $SIMNUM_RE ]] || usage
        WHAT="port $6, Z = $7 mm, ZDiff = $8 mm, $9 events${10:+, sim ${10}}"
        ;;
    *)  usage ;;
esac

# Send the gzipped container tarball if there is one; the job script takes either.
CONTAINER_TAR=${INPUT_PATH}/ratpac2_v4.4.0.tar.gz
[[ -f "$CONTAINER_TAR" ]] || CONTAINER_TAR=${INPUT_PATH}/ratpac2_v4.4.0.tar
for f in "$CONTAINER_TAR" "${INPUT_PATH}/ANNIE_RATPAC2.tar.gz" "${SCRIPT_PATH}/RATPAC_grid_job_AmBe_scan.sh"; do
    [[ -f "$f" ]] || { echo "Error: $f not found"; exit 1; }
done

echo "Submitting ${WHAT}, reflectivities $1 $2 $3 $4 $5"
jobsub_submit -G annie --memory=4000MB --disk=10GB --expected-lifetime=3h \
        --resource-provides=usage_model=OFFSITE --site=Colorado,BNL,Caltech,Nebraska,SU-OG,Wisconsin,UCSD,MIT,Michigan,MWT2,UChicago,Hyak_CE \
        -f "$CONTAINER_TAR" \
        -f "${INPUT_PATH}/ANNIE_RATPAC2.tar.gz" \
        -d OUTPUT "$OUTPUT_FOLDER" \
        "file://${SCRIPT_PATH}/RATPAC_grid_job_AmBe_scan.sh" "$@"
