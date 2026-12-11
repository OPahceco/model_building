#!/usr/bin/env bash

export PYTHONUNBUFFERED=1
export TERM=dumb   # silence tput in non-interactive jobs (use simplest terminal)

JOBTAG="${1:?need <jobtag>}"
CONFIG="${2:?need <config file>, e.g. configs/model_fcdc_mpi6.py}"
NEV="${3:?need <events>}"
STORAGE_SERVER="${4:?need <storage server>, e.g. root://cmseos.fnal.gov (see condor/settings.sh)}"
STORAGE_PATH="${5:?need <storage path>, e.g. /store/user/<user>/model_building}"
OBJ="${6:-}"          # optional: name of the object inside the config, e.g. config.Nc3Nf3Ns1




echo "===== NODE INFO ====="
date; hostname
echo "PWD: $(pwd)"  
echo "ARGS: JOBTAG=${JOBTAG} CONFIG=${CONFIG} NEV=${NEV} OBJ=${OBJ:-<none>}"
echo "STORAGE: ${STORAGE_SERVER}/${STORAGE_PATH}"
echo "====================="

# Working area for this job
WORKDIR="$PWD/work_${JOBTAG}"
mkdir -p "$WORKDIR"
cd "$WORKDIR"


STORAGE_URL="${STORAGE_SERVER}/${STORAGE_PATH}"


echo "[stage-in] fetch code bundle ..."
xrdcp -f "${STORAGE_URL}/inputs/bundle.tgz" bundle.tgz || { echo "[FATAL] cannot download bundle.tgz from ${STORAGE_URL}/inputs (run pack.sh first)"; exit 2; }
xrdcp -f "${STORAGE_URL}/inputs/install_bundle.tgz" install_bundle.tgz || { echo "[FATAL] cannot download install_bundle.tgz (run pack.sh --install)"; exit 2; }

echo "[untar] expanding ..."
tar xzf bundle.tgz || { echo "[FATAL] cannot unpack bundle.tgz"; exit 2; }

echo "[untar] expanding install/ ..."
tar xzf install_bundle.tgz || { echo "[FATAL] cannot unpack install_bundle.tgz"; exit 2; }
REPO="$(tar tzf bundle.tgz | head -1 | cut -d/ -f1)"   # name of the repo folder inside the bundle
cd "${REPO}"

# [B] verify what’s in the repo + that configs exist
echo "[debug] repo tree (top level)"
ls -1
echo "[debug] configs available:"
ls -1 configs || true



[ -f "$CONFIG" ] || { echo "[FATAL] $CONFIG not found in the bundle; rebuild it with pack.sh."; exit 3; }


# Comands from original notebook to set up environment
./install.sh
source init.sh





echo "[debug] before fix: python3=$(which python3) VIRTUAL_ENV=${VIRTUAL_ENV:-<unset>}"
python3 -c "import coffea; print('[debug] coffea', coffea.__version__, coffea.__file__)"

# The bundled mbenv was built under a different absolute path; make sure the unpacked copy is the one used
MBENV="$PWD/install/python_packages/mbenv"
if [ -x "${MBENV}/bin/python3" ]; then
  export VIRTUAL_ENV="${MBENV}"
  export PATH="${MBENV}/bin:${PATH}"
  hash -r
fi

echo "[debug] after fix: python3=$(which python3)"
python3 -c "import coffea; print('[debug] coffea', coffea.__version__, coffea.__file__)"







echo "[check] python and key packages"
python3 -V
python3 - <<'PY'
import sys
print("python ok:", sys.version.split()[0])
for m in ["uproot","awkward","numpy"]:
    __import__(m)
    print("import ok:", m)
PY

chmod -x ./run_model 2>/dev/null || true
chmod +x ./run_model || true



# Time total time og generating events in the chosen model
echo "[timing] Starting event generation..."
echo ""
GEN_START=$(date +%s)




# --- 1) Generate events ---
OBJ_FLAG=()
[[ -n "${OBJ}" ]] && OBJ_FLAG=(-O "${OBJ}")
echo "[generate] config=${CONFIG} object=${OBJ:-<none>}"
./run_model helper -C "${CONFIG}" "${OBJ_FLAG[@]}" \
  --steps all --events "${NEV}" --verbose
  
RUN_STATUS=$?

GEN_END=$(date +%s)
GEN_TIME=$((GEN_END - GEN_START))    # Finish timing to run event generation


echo "[timing] Event generation finished"
echo "[timing] Generation time: ${GEN_TIME} seconds (~$((GEN_TIME/60)) min)"
echo ""



echo "[models created listed RIGHT HERE!]"
ls -1 models || echo "[no models directory found]"

echo "[models with config.py]"
find models -maxdepth 2 -type f -name config.py -printf '%h\n' | sort || true



# Collect outputs and stage to EOS
cd "${WORKDIR}"
echo "[stage-out] collecting outputs ..."



# Condor job identifiers (prefer env; fallback to JOBTAG like j82103242.0)
CLUSTER="${ClusterId:-}"
PROC="${ProcId:-}"
if [[ -z "$CLUSTER" || -z "$PROC" ]]; then
  if [[ "$JOBTAG" =~ ^j([0-9]+)\.([0-9]+)$ ]]; then
    CLUSTER="${BASH_REMATCH[1]}"
    PROC="${BASH_REMATCH[2]}"
  else
    CLUSTER="unknown"
    PROC="0"
  fi
fi


# Include the job tag and the value of the variable in the name for EOS


OUTROOT_BASE="${STORAGE_PATH}/outputs"


OBJ_TAG="${OBJ//[^A-Za-z0-9._-]/-}"
JOB_EOS_DIR="${OUTROOT_BASE}/j${CLUSTER}.${PROC}${OBJ_TAG:+-${OBJ_TAG}}"


xrdfs "${STORAGE_SERVER}" mkdir -p "${JOB_EOS_DIR}" || true


if ! compgen -G "${REPO}/models/*/" > /dev/null; then
  echo "[FATAL] run_model did not create any model folder"
  exit $(( RUN_STATUS == 0 ? 1 : RUN_STATUS ))
fi

# Stage the whole model folder(s): events, friend, merged, Hists.pkl, cards, config, logs
echo "[stage-out] model folders ..."
for model_dir in "${REPO}"/models/*/; do
  echo "  -> ${model_dir}  -->  ${JOB_EOS_DIR}/"
  xrdcp -r -f "${model_dir%/}" "${STORAGE_SERVER}/${JOB_EOS_DIR}/" || UPLOAD_FAILED=1
done



echo "Done."
date

# tell HTCondor whether the job worked
if [ "${RUN_STATUS}" -ne 0 ]; then
  echo "[FATAL] run_model failed with exit code ${RUN_STATUS}"
  exit "${RUN_STATUS}"
fi
if [ "${UPLOAD_FAILED:-0}" -ne 0 ]; then
  echo "[FATAL] some model folders could not be uploaded"
  exit 5
fi