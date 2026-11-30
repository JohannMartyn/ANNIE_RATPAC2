#!/usr/bin/env bash
set -euo pipefail

# ------------------------------------------------------------------------------
# 0. Define settings and helper function
# ------------------------------------------------------------------------------

MAXTRIES=12    # submission attempts per job
RETRYWAIT=5  # seconds between submission attempts

MAXJOBS=200
WAITTIME=600  # 10 minutes in seconds

# Returns the number of idle + running jobs
get_active_jobs () {
    local ACTIVE
    ACTIVE=$(jobsub_q -G annie --constraint '(Owner=?="jomartyn")' 2>/dev/null \
        | awk '$1 ~ /@/ && ($6 == "I" || $6 == "R")' \
        | wc -l)
    echo ${ACTIVE:-0}
}

# Blocks until fewer than MAXJOBS jobs are idle/running
wait_for_slot () {
    local ACTIVE
    ACTIVE=$(get_active_jobs)
    while (( ACTIVE >= MAXJOBS ))
    do
        echo "$(date): ${ACTIVE} jobs idle/running (limit ${MAXJOBS}). Waiting 10 min..."
        sleep ${WAITTIME}
        ACTIVE=$(get_active_jobs)
    done
}



# Submits one job and retries until condor confirms it ("1 job(s) submitted to cluster ...").
# If all attempts fail, the command is appended to failed_submissions.txt and the scan goes on.
submit_with_retry () {
    local try OUTPUT
    for (( try = 1; try <= MAXTRIES; try++ )); do
        # 2>&1:    the error messages are printed on stderr
        # || true: a failed submission must not stop the whole scan (set -e)
        OUTPUT=$(./submit_grid_job_AmBe_scan.sh "$@" 2>&1) || true
        echo "${OUTPUT}"
        if [[ ${OUTPUT} == *"job(s) submitted to cluster"* ]]; then
            return 0
        fi
        echo "$(date): Submission failed (attempt ${try}/${MAXTRIES})."
        sleep ${RETRYWAIT}
    done
    echo "$(date): Giving up after ${MAXTRIES} attempts: $*"
    echo "./submit_grid_job_AmBe_scan.sh $*" >> "${SCRIPT_DIR}/failed_submissions.txt"
}


# ------------------------------------------------------------------------------
# 1. Define parameter arrays to scan
# ------------------------------------------------------------------------------
TYVEK_WRAPPER_ANNIE=(0.90)
POLYETHYLENE_WHITE=(0.90)
PVC_WHITE=(0.80)
POLYETHYLENE_BLACK=(0.40)
PVC_BLACK=(0.40)
AMBE_DIFF_POSITIONS=(-50) # offset to nominal position in mm

# ------------------------------------------------------------------------------
# 2. Run the 6-parameter scan
# ------------------------------------------------------------------------------

# submit_grid_job_AmBe_scan.sh is in the same folder as this script
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

for tyvek in "${TYVEK_WRAPPER_ANNIE[@]}"; do
  for pe_white in "${POLYETHYLENE_WHITE[@]}"; do
    for pvc_white in "${PVC_WHITE[@]}"; do
      for pe_black in "${POLYETHYLENE_BLACK[@]}"; do
        for pvc_black in "${PVC_BLACK[@]}"; do
          for pos in "${AMBE_DIFF_POSITIONS[@]}"; do

            pushd "${SCRIPT_DIR}" > /dev/null
            for run_count in $(seq 1 1); do
                wait_for_slot
                submit_with_retry "$tyvek" "$pe_white" "$pvc_white" "$pe_black" "$pvc_black" "$pos" "$run_count"
            done
            popd > /dev/null

          done
        done
      done
    done
  done
done

echo "Scan complete."