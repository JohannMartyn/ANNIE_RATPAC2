#!/bin/bash
#
# RATPAC_grid_job_AmBe.sh <ZDiff> <sim number>
# RATPAC_grid_job_AmBe.sh <port> <Z in mm> <ZDiff> <events> [sim number]
#
# Grid job for the AmBe source scan with ANNIE ratpac-two
# (based on /annie/app/users/dingpf/GridSub_test.sh, Johann Martyn).
# Submit it with submit_grid_job_AmBe.sh, which passes the arguments on to
#   one argument:       utilities/ambe/run_preset_ambe_positions.sh <ZDiff> <sim number>
#                       (all preset positions)
#   three or four:      utilities/ambe/simulate_ambe_events.sh <port> <Z> <ZDiff> <events> [sim number]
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
# command. OSG's unprivileged apptainer on CVMFS can start a container from
# inside one.
APPTAINER=/cvmfs/oasis.opensciencegrid.org/mis/apptainer/bin/apptainer

if [[ -z "${CONDOR_DIR_INPUT:-}" || -z "${CONDOR_DIR_OUTPUT:-}" ]]; then
    echo "ERROR: this is the grid job; submit it with submit_grid_job.sh (CONDOR_DIR_INPUT/OUTPUT are not set)"
    exit 1
fi

TOPDIR=$PWD                        # the job's scratch directory (/srv on the grid)
LOG="${CONDOR_DIR_OUTPUT}/${JOBSUBJOBID}.log"
echo "Writing the job log to $LOG"
exec >> "$LOG" 2>&1                # from here on, all output and errors go to the log

fail() { echo "ERROR: $*"; exit 1; }

# The number of arguments decides what runs. There are no defaults, so a
# missing argument cannot quietly turn into a different simulation.
case $# in
    2)   SCRIPT=$CAMPAIGNSCRIPT; WHAT="all preset positions, ZDiff = $1 mm, sim $2" ;;
    4|5) SCRIPT=$SIMSCRIPT;      WHAT="port $1, Z = $2 mm, ZDiff = $3 mm, $4 events${5:+, sim $5}" ;;
    *)   fail "expected <Z diff in mm> <sim number> or <port> <Z in mm> <Z diff in mm> <events> [sim number], got $# arguments: $*" ;;
esac

STARTTIME=$(date +%s)
echo "Job ${JOBSUBJOBID} (process ${PROCESS}) on $(hostname -f): $(uname -a)"
echo "input dir: ${CONDOR_DIR_INPUT}  output dir: ${CONDOR_DIR_OUTPUT}  scratch: ${TOPDIR}"
echo "running ${SCRIPT}: ${WHAT}"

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

echo "=== Container: build and simulate"
# 'run' starts the image's entrypoint, which sets up ROOT, Geant4 and ratpac.
# MAKEFLAGS=SHELL=/bin/bash: with the container's /bin/sh (dash), a Makefile line
# ending in '&>/dev/null' runs in the background, so make returns before install/
# is complete. The script gets this job's arguments unchanged.
"$APPTAINER" run --cleanenv --env MAKEFLAGS=SHELL=/bin/bash \
    --bind "$TOPDIR" --pwd "$PWD" "${WORKDIR}/${IMAGE}" \
    bash "$SCRIPT" "$@"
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

echo "=== Total size: "
du -sh

# Clean up. Some directories of the unpacked container may be read-only.
cd "$TOPDIR" && chmod -R u+w "$WORKDIR" 2>/dev/null
rm -rf "${WORKDIR:?}"

echo "Took $(( $(date +%s) - STARTTIME )) seconds"
exit "$rc"