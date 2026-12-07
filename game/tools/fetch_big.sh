#!/bin/bash
cd /home/user/Doubao/chats/38454337479053314/game
fetch_city() {
  local name=$1 s=$2 w=$3 n=$4 e=$5
  cat > /tmp/q_$name.txt <<EOF
[out:json][timeout:120];
(
 way["building"]($s,$w,$n,$e);
 way["highway"]($s,$w,$n,$e);
 way["waterway"]($s,$w,$n,$e);
 way["natural"="water"]($s,$w,$n,$e);
);
out geom;
EOF
  for i in 1 2 3 4 5 6; do
    curl -s -m 150 --compressed -X POST "https://overpass.osm.ch/api/interpreter" --data-urlencode data@/tmp/q_$name.txt -o maps/$name.json
    if python3 -c "import json;json.load(open('maps/$name.json'))" 2>/dev/null; then echo "$name OK try $i"; break; fi
    echo "$name retry $i"
  done
}
fetch_city zurich 47.3669 8.5265 47.3869 8.5559
fetch_city geneva 46.1944 6.1285 46.2144 6.1579
fetch_city basel 47.5496 7.5739 47.5696 7.6033
fetch_city bern 46.9380 7.4327 46.9580 7.4621
echo ALLDONE
