"""Campaign map specification (MAPS V2): structure rules, rosters, packs, material zones.
ONE source for generate.py and validate.py. Maps are DATA: the game never runs any of this."""

EXIT = "X"            # the level exit: exactly one per map; on a map with required keys every one of them is needed to reach it
RUN_MAX = {"FOREST": 30, "SEWERS": 28, "LABYRINTH": 30, "CITADEL": 30, "HATTERY": 30, "LABS": 52, "TOWER": 30}   # longest straight open run
ROUTE_MIN = 55        # shortest S -> X walk
BRANCH_MAX = 22       # deepest cell of a side branch, BFS from the main path
LOOP_MAX = 26         # a side area may rejoin the main path at most this many steps from where it left
PATH_ENEMY = 3        # every enemy stands within this BFS distance of the main path
PATH_ITEM = 1         # weapons and keys: on the path or directly beside it
SAFE_BFS = 12         # no enemy within this BFS distance of S
CLUSTER_LINK = 5      # two enemies this close (BFS) belong to the same pack
CLUSTER_MAX = 6
AMMO_NEAR_S = 8
AMMO_CAP = 10
TORCH_BFS = 12
TORCH_MIN_CHEB = 4
TORCH_MAX = 30
FIRE_ROUTE = 2        # forest campfires: within this BFS distance of the main path
FIRE_AFTER_PACK = 16  # a pack is followed by a campfire (rest point) within this many path steps
FIRE_GAP = 30         # path steps between two campfires
OVERLAP_MAX = 0.60    # two maps of an act share at most this part of their open cells
EN_MAX = 16
START = (32, 59)

ENEMIES = {
    "FOREST": "WRP", "SEWERS": "rZ", "LABYRINTH": "CLYN", "CITADEL": "FOUKG",
    "HATTERY": "hH", "LABS": "EV", "TOWER": "ET",
}
BOSS = {"SEWERS": "Z", "LABYRINTH": "Y", "CITADEL": "G", "HATTERY": "H", "LABS": "V", "TOWER": "T"}
WHITELIST = {
    "FOREST": "#.SXWRPMAbd1pxqmo",
    "SEWERS": "#.SXrZMAqtb1oiuj",
    "LABYRINTH": "#.SXCLYMAqtb1nNi4",
    "CITADEL": "#.SXFOUKGMABCDmfkcbsg123tqi4a",
    "HATTERY": "#.SXhHMAqtb1iu",
    "LABS": "#.SXEVMAqtbsg123ezu5",
    "TOWER": "#.SXETkMAqtvzbsg1235",
}
DOORS = {"1": "b", "2": "s", "3": "g", "4": "j", "5": "a"}     # locked doors and their keys: bronze, silver, gold, iron, platinum
CARRIED = "45"        # KEY-PROGRESSION-1-CORRECT-5: keys the player carries to later maps (one pickup, two optional vaults each)

