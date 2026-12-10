#!/bin/bash
# Submit one job per line of scan_list.list, each generating the given number of events.
# Usage (from this folder):  bash submit_to_cluster.sh <events per job>      for example: bash submit_to_cluster.sh 1000

if [ $# -ne 1 ] || ! [[ "$1" =~ ^[0-9]+$ ]]; then
    echo "Usage: bash submit_to_cluster.sh <events per job>   (for example: bash submit_to_cluster.sh 1000)" >&2
    exit 1
fi

cd "$(dirname "$0")"

if [ ! -f scan_list.list ]; then
    echo "scan_list.list not found: run make_scan_list.py first" >&2
    exit 1
fi

sed -i '/^[[:space:]]*$/d' scan_list.list   # drop blank lines: HTCondor would turn each into an extra job

source ./settings.sh
condor_submit automating_jobs.jdl -append "NEV = $1" -append "STORAGE_SERVER = ${STORAGE_SERVER}" -append "STORAGE_PATH = ${STORAGE_PATH}"