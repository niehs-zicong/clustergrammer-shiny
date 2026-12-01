# Interactive clustered heatmaps for DNT-DIVER (prototype)

One Shiny app to try **three libraries (3 cases)** for making the DNT-DIVER
*Integrative Analysis* heatmap interactive.

The original `dnt-diver` repo is not modified.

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

All three are in **one app** (`app.R`), one tab per case. Each tab has a
**DNT data** sub-tab (real DNT-DIVER data) and an **Example data** sub-tab
(the library's own small demo):

| Case | DNT data | Example data |
|---|---|---|
| A. Clustergrammer | DNT compounds × endpoints | Clustergrammer example: 38 genes × 29 cell lines (`rc_two_cats.txt`) |
| B. heatmaply | DNT compounds × endpoints | R built-in `mtcars` |
| C. InteractiveComplexHeatmap | DNT compounds × endpoints (same as DNT-DIVER today) | random 30 × 20 matrix in 3 groups |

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
[A. Clustergrammer] [B. heatmaply] [C. InteractiveComplexHeatmap] [About]
      [DNT data] [Example data]
Left sidebar → choose data → click [Plot]
```

1. The app opens on **A → DNT data** with 3 compound groups (Drug, PFAS, Flame
   Retardant) so it loads fast.
2. In the sidebar choose **Stage, Compound groups, Endpoint grouping, Model,
   Metric**, then click **Plot**.
3. Click the top tabs **A / B / C** to compare – all three **DNT data** tabs
   show the same selection.
4. **Example data** (inside each tab) is the library's own small demo; the
   sidebar does not affect it.
5. **About** tab: short instructions and a comparison table.

Colours in the DNT tabs: **grey = not tested**, **white = tested but not significant**.

---

## 3. What to test

### A. Clustergrammer

**DNT data**
- [ ] Red tiles; **darker red = lower BMC** (more potent)
- [ ] Hover a tile → compound, CASRN, endpoint, status, BMC
- [ ] Scroll to zoom, double-click to reset
- [ ] Left Clustergrammer sidebar: reorder buttons, dendrogram slider, search
- [ ] Click a grey dendrogram block → compound names appear in the box below

**Example data**
- [ ] Change Distance / Linkage / Order → heatmap rebuilds
- [ ] Clicks show in *"Events sent back to Shiny"*

### B. heatmaply

**DNT data**
- [ ] Real DNT colours: red = low BMC, blue = high BMC
- [ ] Hover → compound, endpoint, status, BMC + unit
- [ ] Drag a box to zoom, double-click to reset; camera icon saves a PNG

**Example data** (mtcars)
- [ ] *Row clusters* slider → dendrogram branches recolour

### C. InteractiveComplexHeatmap

**DNT data**
- [ ] Looks like the current DNT-DIVER heatmap (group gaps, legends); large → scroll
- [ ] Click a cell → grey box above shows compound, endpoint, status, BMC
- [ ] Drag over an area → zoomed sub-heatmap + table on the right

**Example data**
- [ ] Click a cell → value shown
- [ ] Drag → sub-heatmap

### Sidebar settings to try (click **Plot** after each)
- [ ] More compound groups (all groups = slower, especially B and C)
- [ ] **Hill** + **Selectivity Ratio** → colours change
- [ ] **Key Process** grouping → KNDP / e-KNDP colour bars
- [ ] *Clustering / display* → untick *Split compounds by group* → gaps disappear in C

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

Last line should be `ALL TESTS PASSED` (42 checks).

---

## 5. While testing, note for Jui-Hua

* Which **look** she prefers
* Does the real **DNT colour scale** matter? (A only uses red intensity)
* Do **group gaps** matter? (only C keeps them)
* Which **interactions** are useful – A: reorder / dendrogram / search;
  B: zoom / hover; C: click / drag-for-sub-heatmap
* **Speed** with a few groups vs all groups

| | A. Clustergrammer | B. heatmaply | C. InteractiveComplexHeatmap |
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

DNT data: `data/pf_data.rds` is a copy of `dnt-diver/data/pf_data.rds`.

**Layout**

```
app.R                     the app (tabs A / B / C / About)
README.md                 this file
NOTES.md                  technical notes, data mapping, DNT-DIVER integration, limitations
install_packages.R        one-time install into rlib/
R/
  setup.R, load_all.R     package library + loading
  dnt_data.R              DNT data (shared matrix, colours, Clustergrammer payload)
  dnt_inputs.R            sidebar
  examples.R              example-data heatmaps for A / B / C
  cg_network.R, cg_widget.R, cg_module.R   Clustergrammer in R/Shiny (generic)
  hm_heatmaply.R          heatmaply for DNT data
  hm_ich.R                InteractiveComplexHeatmap for DNT data
  dnt_heatmap_functions.R copy of DNT-DIVER's heatmap code (used by C)
cgshiny/                  Clustergrammer web files (JS/CSS, iframe page)
apps/                     single-library apps used during development (optional)
integration/              tested patch adding Clustergrammer to dnt-diver
data/                     rc_two_cats.txt (Clustergrammer example), pf_data.rds (DNT)
ref/                      Clustergrammer reference output (for tests)
tests/test_cg_network.R   automated tests
rlib/                     project R library (created by install_packages.R)
```

**Single-library apps:** see *Run only one case* in section 1.

Technical details (design, data mapping, integration into DNT-DIVER,
limitations): see [`NOTES.md`](NOTES.md).