# KEY-PROGRESSION-1. Per map: keys = required key types in the order they are found; gates = the required doors
# across the main path, in path order (gate n opens with key n); vaults = optional side rooms: door -> the
# pickups behind it. No entry = a keyless map.
# KEY-PROGRESSION-1-CORRECT-1 (captain's ruling): a key type MAY serve both a required gate and an optional
# vault on the same map (forest05, sewers05, labyrinth05, hattery01, citadel05, labs05). The keys are permanent
# flags in the game, so one key opens every door of its type; the validator tells the doors apart by their
# CELLS (gate = lock cell on the main path, vault = any other lock cell), never by their char alone.
# KEY-PROGRESSION-1-CORRECT-5: carry = a CARRIED key lying on this map, beside the main path behind its last gate;
# the vaults of a CARRIED door are carved by Map.carry_pass and their loot comes on top of ROSTER and EXTRAS.
PROGRESSION = {
    "forest05": dict(keys="b", gates="1", vaults={"1": "AMq"}),
    "sewers05": dict(keys="b", gates="1", carry="j", vaults={"1": "AAM"}),
    "labyrinth05": dict(keys="b", gates="1", vaults={"1": "AAM", "4": "Miq"}),
    "citadel01": dict(vaults={"1": "AA"}),
    "citadel02": dict(vaults={"2": "ABM"}),
    "citadel03": dict(vaults={"1": "ACM", "2": "AA"}),
    "citadel05": dict(keys="bsg", gates="123", carry="a", vaults={"2": "AMq", "3": "AA", "4": "BMi"}),
    "hattery01": dict(keys="b", gates="1", vaults={"1": "AMq"}),
    "labs05": dict(keys="bsg", gates="123", vaults={"1": "AMq", "5": "Muz"}),
    "tower01": dict(keys="bsg", gates="123", vaults={"5": "Mvz"}),
}
def gates(name): return PROGRESSION.get(name, {}).get("gates", "")
def vaults(name, stage=3): return {d: v for d, v in PROGRESSION.get(name, {}).get("vaults", {}).items() if stage > 2 or d not in CARRIED}
def carry(name): return PROGRESSION.get(name, {}).get("carry", "")
VAULT_ROOMS = ((5, 4), (4, 4), (5, 3), (4, 3))   # size of a CARRIED vault: along the door wall, away from it; first that fits
VAULT_AT = .5         # wanted position of its door along the main path
VAULT_OFF = 4         # its door is at most this many steps off the path
KEY_BESIDE = 1        # a required key lies exactly this many steps beside the main path: in sight, picked up on purpose
GATE_PACK = 4         # no enemy within this many path steps of a gate
GATE_LEAD = 8         # at least this many path steps from a required key to its gate
GATE_AT = {1: [.66], 3: [.34, .6, .84]}   # wanted gate positions along the main path
GATE_WIDTH = 7        # widest corridor a gate may close

