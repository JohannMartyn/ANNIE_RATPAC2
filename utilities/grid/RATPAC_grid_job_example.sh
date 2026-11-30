#!/bin/bash
# Based on /annie/app/users/dingpf/GridSub_test.sh
# Johann Martyn

cat <<EOF
condor   dir: $CONDOR_DIR_INPUT
process   id: $PROCESS
output   dir: $CONDOR_DIR_OUTPUT
EOF

HOSTNAME=$(hostname -f)
GRIDUSER="jomartyn"

echo "Job starting on $(uname -a)"

# Argument passed through job submission
#ARB_ARG=$1

# Create a dummy file in the output directory. This is a hack to get jobs
# that fail to end themselves quickly rather than hanging on for a long time
# waiting for output to arrive.
# ^- I don't know if this is still a thing, but output files are always helpful!!
DUMMY_OUTPUT_FILE=${CONDOR_DIR_OUTPUT}/${JOBSUBJOBID}_dummy_output
touch ${DUMMY_OUTPUT_FILE}


# Copy datafiles
ls -ltr >> ${DUMMY_OUTPUT_FILE}

mkdir RATPAC2
cd RATPAC2

${JSB_TMP}/ifdh.sh cp -D $CONDOR_DIR_INPUT/ratpac2_v4.4.0.tar .
${JSB_TMP}/ifdh.sh cp -D $CONDOR_DIR_INPUT/ANNIE_RATPAC2.tar.gz .
tar -xzf ANNIE_RATPAC2.tar.gz >> ${DUMMY_OUTPUT_FILE}
rm ANNIE_RATPAC2.tar.gz

tar -xf ratpac2_v4.4.0.tar >> ${DUMMY_OUTPUT_FILE}
rm ratpac2_v4.4.0.tar

echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

echo "How does the folder look?" >> ${DUMMY_OUTPUT_FILE}

pwd >> ${DUMMY_OUTPUT_FILE}

# You can write a custom container job .sh if necessary


# Change the files for the simulation as necessary via sed

echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

echo "start singularity" >> ${DUMMY_OUTPUT_FILE}
singularity --version >> ${DUMMY_OUTPUT_FILE}
singularity exec -B/srv:/srv ratpac2_v4.4.0 ANNIE_RATPAC2/run_macro.sh >> temp.log
echo "end singularity"  >> ${DUMMY_OUTPUT_FILE}

echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

echo "Look at the log file"
cat temp.log >> ${DUMMY_OUTPUT_FILE}

echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

cd ANNIE_RATPAC2/install/bin/
echo "Are the files inside the ANNIE folder?" >> ${DUMMY_OUTPUT_FILE}
ls -ltr  >> ${DUMMY_OUTPUT_FILE}

echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
echo "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

echo "Moving the output files to CONDOR OUTPUT:" >> ${DUMMY_OUTPUT_FILE}


${JSB_TMP}/ifdh.sh cp -r *.log ${CONDOR_DIR_OUTPUT}
${JSB_TMP}/ifdh.sh cp -r *.root ${CONDOR_DIR_OUTPUT}

echo "Cleaning up:" >> ${DUMMY_OUTPUT_FILE}
cd ../../../../
rm -rf RATPAC2/

### END ###
