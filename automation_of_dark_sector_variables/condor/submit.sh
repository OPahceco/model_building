#!/bin/bash
# Submit one job per line of scan_list.list, each generating the given number of events.
# Usage (from this folder):  bash submit.sh <events per job>      for example: bash submit.sh 1000

if [ $# -ne 1 ] || ! [[ "$1" =~ ^[0-9]+$ ]]; then
    echo "Usage: bash submit.sh <events per job>   (for example: bash submit.sh 1000)" >&2
    exit 1
fi

cd "$(dirname "$0")"

if [ ! -f scan_list.list ]; then
    echo "scan_list.list not found: run make_scan_list.py first" >&2
    exit 1
fi

sed -i '/^[[:space:]]*$/d' scan_list.list   # drop blank lines: HTCondor would turn each into an extra job

condor_submit automating_jobs.jdl -append "NEV = $1"