# the b/s/g and 1/2/3 of ROSTER are the locked side rooms of the carved layout; on a map with gates the gate pass
# takes the layout KEYS off again (the required keys replace them) but leaves the vault DOORS locked
# (KEY-PROGRESSION-1-CORRECT-1) and sets the PROGRESSION keys and gate doors on top (wanted() = the finished map)
# exact counts of every non-structural char ('#', '.', 'S', 'X', 't', 'p' are not roster items;
# the campfires of a forest map follow from the FIRE_* rules)
ROSTER = {
    "forest01": dict(W=4, x=1, q=2, M=1),
    "forest02": dict(W=10, R=1, P=1, x=1, q=4, M=2),          # the crossbow lies before the bear (validated)
    "forest03": dict(W=12, P=1, q=4, M=2),
    "forest04": dict(W=10, R=1, P=2, q=4, M=2),
    "forest05": {"W": 12, "R": 2, "P": 2, "q": 5, "b": 1, "1": 2, "d": 1, "m": 1, "A": 2, "M": 3},
    "sewers01": dict(r=6, A=3, q=2, M=1),
    "sewers02": dict(r=8, A=4, q=2, M=1),
    "sewers03": dict(r=10, A=4, q=2, M=1),
    "sewers04": dict(r=12, A=5, q=2, M=2),
    "sewers05": {"r": 12, "Z": 1, "b": 1, "1": 2, "A": 5, "q": 2, "M": 2},
    "labyrinth01": dict(C=5, L=4, A=4, q=2, M=1),
    "labyrinth02": dict(C=6, L=5, A=4, q=2, M=1),
    "labyrinth03": dict(C=6, L=6, A=5, q=2, M=2),
    "labyrinth04": dict(C=5, L=7, A=5, q=2, M=2),
    "labyrinth05": {"C": 5, "L": 6, "Y": 1, "b": 1, "1": 2, "A": 6, "q": 2, "M": 2},
    "citadel01": {"F": 16, "A": 6, "q": 2, "M": 1, "m": 1, "b": 1, "1": 2},
    "citadel02": {"F": 8, "O": 5, "U": 3, "A": 6, "q": 2, "B": 4, "M": 2, "f": 1, "s": 1, "2": 2},
    "citadel03": {"F": 8, "O": 4, "U": 4, "A": 7, "q": 2, "B": 2, "C": 2, "M": 2, "f": 1, "k": 1, "b": 1, "s": 1, "1": 2, "2": 2},
    "citadel04": {"F": 6, "O": 5, "U": 3, "K": 2, "A": 7, "q": 2, "B": 1, "C": 2, "D": 1, "M": 2, "c": 1},
    "citadel05": {"F": 6, "O": 4, "U": 3, "K": 2, "G": 1, "A": 8, "q": 2, "B": 1, "C": 1, "D": 3, "M": 2, "c": 1, "s": 1, "g": 1, "2": 2, "3": 2},
    "hattery01": {"h": 8, "H": 1, "b": 1, "1": 2, "A": 6, "q": 3, "M": 2},
    "labs01": dict(E=6, A=6, q=3, M=1),
    "labs02": dict(E=8, A=6, q=3, M=1),
    "labs03": dict(E=10, A=7, q=3, M=2),
    "labs04": dict(E=12, A=7, q=3, M=2),
    "labs05": {"E": 10, "V": 1, "b": 1, "1": 2, "A": 7, "q": 3, "M": 2},
    "tower01": dict(E=6, T=1, k=1, A=8, q=2, M=1),
}
# ARSENAL-9-1-R2: weapons, ammo, throwables and skeletons added AFTER the ROSTER content of a map, from their
# own random stream: nothing of the ROSTER layout moves. n MORNINGSTAR, e STORM GLOBE, z sulphur (globe ammo),
# v quicksilver flasks (KRUTAL ammo), o TORCH, i FIRE POT, u QUICKSILVER POT, N SKELETON
EXTRAS = {
    "forest03": dict(o=1), "forest05": dict(o=1),
    "sewers02": dict(o=1), "sewers03": dict(i=1, u=1), "sewers04": dict(o=1),
    "labyrinth01": dict(n=1), "labyrinth02": dict(i=1), "labyrinth03": dict(N=1), "labyrinth04": dict(N=2),
    "citadel02": dict(i=1), "citadel04": dict(i=1),
    "hattery01": dict(i=1, u=1),
    "labs01": dict(e=1, z=1), "labs02": dict(z=1), "labs03": dict(z=1, u=1), "labs04": dict(z=1), "labs05": dict(z=1, u=1),
    "tower01": dict(v=2, z=1),
}
def wanted(name, stage=3):
    """counts of the map: stage 0 = ROSTER, 1 = + EXTRAS, 2 = + gates, 3 = + CARRIED keys and their vaults (the finished map)"""
    c = {**ROSTER[name], **(EXTRAS.get(name, {}) if stage else {})}
    if stage >= 2 and gates(name):
        for k in "bsg": c.pop(k, None)                      # the layout vault keys are replaced by the required keys
        for d in gates(name): c[DOORS[d]] = 1; c[d] = c.get(d, 0) + 2   # gate doors on top of any vault doors of the same char
    if stage >= 3:
        for k in carry(name): c[k] = 1
        for d, loot in vaults(name).items():
            if d in CARRIED:
                c[d] = 2
                for k in loot: c[k] = c.get(k, 0) + 1
    return c
