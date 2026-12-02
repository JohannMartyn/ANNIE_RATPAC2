#!/bin/bash
#
# RATPAC_grid_job_AmBe_scan.sh <5 reflectivities> <Z diff in mm> <sim number>
# RATPAC_grid_job_AmBe_scan.sh <5 reflectivities> <port> <Z in mm> <Z diff in mm> <events> [sim number]
#   <5 reflectivities> = tyvek_wrapper_ANNIE polyethylene_white pvc_white polyethylene_black pvc_black
#
# Grid job for the AmBe source scan with ANNIE ratpac-two
# Submit it with submit_grid_job_AmBe_scan.sh. The job writes the reflectivities into
# ratdb/ANNIE/OPTICS_ANNIE.ratdb and passes the other arguments on to
#   7 arguments:        utilities/ambe/run_preset_ambe_positions.sh <ZDiff> <sim number>
#                       (all preset positions)
#   9 or 10:            utilities/ambe/simulate_ambe_events.sh <port> <Z> <ZDiff> <events> [sim number]
#                       (one position)
#
# Needs both tarballs passed with -f:
#   ratpac2_v4.4.0.tar     the container, a tarred apptainer sandbox directory
#                          (gzipped as ratpac2_v4.4.0.tar.gz works too)
#   ANNIE_RATPAC2.tar.gz   the ANNIE_RATPAC2 repository
#
# Everything the job prints (container, build, simulation, errors) goes to
# <job id>.log in the output directory.

CONTAINER=ratpac2_v4.4.0           # container tarball: $CONTAINER.tar.gz or $CONTAINER.tar
IMAGE=ratpac2_v4.4.0               # the directory the container tarball unpacks to
REPO_TAR=ANNIE_RATPAC2.tar.gz
REPO=ANNIE_RATPAC2                 # the directory REPO_TAR unpacks to
SIMSCRIPT=utilities/ambe/simulate_ambe_events.sh             # inside REPO: one position
CAMPAIGNSCRIPT=utilities/ambe/run_preset_ambe_positions.sh   # inside REPO: all preset positions

# The job already runs inside a container that has no singularity/apptainer
# command. OSG's unprivileged apptainer on CVMFS can start a container from inside one.
APPTAINER=/cvmfs/oasis.opensciencegrid.org/mis/apptainer/bin/apptainer

# Helper: convert float reflectivity (e.g. 0.90, 0.07) to 3-digit integer (090, 007)
fmt_refl() {
    awk -v v="$1" 'BEGIN { printf "%03d", int(v * 100 + 0.5) }'
}

if [[ -z "${CONDOR_DIR_INPUT:-}" || -z "${CONDOR_DIR_OUTPUT:-}" ]]; then
    echo "ERROR: this is the grid job; submit it with submit_grid_job_AmBe_scan.sh (CONDOR_DIR_INPUT/OUTPUT are not set)"
    exit 1
fi

TOPDIR=$PWD                        # the job's scratch directory (/srv on the grid)
LOG="${CONDOR_DIR_OUTPUT}/${JOBSUBJOBID}.log"
echo "Writing the job log to $LOG"
exec >> "$LOG" 2>&1                # from here on, all output and errors go to the log

fail() { echo "ERROR: $*"; exit 1; }

# The first five arguments are the reflectivities for set_material_optics.sh.
# After them, the number of arguments decides what runs and which arguments
# the script in the container gets (ARGS). There are no defaults, so a missing
# argument cannot quietly turn into a different simulation.
TYVEK_WRAPPER_ANNIE=$1
POLYETHYLENE_WHITE=$2
PVC_WHITE=$3
POLYETHYLENE_BLACK=$4
PVC_BLACK=$5
case $# in
    7)    AMBE_DIFF_POSITIONS=$6
          SIM_NUM=$7
          SCRIPT=$CAMPAIGNSCRIPT
          ARGS=("$AMBE_DIFF_POSITIONS" "$SIM_NUM") ;;
    9|10) PORT=$6
          ZPOS=$7
          AMBE_DIFF_POSITIONS=$8
          EVENTS=$9
          SIM_NUM=${10}          # optional; needs the braces, $10 would be $1 followed by 0
          SCRIPT=$SIMSCRIPT
          ARGS=("$PORT" "$ZPOS" "$AMBE_DIFF_POSITIONS" "$EVENTS" ${SIM_NUM:+"$SIM_NUM"}) ;;
    *)    fail "expected <5 reflectivities> <Z diff in mm> <sim number> or <5 reflectivities> <port> <Z in mm> <Z diff in mm> <events> [sim number], got $# arguments: $*" ;;
