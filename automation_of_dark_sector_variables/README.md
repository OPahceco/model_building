# Dark Sector Observable Automation

This folder is part of the [`model_building`](https://github.com/cms-svj/model_building) repository. It contains a workflow for adding new jet-level observables to semi-visible jet (SVJ) / dark sector samples. The goal is to automate the process of running dark sector model configurations, calculating additional observables, and saving those observables into a ROOT friend tree for later analysis.

Anyone using this code should first follow the installation instructions and environment setup described in the top-level README of this repository. The rest of `model_building` provides the baseline dark sector model-building framework, the model configuration files, and the tools needed to run the event generation workflow.

---

## Purpose

This folder extends the original dark-sector model-building workflow in two main ways.

First, it provides a more user-friendly way to automate the generation of dark-sector models across different parameter choices. Instead of manually editing configuration files for each model, the workflow allows important dark-sector parameters to be passed in a more systematic way, making it easier to scan parameter space and generate the corresponding model directories.

Second, it adds new observables to the generated ROOT output through a ROOT friend tree. The friend tree contains additional FatJet-level observables, such as jet-shape and substructure variables, while keeping them separate from the original `events.root` Delphes file. This allows the original detector-level output to remain unchanged while still making the new variables available for analysis.

Together, these additions make the workflow more practical for studying the phenomenology of a mirror dark-QCD model, from automated model generation to the analysis of new dark-sector observables.

The friend tree is created by the `observables` step of `run_model` (the code is in `DS_observables.py`). It is stored in the friend file `events_friend.root`, in a tree called `DelphesFriend`. The observables are calculated for the two leading jets of each of the following jet collections:

| Jet collections | Jet shape | Jet substructure |
|---|---|---|
| `FatJet` | `girth` | `N2` |
| `DarkPartonJet` | `ptD` | `N3` |
| `DarkHadronJet` | `nconst` | `e2` |
| `DarkHadronVisibleJet` | `majoraxis` | `e3` |
| `DarkHadronStableJet` | `minoraxis` | `C2` |
| | `radius90` | `D2` |
| | `radius95` | `lundMult1` |
| | `radius99` | `lundMult2` |
| | | `lundMult5` |
| | | `lundMult10` |
| | | `LundX` |
| | | `LundY` |

The branch names are `<collection>_<variable>` (for example `FatJet_N2`), and in the merged file they carry the prefix `F_`. This gives 5 collections × 20 variables = 100 branches. When a variable is not defined for a jet, it is set to -99. For example, `N2` needs at least 3 constituents and `N3` at least 4.
The output files are saved inside a folder named after the model (`<model_tag>`), which `run_model` builds from the dark-sector parameters of that run (mediator mass, number of colors and flavors, dark pion and rho masses, spectrum choice, and so on). The friend file is `events_friend.root` and the merged file is `events_merged.root`. The HTCondor job identifiers `<cluster>` (the submitted job cluster) and `<proc>` (the individual job within it) are used in the name of the job's folder on EOS.

---

## Folder layout

```text
model_building/
├── configs/
│   ├── master_snowmass.py            # scan-ready Snowmass-based config (added here)
│   ├── master_cms.py                 # scan-ready CMS-based config (added here)
│   └── ...                           # original model configs
└── automation_of_dark_sector_variables/
    ├── condor/
    │   ├── automating_jobs.jdl       # HTCondor submission file
    │   ├── pack.sh                   # packages the repo and uploads it to EOS
    │   ├── run_job.sh                # script that runs on the worker node
    │   └── logs/
    │       └── .gitkeep              # keeps the folder in git; Condor logs go here
    ├── examples/
    │   └── condor_3086704_1_rinv-0.5.out   # sample output of a successful job
    ├── .gitignore
    └── README.md
```

---

## How to run

Run these commands from the `condor/` folder of this directory.

```bash
# 1. Get a grid proxy (needed to read from and write to EOS)
voms-proxy-init -voms cms -valid 192:00

# 2. Go to the condor folder
cd automation_of_dark_sector_variables/condor

# 3. Package the repository and upload it to EOS
bash pack.sh

# 4. Submit the jobs
condor_submit automating_jobs.jdl

# 5. Monitor them
condor_q
```

Before submitting, open `automating_jobs.jdl` and check:

- **Model**: the second word of the `arguments` line. Options are `cms`, `snowmass`, `both`, `master_snowmass` and `master_cms`. The scan variable `rinv` is only used by the two `master_*` models.
- **Number of events**: the third word of the `arguments` line.
- **Scan values**: the `queue rinv in ...` line at the end of the file.
- **`PROJECT_NAME`** in the `environment` line must match the name of the folder you cloned the repository into (`model_building` by default).

The EOS user name is taken automatically from the user who submits the jobs. Note that `pack.sh` overwrites the bundle on EOS, and every job downloads the bundle when it starts. Jobs that are already running keep the code they downloaded, but jobs still waiting in the queue will use the newest bundle. If you change the code and pack again, wait until all submitted jobs have started running, or use a different `EOS_AREA` for each version.

---

## Local packaging workflow

The file `condor/pack.sh` packages the local repository and uploads it to EOS so that HTCondor jobs can access the same code.

The script does not need to be edited. It finds the repository from its own location, so it works wherever the repository was cloned:

- The repository is the folder two levels above `pack.sh`, and its name is used for the bundle name.
- The bundle is created in the folder that contains the repository (not inside it, so it is never added to git).
- The EOS user defaults to your user name. To use a different one: `EOS_USER=name bash pack.sh`.

The script creates a compressed tarball:

```text
<repo_folder>_bundle.tgz
```

while excluding files and directories that should not be sent to the worker node:

```text
.git/
__pycache__/
.ipynb_checkpoints/
logs/
jobs/
models/
automation_of_dark_sector_variables/condor/logs/
*.root
*.pdf
*.png
```

The tarball is then uploaded to EOS under:

```text
/store/user/<user_name>/<repo_folder>/inputs
```

This makes the code bundle available to the Condor jobs.

---

## Current scan setup (automation)

The current workflow is designed to scan over values of:

```text
rinv
```

The scan is controlled through the master configuration files in the top-level `configs/` folder of the repository:

```text
configs/master_snowmass.py      (Snowmass model based)
configs/master_cms.py           (CMS-model based)
```

These configuration files are read by `run_job.sh` during the Condor workflow. Their purpose is to provide configurable model setups where selected dark sector parameters can be changed without manually editing multiple model configuration files.

The `master_snowmass.py` file is based on the Snowmass model, while `master_cms.py` is the CMS-like master configuration. Both allow the scan variable to be changed directly from the Condor workflow.

Both files are based respectively on existing configurations in the original repository:

```text
configs/model_snowmass_base.py
configs/model_cms.py
```

In the JDL file, different values of `rinv` are passed as arguments to `run_job.sh`. The shell script then exports the corresponding value (as the environment variable `RINV`) so that the master configuration can use it when running the model.

For example, the JDL file can submit jobs for a single value such as:

```text
0.5
```

or an expanded scan such as:

```text
0.1, 0.3, 0.5, 0.7, 0.9
```

Each value of `rinv` is passed to the shell script, which runs the corresponding model and produces output files for that scan point.

---

## HTCondor workflow

The file `condor/run_job.sh` is the main shell script that runs on the worker node. It handles the full job workflow.

In broad terms, `run_job.sh` does the following:

1. Sets up the required environment.
2. Stages in the packaged code from EOS.
3. Runs the requested model with `run_model --steps all`. This generates the events, runs Delphes, calculates the new observables (`DS_observables.py`, the `observables` step) into a friend ROOT file, and merges that file into one with the top-level `merge_trees.C` macro.
4. Copies the model folder to EOS.

The file `condor/automating_jobs.jdl` is the HTCondor submission file. It controls how jobs are submitted to the cluster. Its arguments are, in order: the job tag, the model, the number of events, the random seed, and the value of `rinv`.

In the JDL file, the variable to scan is chosen. So far, the main scan variable is `rinv`. The JDL file sends the chosen `rinv` values to `run_job.sh` as arguments. The shell script then uses those values to run the model configurations described in the original model-building repository.

The JDL file also controls the creation of Condor log files. The output, error, and log files are written to the `condor/logs/` directory, with names that include the Condor cluster/process ID and the value of `rinv`.

Example log naming pattern:

```text
logs/condor_$(Cluster)_$(Process)_rinv-$(rinv).out
logs/condor_$(Cluster)_$(Process)_rinv-$(rinv).err
logs/condor_$(Cluster)_rinv-$(rinv).log
```

The `logs/` folder must exist when the jobs are submitted, otherwise Condor puts the jobs on hold. It is already included in the repository.

---

## Output files

At the end of each run, EOS will contain a list of job output directories. For the `master_snowmass` and `master_cms` models they look like:

```text
/store/user/<user_name>/model_building/outputs/j<cluster>.<proc>-<model>-rinv=<value>/<model_tag>
```

where `<model_tag>`, `<cluster>`, and `<proc>` are the same as described above in the "Purpose" section, `<model>` is `master_snowmass` or `master_cms`, and `<value>` is the value of `rinv` used for that specific run. For the other models the job directory is simply `j<cluster>.<proc>`.

In the `<model_tag>` directory, the following files can be found:

```text
events.root
events_friend.root
events_merged.root
Hists.pkl
pythia_card.txt
delphes_card.txt
config.py
```

`events.root`, `pythia_card.txt`, `delphes_card.txt` and `config.py` come from the generation stage. `events_friend.root` contains only the new observables, calculated by the `observables` step of `run_model` (code in `DS_observables.py`), and `events_merged.root` is the Delphes tree with those branches added. `Hists.pkl` holds the histograms from the `hist` step. The whole model folder is copied to EOS as it is, so any other file `run_model` writes there (event and log files, for example) is there as well.

The `events.root` file contains the Delphes-level event information and the original reconstructed object kinematics. This is the main input used by the observable workflow to compute the additional FatJet variables.

The `config.py` file records the dark-sector model parameters used for that specific run, such as the mediator mass, dark pion mass, dark rho mass, number of colors/flavors, and invisible fraction.

The `pythia_card.txt` file stores the Pythia settings used during event generation and hadronization, including the dark-sector shower and decay settings.

The `delphes_card.txt` file stores the Delphes detector-simulation settings, including the detector response, object reconstruction, and jet definitions used to produce the final ROOT output.

The `events_merged.root` file contains the original Delphes tree information together with the additional FatJet observables from the friend tree. The added observables are written with an `F_` prefix to avoid name collisions with branches already present in the original Delphes tree.

In the job directory (one level above `<model_tag>`), the logs of the job are also saved: gen_j<cluster>.<proc>_*.log (output of the event generation).

All these output files are saved to EOS and are available for later analysis.

---

## Notes

Large generated files are intentionally excluded from version control through the `.gitignore` in this folder. This includes:

```text
*.root
*.hepmc
*.lhe
*.png
*.pdf
*.txt
*.pyc
condor/logs/*      (except the placeholder .gitkeep)
work_*/
.root_hist
.wget-hsts
models/
install/
jobs/
cards/
test_downloads/
__pycache__/
.ipynb_checkpoints/
```

This folder should mainly contain source code, notebooks, shell scripts, and HTCondor submission files. The master configuration files live in the top-level `configs/` folder.

**Sample output.** The folder `examples/` contains a sample file named `condor_3086704_1_rinv-0.5.out`. This is an output file from Condor for a job submission of only 20 events, so it should not be used for analysis. It should only be used as a sample of what a successful submission looks like.