# Simulations of the two papers

Open `index.html` in a browser (it loads three.js from a CDN). Four flights in 3D, with the numbers beside them:

| Flight | Paper | What it shows |
|---|---|---|
| CoP-SOCP and SCvx (`inair.json`) | Algorithm | In-air case 7, where both planners land furthest from the center: 4 cm against 26 cm. |
| Slow computer (`slow_hop.json`) | Algorithm | Pad hop case 5 with every solver time multiplied by 4. SCvx touches down at 1.0 m/s and 6 deg, outside the paper's limits. |
| Mirrored landings (`witness.json`) | Impossibility, Fig. 1 | Two landings, and their average, which needs less than the minimum thrust. |
| Hop ring (`hop_ring.json`) | Impossibility, hop-ring figure | Launched at 6.44 m/s: landings 2 m away on every side, none found on the launch point. |

To make the flights again, on an idle machine because the solvers' real run times are part of the first two:

```bash
cd solver && OMP_NUM_THREADS=1 .venv/bin/python scripts/export_replays.py
```

The script compares the closed-loop flights with the paper's tables and stops if they differ. The page is built by
the viewer in the `lander` repository, from a checkout of it next to this one:

```bash
python3 ../../lander/sim/viewer/build.py scenes.json -o index.html
```

`scenes.json` holds the titles and text on the page.