esac

STARTTIME=$(date +%s)
echo "Job ${JOBSUBJOBID} (process ${PROCESS}) on $(hostname -f): $(uname -a)"
echo "input dir: ${CONDOR_DIR_INPUT}  output dir: ${CONDOR_DIR_OUTPUT}  scratch: ${TOPDIR}"
echo "running ${SCRIPT} ${ARGS[*]}"
echo "reflectivities: tyvek_wrapper_ANNIE ${TYVEK_WRAPPER_ANNIE}, polyethylene_white ${POLYETHYLENE_WHITE}," \
     "pvc_white ${PVC_WHITE}, polyethylene_black ${POLYETHYLENE_BLACK}, pvc_black ${PVC_BLACK}"

[[ -x "$APPTAINER" ]] || fail "no apptainer at $APPTAINER (is CVMFS available on this node?)"
"$APPTAINER" --version
echo "max user namespaces: $(cat /proc/sys/user/max_user_namespaces 2>/dev/null)"

echo "=== Unpacking"
# A new directory of its own, so the cleanup at the end can only remove what
# this job unpacked.
WORKDIR=$(mktemp -d "${TOPDIR}/ratpac_job.XXXXXX") || fail "cannot create a work directory in ${TOPDIR}"
cd "$WORKDIR" || fail "cannot enter ${WORKDIR}"
CONTAINER_TAR=${CONTAINER}.tar.gz
[[ -f "${CONDOR_DIR_INPUT}/${CONTAINER_TAR}" ]] || CONTAINER_TAR=${CONTAINER}.tar
# Unpack straight from the input directory (no extra copy), then free that space.
# tar recognises a gzipped file by itself.
tar -xf "${CONDOR_DIR_INPUT}/${CONTAINER_TAR}" || echo "WARNING: tar exit code $? for ${CONTAINER_TAR}"
rm -f "${CONDOR_DIR_INPUT}/${CONTAINER_TAR}"
tar -xzf "${CONDOR_DIR_INPUT}/${REPO_TAR}" || fail "cannot unpack ${REPO_TAR}"
ls -la
df -h .
[[ -d "$IMAGE" ]] || fail "${CONTAINER_TAR} did not unpack to a directory '${IMAGE}' (see the listing above); set IMAGE to the directory it contains."
cd "$REPO" || fail "${REPO_TAR} did not unpack to a directory '${REPO}'"
[[ -f "$SCRIPT" ]] || fail "${REPO_TAR} has no ${SCRIPT}; remake the tarball from the current repository"

# simulate_ambe_events.sh runs make, so the job builds ANNIE_RATPAC2 itself.
# Start that build from scratch:
#  - a build/ directory configured at another path makes cmake stop, and the
#    shipped install/bin/annie.sh holds that path (ANNIEDATA = where annie
#    looks for its ratdb files);
#  - the Makefile's first step puts a git hook into .git/hooks, which must exist.
mkdir -p .git/hooks
rm -rf build install

# Bind paths a site sets for the outer container may not exist in here.
unset APPTAINER_BINDPATH APPTAINER_BIND SINGULARITY_BINDPATH SINGULARITY_BIND

