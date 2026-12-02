# ANNIE RATPAC-2 Simulations
Last changed: 30. November 2026 by Johann Martyn

ANNIE simulations using ratpac-2.
The nominal setting is that the PMTs have each an individual QE correction value, which was roughly estimated as the mean value of all 25 positions from the 2026 water AmBe campaign.
This is not a real fit and will be improved in the future, but it should be already much better than not having any QE correction if you want to investigate reconstruction alorithm performances.
So what is missing for water:
- Correct QE correction per PMT with errors
- Correct reflectivity settings for the materials
- PMT waveform simulation and related ADCHitCalibrator, ADCHitFinder and charge normalization
- PMT Dark noise
- Different checks of the geometry, mostly LAPPD surfboards and correctness of Inner Steel Structure
- MRD and FMV implementation

## Installation
- Install ratpac-two or use a container (apptainer pull ratpac2.sif docker://ratpac/ratpac-two:main)
- `make clean && make`
- `source annie.sh`

## Running
In general:
```
./annie <macro.mac> <rat options>
```

## ratdb utilities
There are some helper scripts in the folder utilities/ratdb:
- `set_pmt_efficiency.sh <QE file> <PMTINFO.ratdb> [output.ratdb]`
	This script takes a file with two C style arrays
		`int iPMTID[N] = {332, 334, ...};`, 
		`double fPMTQE[N] = 	{0.64407, 0.42091, ...};`
	and the `<PMTINFO.ratdb>` (standard is ratdb/ANNIE/PMTINFO_scan.ratdb) to set the QE correction values from the arrays into `[output.ratdb]`. PMTs that are missing in the arrays get a value of 0, i.e. they are set to be dead in the simulation.
	They of cource still take part in the photon transport via reflectivity / shadowing.
- `set_material_optics.sh <tyvek_wrapper_ANNIE> <polyethylene_white> <pvc_white> <polyethylene_black> <pvc_black>`
	This script always overwrites ratdb/ANNIE/OPTICS_ANNIE.ratdb with the new reflectivity settings for the five materials relevant in the water tank. This is used for the ratpac-two MC tuning.

## Run utilities
We have implemented a set of utilities to run certain event types.
Currently only the AmBe source neutrons are implemented correctly.
You can find them in utilities/ambe.
- `simulate_ambe_events.sh <port 1-5> <Z position in mm> <Z offset in mm> <number of events> [sim number]`
	`<Z position in mm>` is the nominal set height of the AmBe source.
	`<Z offset in mm>` is the offset in height between data and MC. Due to differences in the MC / tank coordinate system and the AmBe deployment coordinate setting the nominal difference is -38mm. This is not necessarily true for all deployed AmBe source positions, as they are set by hand in reality and this could have introduced systematic differences in the nominal positions and what was actually reached. For the true (data estimated) AmBe source position offset see the latest DocDB documents.
	Currently this work is ongoing (Nov. 2026). 
	Regarding the 2026 water AmBe campaign: for most Ports the -38mm seems sufficient; Port-4 looks like it prefers -80mm.
	`[sim number]` This is the number appended at the end of the root output file.
- `run_preset_ambe_positions.sh <Z offset MC to data in mm> [sim number]`
	This script calls `simulate_ambe_evesdnts.sh` for all 25 AmBe port positions with a pre-defined `<number of events>` for each port and height.

## Grid utilities
There are scripts for the large scale production of events on the grid at utilities/grid.
Currently you would need to provide an apptainer/singularity folder for ratpac-two
(a folder and its tarball can be found at /exp/annie/app/users/jomartyn/RATPAC2/)
Later we should add the official ratpac-two docker to the cvmfs anniesoft
- `ambe/RATPAC_grid_job_AmBe.sh <ZDiff in mm> <sim number>` or `<port> <Z in mm> <ZDiff in mm> <events> [sim number]`:
	This is the grid job script for calling simulate_ambe_events.sh or run_preset_ambe_positions.sh on the script. 
	What script is used depends on the number of arguments provided. If exactly 2 arguments are provided (`<ZDiff> <sim number>`) then run_preset_ambe_positions.sh is run on the grid; if 4 or 5 arguments are provided then simulate_ambe_events.sh is run.
- `ambe/submit_grid_job_AmBe.sh <ZDiff in mm> <sim number>` or `<port> <Z in mm> <ZDiff in mm> <events> [sim number]`:
	This is the grid submitter script for RATPAC_grid_job_AmBe.sh.
	Again, exactly 2, 4 or 5 arguments are allowed, depending if you want to run simulate_ambe_events.sh or run_preset_ambe_positions.sh. 
	**Before submitting a large number of grid jobs you should test and optimize the jobsub_submit settings, namely --disk=?GB --expected-lifetime=?h**
In the folder ambe/scan_reflectivity_and_offset/ we have scripts used for producing a large number of simulations to scan for different reflectivity and offset settings for the ratpac-two MC tuning.
-`ambe/scan_reflectivity_and_offset/RATPAC_grid_job_AmBe_scan.sh`:
	Same as RATPAC_grid_job_AmBe.sh, but here you have five additional arguments, the five material reflectivities from set_material_optics.sh.
-`ambe/scan_reflectivity_and_offset/submit_grid_job_AmBe_scan.sh`:
	Same as submit_grid_job_AmBe.sh, but here you have five additional arguments, the five material reflectivities from set_material_optics.sh.
-`ambe/scan_reflectivity_and_offset/helper_ambe_reflectivity_and_position_scan.sh`:
	Submits automatically up to `MAXJOBS` jobs for a 6 dimensional (6 nested loops) scan of the reflectivities and source offset.

## Old utilities
There is also a folder called `old_scripts_need_checking`. This folder holds older utilties, scripts, etc which were used for a previous, differen coordinate system.
If you need something specific feel free to take a look, but assume they are broken until fixed.