# packs in path order; the boss pack is last, in front of the exit
PACKS = {
    "forest01": ["WW", "WW"], "forest02": ["WWW", "WWW", "PWW", "RWW"], "forest03": ["WWW", "WWW", "WWW", "PWWW"],
    "forest04": ["WWW", "WWW", "PWW", "RPWW"], "forest05": ["WWW", "WWW", "PWWW", "RPW", "RWW"],
    "sewers01": ["rr", "rr", "rr"], "sewers02": ["rr", "rrr", "rrr"], "sewers03": ["rr", "rrr", "rr", "rrr"],
    "sewers04": ["rrr", "rrr", "rrr", "rrr"], "sewers05": ["rrr", "rrr", "rrr", "Zrrr"],
    "labyrinth01": ["CC", "LCC", "LLLC"], "labyrinth02": ["CCC", "LL", "CCC", "LLL"], "labyrinth03": ["CCC", "LLL", "CCC", "LLL"],
    "labyrinth04": ["CCC", "LLL", "LCC", "LLL"], "labyrinth05": ["CCC", "LLC", "LC", "YLLL"],
    "citadel01": ["FFF", "FFF", "FFFFF", "FFFFF"], "citadel02": ["FFF", "FOU", "FFOU", "FFOU", "OO"],
    "citadel03": ["FFO", "FFU", "FOU", "FFUO", "FOU"], "citadel04": ["FFO", "FOU", "KFO", "FOU", "KFOU"],
    "citadel05": ["FFO", "FOU", "KFO", "FOU", "GKFU"],
    "hattery01": ["hh", "hhh", "Hhhh"],
    "labs01": ["EE", "EE", "EE"], "labs02": ["EE", "EEE", "EEE"], "labs03": ["EEE", "EEE", "EEEE"], "labs04": ["EEE", "EEE", "EEE", "EEE"],
    "labs05": ["EEE", "EEE", "EE", "VEE"], "tower01": ["EE", "EEE", "TE"],
}
# weapon -> enemies of the same map that must come later on the main path
WEAPON_BEFORE = {"x": "WRP", "m": "PRG", "f": "OUKG", "k": "KGT", "c": "KG", "n": "N", "e": "EV"}

# material zones ("@default Z" / "@zone Z x0 y0 x1 y1" lines after the grid); the engine's MaterialData
# table turns a zone into wall/floor/ceiling materials
DEFAULT_ZONE = {"FOREST": "F", "SEWERS": "S", "LABYRINTH": "L", "CITADEL": "C", "HATTERY": "A", "LABS": "P", "TOWER": "U"}
ZONES = {"F": "FOREST", "K": "FOREST", "R": "FOREST", "H": "FOREST", "V": "FOREST", "S": "SEWERS", "G": "SEWERS", "L": "LABYRINTH",
         "C": "CITADEL", "B": "CITADEL", "A": "HATTERY", "D": "HATTERY", "P": "LABS", "T": "LABS", "U": "TOWER", "O": "TOWER"}
CABIN_MAP = "forest05"

LEVELS = [
    ("forest01", "The Forest Path", "FOREST"), ("forest02", "The Burned Farms", "FOREST"),
    ("forest03", "The Wolf Dens", "FOREST"), ("forest04", "The Patrol Road", "FOREST"),
    ("forest05", "The Hunter's Cabin", "FOREST"),
    ("sewers01", "The Outfall", "SEWERS"), ("sewers02", "The Rats' Warren", "SEWERS"),
    ("sewers03", "The Silver Water", "SEWERS"), ("sewers04", "The Old Drains", "SEWERS"),
    ("sewers05", "The Waste Heap", "SEWERS"),
    ("labyrinth01", "The Foundations", "LABYRINTH"), ("labyrinth02", "The Wells", "LABYRINTH"),
    ("labyrinth03", "The Long Dark", "LABYRINTH"), ("labyrinth04", "The Drowned Vault", "LABYRINTH"),
    ("labyrinth05", "The Lost Standard", "LABYRINTH"),
    ("citadel01", "The Outskirts", "CITADEL"), ("citadel02", "The Smugglers' Cellar", "CITADEL"),
    ("citadel03", "The Outer Rampart", "CITADEL"), ("citadel04", "The Moat Crossing", "CITADEL"),
    ("citadel05", "The Citadel", "CITADEL"),
    ("hattery01", "The Hattery", "HATTERY"),
    ("labs01", "The Undercroft", "LABS"), ("labs02", "The Still Room", "LABS"),
    ("labs03", "The Vivaria", "LABS"), ("labs04", "The Calcination", "LABS"),
    ("labs05", "The Specimen Chamber", "LABS"),
    ("tower01", "Uraniborg", "TOWER"),
]
PROFILE = {n: p for n, _, p in LEVELS}
