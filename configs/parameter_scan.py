"""
Parameter scan: choose the model(s) and the parameter(s) to change, then make the list of jobs running make_scan_list.py in model_building/automation_of_dark_sector_variables/condor

See model_building/automation_of_dark_sector_variables/README.md for more instructions on how to use this file, section "Changing parameter values".
"""
 
from model_fcdc_mpi6 import config as base      # any existing config
from scan_helpers import scan
from svjHelper import masses_snowmass, gchi_lhcdm, scale_cms
from model_cms import config as cms_point       # the CMS model
from model_snowmass_10 import config as snowmass_point   # a Snowmass model
 
point = base.Nc3Nf3Ns1               # the fcdc model that the lines below copy and change
 
# True: parameters that are normally tied to the one you scan are recomputed using the "follow_*" functions below
# False: only the parameter you scan changes (you will get a warning that the tied ones did not change).
FOLLOW_MASSES = True    # when scanning mpi or scale: recompute the other masses
FOLLOW_GCHI = True     # when scanning Nc or Nf: recompute gchi
 
 
def follow_mpi(p, v):
    if p.spectrum == "cms":
        # CMS models: scale, mrho and mq are computed from mpi
        p.mpi = v
        p.mrho = v
        p.scale = scale_cms(mpi=v)
        p.mq = v / 2.
        return p
    # all other models (snowmass, fcdc, ...): masses_snowmass, keeping the base model's mpi/scale ratio
    ratio = p.mpi / p.scale
    return masses_snowmass(config=p, scale=v/ratio, mpi_over_scale=ratio)
 
 
def follow_scale(p, v):
    if p.spectrum == "cms":
        # in CMS models scale is computed from mpi, so there is nothing to follow: only scale changes
        p.scale = v
        return p
    ratio = p.mpi / p.scale
    return masses_snowmass(config=p, scale=v, mpi_over_scale=ratio)
 
 
def follow_gchi(name):
    def update(p, v):
        setattr(p, name, v)
        p.gchi = gchi_lhcdm(gDM=1.0, Nc=p.Nc, Nf=p.Nf)
        return p
    return update
 
 
config = None   # the models are added to this object, one scan line after the other



# To add a new model or scan line, see the README, section "Adding a new model or scan line".


# --- parameters with nothing tied to them ---
# config = scan(point, "mmed", [1000, 1500, 2000], config=config)
# config = scan(point, "pvector", [0.2, 0.333, 0.5], config=config)
# config = scan(point, "gq", [0.1, 0.25], config=config)
# config = scan(point, "Ns", [1], config=config)            # Ns must be at most Nf-2; rinv follows by itself

# --- masses: mpi drives scale, mq and mrho (use cms_point instead of point to scan the CMS model) ---
config = scan(snowmass_point, "mpi", [4, 10], config=config, label="snow", update=follow_mpi if FOLLOW_MASSES else None, check=True)
config = scan(cms_point, "mpi", [10, 30], config=config, label="cms", update=follow_mpi if FOLLOW_MASSES else None, check=True)
# config = scan(point, "scale", [10, 15], config=config, update=follow_scale if FOLLOW_MASSES else None, check=True)

# mq and mrho are normally computed from mpi and scale: scanning them alone is allowed (you get a note)
# config = scan(point, "mq", [5, 8], config=config, check=True)
# config = scan(point, "mrho", [20, 30], config=config, check=True)
 
# --- couplings: Nc and Nf drive gchi ---
# config = scan(cms_point, "Nc", [2, 3, 4], config=config, update=follow_gchi("Nc") if FOLLOW_GCHI else None, check=True)
# config = scan(point, "Nf", [3, 4], config=config, update=follow_gchi("Nf") if FOLLOW_GCHI else None, check=True)
# gchi is normally computed from Nc and Nf: scanning it alone is allowed (you get a note)
# config = scan(point, "gchi", [0.2, 0.4], config=config, check=True)
 
# --- rinv: no effect in the complete fcdc models (it is computed from Nf and Ns); use it with the cms, snowmass and fcdcSimp configs ---
# config = scan(point, "rinv", [0.1, 0.3, 0.5], config=config, check=True)
config = scan(point, "rinv", [0.1, 0.5], config=config, check=True)

 