"""0.4.0 map specification: rosters (Table F), densities (Table E), ladder (Table J).
ONE source for generate.py and validate.py. Maps are DATA: the game never runs any of this."""

RUN_MAX = 10          # longest straight open run, rows and columns
ENC_BFS = 12          # enemy within this BFS distance of the walk line
SAFE_BFS = 12         # no enemy within this BFS distance of S
CLUSTER_LINK = 5      # two enemies this close (BFS) belong to the same cluster
CLUSTER_MIN, CLUSTER_MAX = 3, 6
AMMO_NEAR_S = 8
AMMO_CAP = 10
TORCH_BFS = 12
TORCH_MIN_CHEB = 4
TORCH_MAX = 30
OVERLAP_MAX = 0.60
EN_MAX = 16
START = (32, 59)

ENEMIES = {
    "FOREST": "WRP", "SEWERS": "rZ", "LABYRINTH": "CLY", "CITADEL": "FOUKG",
    "HATTERY": "hH", "LABS": "EV", "TOWER": "ET",
}
BOSS = {"SEWERS": "Z", "LABYRINTH": "Y", "HATTERY": "H", "LABS": "V", "TOWER": "T"}
WHITELIST = {
    "FOREST": "#.SWRPMAb1pwxqmt",
    "SEWERS": "#.SrZMAqtb1",
    "LABYRINTH": "#.SCLYMAqtb1",
    "CITADEL": "#.SFOUKGMABCDymfkcbsg123tq",
    "HATTERY": "#.ShHMAqtb1",
    "LABS": "#.SEVMAqtb1p",
    "TOWER": "#.SETkMAqtw",
}
DENSITY = {
    "FOREST": (0.18, 0.23), "SEWERS": (0.26, 0.34), "LABYRINTH": (0.30, 0.40),
    "CITADEL": None,                      # geometry as shipped
    "HATTERY": (0.24, 0.30), "LABS": (0.24, 0.30), "TOWER": (0.20, 0.26),
}
KEYCHAIN = ("forest05", "sewers05", "labyrinth05", "hattery01", "labs05")

# exact counts of every non-structural char ('#', '.', 't' are not roster items)
ROSTER = {
    "forest01": dict(W=4, x=1, q=2, M=1, p=1),
    "forest02": dict(W=10, R=1, P=1, q=4, M=2, p=2),
    "forest03": dict(W=12, P=1, q=4, M=2, p=1),
    "forest04": dict(W=10, R=1, P=2, q=4, M=2, p=1),
    "forest05": {"W": 12, "R": 2, "P": 2, "q": 5, "b": 1, "1": 2, "w": 1, "m": 1, "A": 2, "M": 3, "p": 1},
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
    "hattery01": {"h": 8, "H": 1, "b": 1, "1": 2, "A": 6, "q": 3, "M": 2},
    "labs01": dict(E=6, A=6, q=3, M=1),
    "labs02": dict(E=8, A=6, q=3, M=1),
    "labs03": dict(E=10, A=7, q=3, M=2),
    "labs04": dict(E=12, A=7, q=3, M=2),
    "labs05": {"E": 10, "V": 1, "b": 1, "1": 2, "A": 7, "q": 3, "M": 2},
    "tower01": dict(E=6, T=1, k=1, A=8, q=2, M=1),
}
# citadel01-05: shipped F/O/U/K mix scaled to 16 (largest remainder); G only on citadel05
CITADEL_ENEMIES = {
    "citadel01": dict(F=16), "citadel02": dict(F=8, O=5, U=3), "citadel03": dict(F=8, O=4, U=4),
    "citadel04": dict(F=6, O=5, U=3, K=2), "citadel05": dict(F=6, O=4, U=3, K=2, G=1),
}
CITADEL_AMMO = {"citadel01": 8, "citadel02": 8, "citadel03": 9, "citadel04": 9, "citadel05": 10}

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
