import json, math, os, sys, time, urllib.parse, urllib.request

UA = "DeadBlockMapBuilder/1.0 (contact: dev@deadblock.local)"
ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
]

AREAS = {
    # id: (name, center_lat, center_lon, half_lat_deg, half_lon_deg)
    "xian_bell": ("西安 · 钟楼老城", 34.2595, 108.9470, 0.0048, 0.0056),
    "fengxiang": ("宝鸡 · 凤翔城区", 34.5217, 107.3900, 0.0048, 0.0056),
}

def query(bbox):
    s, w, n, e = bbox
    q = f"""[out:json][timeout:180];
(
  way["building"]({s},{w},{n},{e});
  way["highway"~"^(motorway|trunk|primary|secondary|tertiary|residential|unclassified|living_street|pedestrian|service)$"]({s},{w},{n},{e});
  way["waterway"~"^(river|canal|stream)$"]({s},{w},{n},{e});
  way["natural"="water"]({s},{w},{n},{e});
  way["landuse"~"^(grass|forest|meadow|village_green)$"]({s},{w},{n},{e});
  way["leisure"~"^(park|garden|pitch)$"]({s},{w},{n},{e});
  way["place"="square"]({s},{w},{n},{e});
);
out body geom;"""
    data = urllib.parse.urlencode({"data": q}).encode()
    last = None
    for ep in ENDPOINTS:
        for attempt in range(3):
            try:
                req = urllib.request.Request(ep, data=data, headers={"User-Agent": UA, "Accept": "application/json"})
                with urllib.request.urlopen(req, timeout=200) as r:
                    return json.loads(r.read().decode("utf-8"))
            except Exception as ex:
                last = ex
                time.sleep(3 + attempt * 4)
    raise RuntimeError(f"overpass failed: {last}")

def rings_of(el):
    g = el.get("geometry")
    if not g or len(g) < 3:
        return None
    pts = [(p["lat"], p["lon"]) for p in g]
    if pts[0] == pts[-1]:
        pts = pts[:-1]
    if len(pts) < 3:
        return None
    return pts

def main():
    outdir = os.path.join(os.path.dirname(__file__), "raw")
    os.makedirs(outdir, exist_ok=True)
    for aid, (name, clat, clon, hlat, hlon) in AREAS.items():
        bbox = (clat - hlat, clon - hlon, clat + hlat, clon + hlon)
        print("fetch", aid, bbox, flush=True)
        js = query(bbox)
        path = os.path.join(outdir, aid + ".osm.json")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(js, f)
        print("  elements:", len(js.get("elements", [])), "->", path, flush=True)
        time.sleep(2)

if __name__ == "__main__":
    main()
