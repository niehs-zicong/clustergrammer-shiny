# Interactive clustered heatmaps for DNT-DIVER (prototype)

One Shiny app to try **three libraries (3 cases)** for making the DNT-DIVER
*Integrative Analysis* heatmap interactive.

The original `dnt-diver` repo is not modified.

## Open issues

| # | Title | By |
|---|---|---|
| [#1](https://github.com/niehs-zicong/clustergrammer-shiny/issues/1) | Clustergrammer options | @SkylarMarvel |
| [#2](https://github.com/niehs-zicong/clustergrammer-shiny/issues/2) | InteractiveComplexHeatmap options | @SkylarMarvel |
| [#3](https://github.com/niehs-zicong/clustergrammer-shiny/issues/3) | Tracking: open issues #1 and #2 | @niehs-zicong |

GitHub may hide #1/#2 from the issue list for now (a GitHub Support request is
open); use the direct links above or the pinned issues on the Issues page.

## Quick start

```sh
cd ~/Documents/dntdiver/clustergrammer-shiny
Rscript -e 'shiny::runApp(launch.browser=TRUE, port=8888)'
```

The browser opens at **http://127.0.0.1:8888**. Press **Ctrl+C** to stop.
(First time on a new computer: run `Rscript install_packages.R` once before.)

### The 3 cases (3 libraries)

| Case | Library | Source | What it gives |
|---|---|---|---|
| **A** | **Clustergrammer** (1st choice) | JavaScript (D3), [github.com/MaayanLab/clustergrammer](https://github.com/MaayanLab/clustergrammer) – bundled in `cgshiny/` | Animated interactive heatmap: reorder, dendrogram slider, search, crop |
| **B** | **heatmaply** (2nd choice) | R package, [CRAN](https://cran.r-project.org/package=heatmaply) | plotly heatmap: hover, zoom, dendrograms, side colour bars |
| **C** | **InteractiveComplexHeatmap** | R package, [Bioconductor](https://bioconductor.org/packages/InteractiveComplexHeatmap/) | DNT-DIVER's current ComplexHeatmap made interactive: click, brush → sub-heatmap |

All three are in **one app** (`app.R`) with **3 library tabs + About**
(tab labels shorten InteractiveComplexHeatmap to "ComplexHeatmap"):

| # | Tab | Sub-tabs |
|---|---|---|
| 1 | **Clustergrammer** – app opens here | DNT data · Example data |
| 2 | **heatmaply** | DNT data · Example data |
| 3 | **ComplexHeatmap** | DNT data · Example data |
| 4 | About | instructions + comparison table |

Each **DNT data** sub-tab has its own **Data switch**:

* **Light** (default) – a small, fixed Pilot subset (40 compounds × 40
  endpoints): instant, easy to read, safe to share.
* **Full** – the full DNT data chosen in the sidebar.

The switch is per tab, so you can e.g. show Light in Clustergrammer and Full in
heatmaply. The **sidebar** settings (Model, Metric, Endpoint grouping,
Clustering / display) apply to **both** Light and Full after **Plot**; Stage,
Compound groups and Endpoint groups apply to Full only.

| Library | DNT data – Light | DNT data – Full | Example data |
|---|---|---|---|
| A. Clustergrammer | Pilot 40 × 40 | DNT compounds × endpoints (sidebar) | Clustergrammer example: 38 genes × 29 cell lines (`rc_two_cats.txt`) |
| B. heatmaply | Pilot 40 × 40 | DNT compounds × endpoints (sidebar) | R built-in `mtcars` |
| C. InteractiveComplexHeatmap | Pilot 40 × 40 | DNT compounds × endpoints, same as DNT-DIVER today (sidebar) | random 30 × 20 matrix in 3 groups |

**Data files**

| File | What | In git? |
|---|---|---|
| `data/pf_data.rds` | full DNT-DIVER data (all stages, 308 × 188; includes internal Phase 1/2 results) | **no** – copy it: `cp ../dnt-diver/data/pf_data.rds data/` |
| `data/pf_data_light.rds` | light subset: Pilot stage, 40 × 40, plus the fits of their cytotoxicity reference endpoints for the curve popover (built by `data-raw/make_light_data.R`) | yes |
| `data/rc_two_cats.txt` | Clustergrammer example | yes |

If `data/pf_data.rds` is missing, the app still starts with Light data only;
the **Full** option of the switch is greyed out.

---

## 1. Start the app

### One-time setup (new computer only)

Installs the extra packages into this folder's `rlib/` (not your global R library).

**In the terminal:**

```sh
cd ~/Documents/dntdiver/clustergrammer-shiny
Rscript install_packages.R
```

**Or in R / RStudio console:**

```r
setwd("~/Documents/dntdiver/clustergrammer-shiny")
source("install_packages.R")
```

### Run the app – option 1: in the terminal

```sh
cd ~/Documents/dntdiver/clustergrammer-shiny
Rscript -e 'shiny::runApp(launch.browser=TRUE, port=8888)'
```

* The browser opens (otherwise go to **http://127.0.0.1:8888**).
* **Ctrl+C** in the terminal stops the app.

### Run the app – option 2: in R / RStudio

In the R console (R, or the RStudio *Console* pane):

```r
setwd("~/Documents/dntdiver/clustergrammer-shiny")
shiny::runApp(launch.browser = TRUE, port = 8888)
```

* Or in RStudio: open `app.R` and click **Run App**.
* **Esc** (RStudio) or **Ctrl+C** (R in a terminal) stops the app.

> Terminal commands go in the terminal (zsh), R commands go in the R console.
> Typing `shiny::runApp(...)` directly in the terminal gives
> `zsh: number expected`.

### Which command? (start the app vs run the tests)

| | Start the app | Run the automated tests |
|---|---|---|
| Terminal | `Rscript -e 'shiny::runApp(launch.browser=TRUE, port=8888)'` | `Rscript --vanilla tests/test_cg_network.R` |
| What it does | starts the app in your browser | checks the code |
| You see | `Listening on http://127.0.0.1:8888` | `ok …` lines, then `ALL TESTS PASSED` |
| Stops | when you press Ctrl+C | by itself (~1 min) |

* `R -e "shiny::runApp(port = 8888)"` also starts the app, but prints more
  and does not open the browser – go to http://127.0.0.1:8888 yourself.
* `--vanilla` = clean R session (ignores personal `.Rprofile`); used for tests
  so results are the same on any computer.
* Always `cd ~/Documents/dntdiver/clustergrammer-shiny` first.

### Run only one case (optional)

The single app above is all you need. To look at one library alone, the
development apps in `apps/` also work:

| Case | Terminal | R console (after `setwd(...)` above) |
|---|---|---|
| A – example | `Rscript -e 'shiny::runApp("apps/app_01_example.R", launch.browser=TRUE, port=8888)'` | `shiny::runApp("apps/app_01_example.R")` |
| A – DNT | `Rscript -e 'shiny::runApp("apps/app_02_dnt.R", launch.browser=TRUE, port=8888)'` | `shiny::runApp("apps/app_02_dnt.R")` |
| B – example | `Rscript -e 'shiny::runApp("apps/example_heatmaply.R", launch.browser=TRUE, port=8888)'` | `shiny::runApp("apps/example_heatmaply.R")` |
| B – DNT | `Rscript -e 'shiny::runApp("apps/app_03_heatmaply.R", launch.browser=TRUE, port=8888)'` | `shiny::runApp("apps/app_03_heatmaply.R")` |
| C – example | `Rscript -e 'shiny::runApp("apps/example_ich.R", launch.browser=TRUE, port=8888)'` | `shiny::runApp("apps/example_ich.R")` |
| C – DNT | `Rscript -e 'shiny::runApp("apps/app_04_ich.R", launch.browser=TRUE, port=8888)'` | `shiny::runApp("apps/app_04_ich.R")` |

---

## 2. How to use it

```
[Clustergrammer] [heatmaply] [ComplexHeatmap] [About]
   [DNT data] [Example data]
   Data: (•) Light – Pilot 40×40   ( ) Full – sidebar selection     ← per tab
Left sidebar → settings → click [Plot]   (applies to Light and Full)
```

1. The app opens on **Clustergrammer → DNT data → Light** – the light dataset
   (Pilot, 40 × 40) shows immediately.
2. Switch tabs to compare the libraries. Each tab's **Data** switch is
   independent (Light in one tab, Full in another is fine).
3. **Sidebar**: choose **Model, Metric, Endpoint grouping** (and under
   *Clustering / display*), then click **Plot** – applies to Light and Full.
   **Stage, Compound groups, Endpoint groups** only change Full (starts with 3
   compound groups: Drug, PFAS, Flame Retardant).
4. **Example data** sub-tab: the library's own small demo; the sidebar does not
   affect it.
5. **About** tab: short instructions and a comparison table.

Colours in the DNT tabs: **grey = not tested**, **white = tested but not significant**.

---

## 3. What to test

### Data switch (each tab)

- [ ] App opens on Clustergrammer with **Light** – heatmap appears immediately (40 × 40)
- [ ] Switch to **Full** → the sidebar selection is shown; back to **Light** → 40 × 40 again
- [ ] Switch is per tab: Light in Clustergrammer, Full in heatmaply → each keeps its own
- [ ] Change **Metric** / **Model** / **Endpoint grouping** in the sidebar + **Plot**
      → Light and Full both update
- [ ] Compare the three tabs on Light – same data, three libraries

### Clustergrammer

**DNT data**
- [ ] Red tiles; **darker red = lower BMC** (more potent)
- [ ] Hover a tile → compound, CASRN, endpoint, status, BMC
- [ ] Click a dendrogram block → compound names in the box below
- [ ] Scroll to zoom, double-click to reset
- [ ] Left Clustergrammer sidebar: reorder buttons, dendrogram slider, search
- [ ] **Tile size** (issue #1): *14 px* (default, ≈ DNT-DIVER's 5 mm) gives square
      tiles; *10 / 20 px* change the size; *Fit to window* = old behaviour.
      Large selections scroll inside the frame
- [ ] **Animations** (issue #1): on for Light, off for Full (switches with the
      Data switch; tick/untick by hand). Off → reorder, dendrogram slider and crop
      update instantly (no 1–2.5 s slide)

**Example data**
- [ ] Change Distance / Linkage / Order → heatmap rebuilds
- [ ] Clicks show in *"Events sent back to Shiny"*

### heatmaply

**DNT data**
- [ ] Real DNT colours: red = low BMC, blue = high BMC
- [ ] Hover → compound, endpoint, status, BMC + unit
- [ ] Drag a box to zoom, double-click to reset; camera icon saves a PNG

**Example data** (mtcars)
- [ ] *Row clusters* slider → dendrogram branches recolour

### ComplexHeatmap (InteractiveComplexHeatmap)

**DNT data**
- [ ] Looks like the current DNT-DIVER heatmap (group gaps, legends); large → scroll
- [ ] **Click a cell → popover at the cursor** (issue #5): compound, endpoint,
      status, BMC **and the dose-response curve** of the cell together with
      **all its cytotoxicity reference endpoints** (different colours; solid =
      CurveP, dashed = Hill, dotted = BMR, tick = BMC; sidebar model drawn
      thicker). × closes it; it stays inside the window
- [ ] Not tested cell → "Not tested - no curve"; endpoint without reference →
      only its own curve ("no cytotoxicity reference")
- [ ] Untick *Dose-response curve …* → text only
- [ ] Drag over an area → zoomed sub-heatmap + table on the right
- [ ] Display options (issues #1, #2):
  - *Tile size* 3 / 4 / 5 / 6 mm (5 mm = DNT-DIVER)
  - *Show cell info on*: **Click**, **Hover** (rest the mouse on a cell) or
    **Double-click**
  - *Cell info as*: **Popover at cursor** (default) or **Box above heatmap**
  - *Sub-heatmap (brush) panel*: **Right**, **Below** or **Off**

**Example data**
- [ ] Click a cell → value shown
- [ ] Drag → sub-heatmap

### Sidebar settings to try (click **Plot** after each)
- [ ] More compound groups (Full only; all groups = slower, especially heatmaply and ComplexHeatmap)
- [ ] **Hill** + **Selectivity Ratio** → colours change
- [ ] **Key Process** grouping → KNDP / e-KNDP colour bars
- [ ] *Clustering / display* → untick *Split compounds by group* → gaps disappear in ComplexHeatmap

---

## 4. Optional: automated tests

**Terminal:**

```sh
cd ~/Documents/dntdiver/clustergrammer-shiny
Rscript --vanilla tests/test_cg_network.R
```

**R console:**

```r
setwd("~/Documents/dntdiver/clustergrammer-shiny")
source("tests/test_cg_network.R")
```

Last line should be `ALL TESTS PASSED` (50 checks; without `data/pf_data.rds` the full-data checks run on the light data).

---

## 5. While testing, note for Jui-Hua

* Which **look** she prefers
* Does the real **DNT colour scale** matter? (Clustergrammer only uses red intensity)
* Do **group gaps** matter? (only ComplexHeatmap keeps them)
* Which **interactions** are useful – Clustergrammer: reorder / dendrogram /
  search; heatmaply: zoom / hover; ComplexHeatmap: click / drag-for-sub-heatmap
* **Speed** with a few groups vs all groups

| | Clustergrammer | heatmaply | InteractiveComplexHeatmap |
|---|---|---|---|
| Look | D3, animated, own sidebar | plotly | same as current DNT-DIVER |
| Colour scale | red/blue intensity only | real DNT scale | real DNT scale |
| Group gaps (splits) | no | no | **yes** |
| Dendrogram | interactive (slider, click cluster) | static, zoomable | no |
| Reorder in browser | cluster / rank / variance / alpha | no | no |
| Zoom | scroll | drag box | brush → sub-heatmap + table |
| Search | yes | no | yes |
| All data (308 × 188) | fast | heavy in browser | very large image (scroll) |
| Extra dependency | bundled JS (old D3 v3, isolated) | heatmaply (CRAN) | InteractiveComplexHeatmap (Bioconductor) |
| Licence | unclear (MIT vs CC BY-NC-SA files) | GPL-2/3 | MIT |

---

## 6. If something goes wrong

| Problem | Fix |
|---|---|
| `zsh: number expected` | You typed R code in the terminal – use the `Rscript -e '...'` line |
| `Port 8888 is already in use` / `createTcpServer: address already in use` / `Failed to create server` | The app (or another program) is already running on port 8888. Ctrl+C in that terminal, **or** stop whatever uses the port: `lsof -ti tcp:8888 \| xargs kill` – **or** use another port: `port=8889` |
| A tab says a package "is not installed" | `Rscript install_packages.R` |
| `cannot open file 'R/...'` | Wrong folder – terminal: run the `cd ...` line first; R: run the `setwd(...)` line first |
| R console seems "stuck" | The app is running – press Esc (RStudio) or Ctrl+C to stop it |
| Blank / slow heatmap | Wait, select fewer compound groups, or press Cmd+Opt+I → Console for red errors |
| `package … was built under R version …` | Harmless warning |
| Note *"data/pf_data.rds not found"* | Full data missing (not in git) – `cp ../dnt-diver/data/pf_data.rds data/`; until then only Light is available (Full greyed out) |

---

## 7. For developers

**Requirements:** R ≥ 4.5 (tested 4.6.1). Base packages (already used by
DNT-DIVER):

```sh
Rscript -e 'install.packages(c("shiny","bslib","dplyr","tidyr","stringr","scales","jsonlite","htmltools","plotly"))'
```

Extra packages (`heatmaply`, `ComplexHeatmap`, `InteractiveComplexHeatmap`) are
installed by `install_packages.R` into `rlib/`; `R/setup.R` adds `rlib/` to the
library path. Clustergrammer needs no R package (its JavaScript is in `cgshiny/`).

DNT data: `data/pf_data.rds` is a copy of `dnt-diver/data/pf_data.rds` (not in
git, see `.gitignore`). `data/pf_data_light.rds` is rebuilt from it with
`Rscript data-raw/make_light_data.R`.

**Layout**

```
app.R                     the app (3 library tabs with Light/Full switch, About)
README.md                 this file
NOTES.md                  technical notes, data mapping, DNT-DIVER integration, limitations
install_packages.R        one-time install into rlib/
R/
  setup.R, load_all.R     package library + loading
  dnt_data.R              DNT data (shared matrix, colours, Clustergrammer payload)
  dnt_inputs.R            sidebar
  examples.R              example-data heatmaps (Example data sub-tabs)
  cg_network.R, cg_widget.R, cg_module.R   Clustergrammer in R/Shiny (generic)
  hm_heatmaply.R          heatmaply for DNT data
  hm_ich.R                InteractiveComplexHeatmap for DNT data
  dnt_curve.R             dose-response curves for the ComplexHeatmap popover
  dnt_heatmap_functions.R copy of DNT-DIVER's heatmap code (used by C)
cgshiny/                  Clustergrammer web files (JS/CSS, iframe page)
apps/                     single-library apps used during development (optional)
integration/              tested patch adding Clustergrammer to dnt-diver
data/                     rc_two_cats.txt (Clustergrammer example), pf_data.rds (full DNT, not in git),
                          pf_data_light.rds (light Pilot subset)
data-raw/make_light_data.R  builds pf_data_light.rds from pf_data.rds
.gitignore                excludes rlib/, data/pf_data.rds, IDE/session files
ref/                      Clustergrammer reference output (for tests)
tests/test_cg_network.R   automated tests
rlib/                     project R library (created by install_packages.R, not in git)
```

**Single-library apps:** see *Run only one case* in section 1.

Technical details (design, data mapping, integration into DNT-DIVER,
limitations): see [`NOTES.md`](NOTES.md).
