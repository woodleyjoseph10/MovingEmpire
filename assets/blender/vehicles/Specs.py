"""Measures of the box trucks (meanings: StarterTruck.py) and their origin, for Fleet.py and Trucks.py."""

MEDIUM = {
    "OUT": 3.66,
    "yF": 10.85,
    "yCB": 5.6,
    "yBF": 5.3,
    "yR": -11.0,
    "zF": 2.4,
    "zCR": 9.0,
    "zWB": 4.7,
    "zWT": 8.4,
    "zBR": 10.6,
    "R": 1.65,
    "WW": 1.0,
    "WX": 3.25,
    "front_axles": [8.0],
    "rear_axles": [-7.0],
    "dual": True,
}

LARGE = {
    "OUT": 3.91,
    "yF": 14.85,
    "yCB": 8.3,
    "yBF": 8.0,
    "yR": -15.0,
    "zF": 2.6,
    "zCR": 10.0,
    "zWB": 5.0,
    "zWT": 9.2,
    "zBR": 12.2,
    "R": 1.8,
    "WW": 1.05,
    "WX": 3.45,
    "front_axles": [11.4],
    "rear_axles": [-8.0, -11.9],
    "dual": True,
}


def recentre(obj):
    """Moves the mesh so the origin is at the bottom centre of its footprint (wheels/hubs included)."""
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    for v in obj.data.vertices:
        v.co.x -= cx
        v.co.y -= cy