# We are in ANNIE_RATPAC2 (cd "$REPO" above): the scripts are in utilities/ratdb/,
# the tables they change in ratdb/ANNIE/.
# First we set the QE correction of all PMTs to a sufficiently high value.
# set_pmt_efficiency.sh would set every PMT to 0 without its QE file, so check for it.
echo "=== Set PMT QE corrections to 1.5 for the later analysis"
QE_FILE=utilities/ratdb/PMTQE_1.5.txt
[[ -f "$QE_FILE" ]] || fail "${REPO_TAR} has no ${QE_FILE}; remake the tarball from the current repository"
bash utilities/ratdb/set_pmt_efficiency.sh "$QE_FILE" ratdb/ANNIE/PMTINFO_scan.ratdb \
    || fail "set_pmt_efficiency.sh failed (see above)"

cat ratdb/ANNIE/PMTINFO_scan.ratdb


# Second we set the 5 optical reflectivity parameters in ratdb/ANNIE/OPTICS_ANNIE.ratdb
# (set_material_optics.sh finds that file relative to its own directory)
echo "=== Set material reflectivities"
bash utilities/ratdb/set_material_optics.sh \
    "${TYVEK_WRAPPER_ANNIE}" \
    "${POLYETHYLENE_WHITE}" \
    "${PVC_WHITE}" \
    "${POLYETHYLENE_BLACK}" \
    "${PVC_BLACK}" \
    || fail "set_material_optics.sh failed (see above)"
cat ratdb/ANNIE/OPTICS_ANNIE.ratdb

# Third we change the naming scheme of the output files to incldue the meta data
echo "=== Set naming scheme for the output root file"
OUTSUFFIX="wTyvek$(fmt_refl "${TYVEK_WRAPPER_ANNIE}")_wPE$(fmt_refl "${POLYETHYLENE_WHITE}")_wPVC$(fmt_refl "${PVC_WHITE}")_bPE$(fmt_refl "${POLYETHYLENE_BLACK}")_bPVC$(fmt_refl "${PVC_BLACK}")"
OUTPREFIX="ANNIE_AmBeSourceV2_QEx1p5"
echo "  OUTPREFIX = ${OUTPREFIX}"
echo "  OUTSUFFIX = ${OUTSUFFIX}"

# Update outprefix and outsuffix in simulate_ambe_events.sh using awk
awk -v prefix="${OUTPREFIX}" -v suffix="${OUTSUFFIX}" '
  /^outprefix=/ { print "outprefix=\"" prefix "\""; next }
  /^outsuffix=/ { print "outsuffix=\"" suffix "\""; next }
  { print }
' "${SIMSCRIPT}" > "${SIMSCRIPT}.tmp" && mv "${SIMSCRIPT}.tmp" "${SIMSCRIPT}"
chmod +x "${SIMSCRIPT}"

cat ${SIMSCRIPT}


echo "=== Container: build and simulate"

# 'run' starts the image's entrypoint, which sets up ROOT, Geant4 and ratpac.
# MAKEFLAGS=SHELL=/bin/bash: with the container's /bin/sh (dash), a Makefile line
# ending in '&>/dev/null' runs in the background, so make returns before install/
# is complete. The script gets the arguments in ARGS (set above).
"$APPTAINER" run --cleanenv --env MAKEFLAGS=SHELL=/bin/bash \
    --bind "$TOPDIR" --pwd "$PWD" "${WORKDIR}/${IMAGE}" \
    bash "$SCRIPT" "${ARGS[@]}"
rc=$?
echo "=== Container exit code: $rc"

echo "=== Copying outputs"
shopt -s nullglob
outputs=(install/bin/*.root)
if (( ${#outputs[@]} > 0 )); then
    cp -v "${outputs[@]}" "${CONDOR_DIR_OUTPUT}/" || rc=1
else
    echo "No .root files in install/bin"
    (( rc == 0 )) && rc=1
fi

# Clean up. Some directories of the unpacked container may be read-only.
cd "$TOPDIR" && chmod -R u+w "$WORKDIR" 2>/dev/null

echo "=== Total size: "
du -sh

rm -rf "${WORKDIR:?}"

echo "Took $(( $(date +%s) - STARTTIME )) seconds"
exit "$rc"