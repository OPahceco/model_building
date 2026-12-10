"""
Write scan_list.list: one line per named model in a config file, for `queue config,obj from scan_list.list`.
 
A config file defines a variable called "config". It is either one model, or a collection of models: config.Nc3Nf3Ns1, config.mpi8, and so on. Each line of the list says which file and which model one job runs:

configs/parameter_scan.py, config.Nc3
 
Usage:  python3 make_scan_list.py <config file> [--obj config] [--out scan_list.list]
"""
import argparse
import importlib.util
import re
import sys
from pathlib import Path
 
from magiconfig import MagiConfig
 
HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]  # the repository root (model_building/)
NAME = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")  # names must not contain dots (the object path is dotted)
 
 
def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("config", help="config file with the named models, e.g. configs/parameter_scan.py")
    parser.add_argument("--obj", default="config", help="name of the top-level object in the file")
    parser.add_argument("--out", default=str(HERE / "scan_list.list"), help="list file to write")
    args = parser.parse_args()
 
    path = Path(args.config).resolve()
    try:
        rel = path.relative_to(REPO)  # the jobs find the config relative to the repository root
    except ValueError:
        sys.exit(f"[error] {path} is not inside {REPO}: put the config in the repository (for example in configs/)")
 
    # let the config find its imports: its own folder and the repo root 
    sys.path[:0] = [str(path.parent), str(REPO)]
    # run the config file, so that its models are created in memory
    spec = importlib.util.spec_from_file_location("scan_config", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
 
    top = getattr(module, args.obj, None)
    if top is None:
        sys.exit(f"[error] {path} has no object called '{args.obj}' (use --obj to give its name)")
 
    # the models are the attributes of config that are themselves whole models
    names = [name for name, value in vars(top).items() if isinstance(value, MagiConfig)]
    if not names:
        # a config with a single model: one line, the object itself ("config" is also what run_model uses by default)
        with open(args.out, "w") as fout:
            fout.write(f"{rel}, {args.obj}\n")
        print(f"single model config: 1 line written to {args.out} ({args.obj})")
        return
    # Stop if there is any character that is not allowed
    bad = [name for name in names if not NAME.match(name)]
    if bad:
        sys.exit(f"[error] these names are not allowed (letters, digits and _ only, no dots): {bad}")
 
    with open(args.out, "w") as fout:
        for name in names:
            fout.write(f"{rel}, {args.obj}.{name}\n")
    print(f"{len(names)} models written to {args.out}: first {names[0]}, last {names[-1]}")
 
 
if __name__ == "__main__":
    main()
 
