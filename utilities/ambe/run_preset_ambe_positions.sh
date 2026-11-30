#!/bin/bash
# Run 24 simulations to get adequate statistics for the 2026 water AmBe campaign

usage() {
    echo "Usage: $0 <Z offset MC to data in mm> [sim number]"
    echo "Example: $0 1 -50"
    echo "         $0 1 -50 3    (appends _3 to the output name)"
    exit 1
}

#  arguments
(( $# == 1 || $# == 2 )) || usage

ZDIFF="$1"
SIMNUM="${2:-}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

$SCRIPT_DIR/simulate_ambe_events.sh 1 -1000 $ZDIFF 9282 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 1 0 $ZDIFF 3249 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 1 1000 $ZDIFF 1857 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 4 -1000 $ZDIFF 2630 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 4 0 $ZDIFF 2475 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 4 1000 $ZDIFF 2630 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 3 -1000 $ZDIFF 2166 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 3 0 $ZDIFF 2475 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 3 1000 $ZDIFF 2785 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 5 -1000 $ZDIFF 2630 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 5 0 $ZDIFF 4641 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 5 1000 $ZDIFF 2630 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 1 -500 $ZDIFF 2475 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 1 500 $ZDIFF 2515 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 2 -1000 $ZDIFF 2475 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 2 -500 $ZDIFF 2654 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 2 0 $ZDIFF 2515 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 2 1000 $ZDIFF 2654 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 2 500 $ZDIFF 4832 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 3 -500 $ZDIFF 2931 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 3 500 $ZDIFF 2495 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 4 -500 $ZDIFF 2159 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 4 500 $ZDIFF 2416 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 5 -500 $ZDIFF 2693 $SIMNUM
$SCRIPT_DIR/simulate_ambe_events.sh 5 500 $ZDIFF 2416 $SIMNUM