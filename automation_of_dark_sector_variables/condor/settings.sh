# Settings of the cluster you work on. To switch cluster, comment one block and uncomment the other.
# JDL_FILE: the HTCondor job file in condor/
# STORAGE_SERVER, STORAGE_PATH: where the code bundles (inputs/) and the job results (outputs/) are stored

# Fermilab LPC
JDL_FILE="automating_jobs.jdl"
STORAGE_SERVER="root://cmseos.fnal.gov"            # the xrootd server, without a trailing /
STORAGE_PATH="/store/user/${USER}/model_building"

# CERN lxplus
# JDL_FILE="automating_jobs_lxplus.jdl"
# STORAGE_SERVER="root://eosuser.cern.ch"
# STORAGE_PATH="/eos/user/${USER:0:1}/${USER}/model_building"