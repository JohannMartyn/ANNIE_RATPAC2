#!/bin/bash
# Johann Martyn

export SCRIPT_PATH=/exp/annie/app/users/jomartyn/RATPAC2/ANNIE_RATPAC2/utilities/grid
export INPUT_PATH=/pnfs/annie/scratch/users/jomartyn/input
OUTPUT_FOLDER=/pnfs/annie/scratch/users/jomartyn/output
jobsub_submit --memory=4000MB --expected-lifetime=10m -G annie --disk=15GB --resource-provides=usage_model=OFFSITE --site=Colorado,BNL,Caltech,Nebraska,SU-OG,Wisconsin,UCSD,MIT,Michigan,MWT2,UChicago,Hyak_CE \
        -f ${INPUT_PATH}/ratpac2_v4.4.0.tar \
        -f ${INPUT_PATH}/ANNIE_RATPAC2.tar.gz \
        -d OUTPUT $OUTPUT_FOLDER \
        file://${SCRIPT_PATH}/RATPAC_grid_job_example.sh
