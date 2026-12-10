"""
Build the named models of a parameter scan from any existing config (used by configs/parameter_scan.py).
Full description: automation_of_dark_sector_variables/README.md, section "How `scan` works".
"""

import argparse
import copy
import re
import sys
 
from magiconfig import MagiConfig
 
NAME = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
 
 
def _say(text):
    print(f"[scan] {text}", file=sys.stderr)
 
 
def model_name(variable, value):
    """Name of the model with this value of the parameter: no dots, so the name works in an object path."""
    text = f"{value:g}" if isinstance(value, (int, float)) and not isinstance(value, bool) else str(value)
    for old, new in ((".", "p"), ("-", "m"), ("+", ""), (" ", "")):
        text = text.replace(old, new)
    name = f"{variable}{text}"
    if not NAME.match(name):
        raise ValueError(f"cannot make a model name from {variable}={value!r} (got '{name}')")
    return name
 
 
def _svj_parser():
    from svjHelper import svjHelper
 
    parser = argparse.ArgumentParser(add_help=False)
    svjHelper.add_arguments(parser)
    return svjHelper, parser
 
 
def _known_parameters(base):
    """Names a parameter can have: those already in the model and the arguments of svjHelper (None if unknown)."""
    known = set(vars(base))
    try:
        known |= {action.dest for action in _svj_parser()[1]._actions}
    except Exception:
        return None
    return known
 
 
def _pythia_lines(point):
    """The Pythia settings that svjHelper builds for a model (the same ones run_model writes to the card)."""
    svj_helper, parser = _svj_parser()
    known = {action.dest for action in parser._actions}
    argv = []
    for key, value in vars(point).items():
        if key in known and value is not None:
            argv += [f"--{key}", str(value)]
    return svj_helper(parser.parse_args(argv)).getPythiaSettings()
 
# 
# Depending on the spectrum, different parameters are calculated in different ways: cms has its own rules, snowmass and fcdc share the same ones.
# FOLLOWS: if you scan the key, these parameters should change with it, otherwise scan() warns.
# COMPUTED: parameters that are normally calculated from others; scanning them directly is allowed, but scan() says so.
FOLLOWS = {
    "cms": {"mpi": ("scale", "mq", "mrho"), "Nc": ("gchi",), "Nf": ("gchi",)},
    "other": {"mpi": ("scale", "mq", "mrho"), "scale": ("mpi", "mq", "mrho"), "Nc": ("gchi",), "Nf": ("gchi",)},
}
COMPUTED = {
    "cms": {"scale": "mpi", "mq": "mpi", "mrho": "mpi", "gchi": "Nc and Nf"},
    "other": {"mq": "mpi and scale", "mrho": "mpi and scale", "gchi": "Nc and Nf"},
}
 
 
def _family(base):
    return "cms" if getattr(base, "spectrum", None) == "cms" else "other"
 
 
def _check(base, points, variable):
    """Warn for values of `variable` that have no effect, and for linked parameters that did not change."""
    try:
        base_lines = _pythia_lines(base)
        base_value = getattr(base, variable, None)
        changed = [(v, p) for v, p in points if v != base_value]  # a value equal to the base needs no check
        no_effect = [v for v, p in changed if _pythia_lines(p) == base_lines]
    except Exception as err:
        _say(f"note: the effect check for {variable} was skipped ({type(err).__name__}: {err})")
        no_effect, changed = [], [(v, p) for v, p in points if v != getattr(base, variable, None)]
    if no_effect:
        _say(f"WARNING: {variable} = {no_effect} does not change the Pythia settings of this model, so these models "
             "are identical to the base model. The model may calculate it from other parameters (for example rinv in "
             "the complete fcdc model, where it follows from Nf and Ns).")
    family = _family(base)
    follows, computed = FOLLOWS[family].get(variable, ()), COMPUTED[family]
    stale = [name for name in follows if changed and getattr(base, name, None) is not None
             and all(getattr(p, name, None) == getattr(base, name) for _, p in changed)]
    if stale:
        _say(f"WARNING: {variable} is normally tied to {', '.join(follows)}; {', '.join(stale)} did not "
             f"change in this scan. Pass update=... to recompute them, or ignore this warning if only {variable} "
             "should change.")
    if variable in computed and changed:
        _say(f"note: {variable} is normally computed from {computed[variable]}; here it is set directly.")
 
 
def scan(base, variable, values, update=None, config=None, check=True, label=""):
    """
    Add one model to `config` for each value of `variable`, copying `base` and changing only that parameter.
    base: a model (a config object with parameters as attributes)
    update: optional function update(point, value) that sets the value and recomputes what depends on it, and returns the point (default: just set the attribute)
    config: the config object to add the models to (default: a new one)
    label: optional text put in front of the model names, to tell scans apart (for example label="cms" gives cms_mpi10)
    Returns config; its attributes are the models, named like rinv0p3.
    """
    values = list(values)
    if not values:
        raise ValueError("scan needs at least one value")
    config = MagiConfig() if config is None else config
    
    if label and not label.isidentifier():
        raise ValueError("label must be a plain name (letters, digits and _, not starting with a digit)")
    prefix = f"{label}_" if label else ""
    
    known = _known_parameters(base)
    if known is not None and variable not in known:
        raise ValueError(f"'{variable}' is not a parameter of this model (typo?). Known parameters: {sorted(known)}")
 
    points = []
    for value in values:
        point = copy.deepcopy(base)
        if update is None:
            setattr(point, variable, value)
        else:
            point = update(point, value)
            if point is None:
                raise ValueError("update(point, value) must return the point")
        name = prefix + model_name(variable, value)
        if name in vars(config):
            raise ValueError(f"the model name '{name}' is already used in this config")
        setattr(config, name, point)
        points.append((value, point))
 
    _say(f"{variable}: {len(points)} models ({prefix + model_name(variable, values[0])} ... {prefix + model_name(variable, values[-1])})")
    if check:
        _check(base, points, variable)
    return config