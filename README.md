
<!-- README.md is generated from README.Rmd. Please edit that file -->

# `prism`

[![CRAN_Status_Badge](https://www.r-pkg.org/badges/version/prism)](https://cran.r-project.org/package=prism)
[![R build
status](https://github.com/ropensci/prism/workflows/R-CMD-check/badge.svg)](https://github.com/ropensci/prism/actions)
[![codecov.io](https://codecov.io/github/ropensci/prism/coverage.svg?branch=master)](https://app.codecov.io/github/ropensci/prism?branch=master)

This package allows users to access and visualize data from the [Oregon
State PRISM project](https://prism.nacse.org). Data are all in the form
of gridded rasters for the continental US at 4 different temporal
scales: daily, monthly, annual, and 30-year normals. Please see their
webpage for a full description of the data products, or [see their
overview](https://www.prism.oregonstate.edu/documents/PRISM_datasets.pdf).

## Installation

prism is available on CRAN:

``` r
install.packages("prism")
```

Or the development version can be installed from GitHub with devtools:

``` r
# install.packages("devtools")
library(devtools)
install_github("ropensci/prism")
```

## Quickstart

The overall work flow in the prism package is (links go to details on
this page):

1.  [Set the PRISM data download directory](#downloading-data), i.e.,
    the folder on your computer that prism data will be saved to, the
    format you want to save the data in, and the default treatment of
    the download zip files. This is now referred to as the “prism
    archive”. `prism_acrhive_setup()` guides through setting all 3
    parameters.
2.  [Download prism data to the archive:](#download-30-year-normal-data)
    `get_prism_*()`. Each folder, or variable, timestep, day/month/year
    is stored in a single folder in the archive and referred to as prism
    data (`pd`).
3.  [Interact with the prism
    archive:](#interact-with-the-archive-and-prism-data)
    `prism_archive_*()`. Or interact with the prism data: `pd_*()`.
4.  [Update/maintain the prism archive:](#maintain-the-archive)
    `pd_check_versions()`, `prism_archive_update()`.

The remainder of this README provides examples following this work flow.

## prism data and parameters

Data are available in 4 different temporal scales as mentioned above. At
each temporal scale, there are up to 11 different parameters/variables
available. Keep in mind these are modeled parameters, not measured.
Please see the [full
description](https://www.prism.oregonstate.edu/documents/PRISM_datasets.pdf)
for how they are calculated.

| Parameter name | Description                          |
|:---------------|:-------------------------------------|
| *tmean*        | Mean temperature                     |
| *tmax*         | Maximum temperature                  |
| *tmin*         | Minimum temperature                  |
| *tdmean*       | Mean dew point temperature           |
| *ppt*          | Total precipitation (rain and snow)  |
| *vpdmin*       | Daily minimum vapor pressure deficit |
| *vpdmax*       | Daily maximum vapor pressure deficit |
| *solclear*     | Solar radiation (clear sky)          |
| *solslope*     | Solar radiation (sloped)             |
| *soltotal*     | Solar radiation (total)              |
| *soltrans*     | Cloud transmittance                  |

### Data availability

**Normals (4km or 800m resolution) based on 1991-2020 average:**

<span style="color:red; font-weight:bold;">Important:</span>. Normals
are only available in GeoTiff format, while all other data are available
in GeoTiff, NetCDF, or bil format. `get_prism_normals()` functions only
download the data in GeoTiff format. All other functions *should* work
with all formats.

| Variable   | Annual | Monthly | Daily |
|:-----------|:-------|:--------|:------|
| *tmean*    | X      | X       | X     |
| *tmax*     | X      | X       | X     |
| *tmin*     | X      | X       | X     |
| *tdmean*   | X      | X       | X     |
| *ppt*      | X      | X       | X     |
| *vpdmin*   | X      | X       | X     |
| *vpdmax*   | X      | X       | X     |
| *solclear* | 800m   | 800m    |       |
| *solslope* | 800m   | 800m    |       |
| *soltotal* | 800m   | 800m    |       |
| *soltrans* | 800m   | 800m    |       |

**Daily, monthly, and annual data:**

| Variable | Annual (1895-present) | Monthly (1895-present) | Daily (1981-present) |
|:---|:---|:---|:---|
| *tmean* | X | X | X |
| *tmax* | X | X | X |
| *tmin* | X | X | X |
| *tdmean* | X | X | X |
| *ppt* | X | X | X |
| *vpdmin* | X | X | X |
| *vpdmax* | X | X | X |
| *solclear* |  |  |  |
| *solslope* | X | X | X |
| *soltotal* | X | X | X |
| *soltrans* |  |  |  |

## Downloading data

Before downloading any data, set the directory that the prism data will
be saved to:

``` r
library(prism)
prism_archive_setup(path = "~/prismtmp", format = "geotiff", keepZip = FALSE)

# or you can set each in seperate commands
prism_set_dl_dir("~/prismtmp")
prism_set_format("geotiff")
prism_set_keepZip(FALSE)
```

Then next time you work with the archive, set the download directory,
and the other parameters will be loaded from the configuration file.

``` r
library(prism)
prism_set_dl_dir("~/prismtmp")
#> Loaded PRISM archive configuration from ~/prismtmp/prism_archive.config (format = 'geotiff', keepZip = FALSE)
```

`prism_archive_setup()` can be called with no arguments, and the user
will be prompted to interactively set the download directory, format,
and keepZip.

This is now referred to as the “prism archive”. The `prism_archive_*()`
functions allow the user to search through the archive. The prism
archive contains “prism data”. The prism data are referred to by their
folder names, even though the “real” data are the .bil, .txt, and other
files that exist in the folder. The prism data (`pd`) can be accessed
using the `pd_*()` functions.

### Download 30-year normal data

Normals are based on the latest 30-year period; currently 1991 - 2020.
Normals can be downloaded in two resolutions, 4km and 800m, and a
resolution must be specified. They can be downloaded for a given day,
month, vector of days/months, or annual averages for all 30 years.

``` r
# Download March 14 30-year average precip. Note the year is ignored
get_prism_normals('ppt', '4km', day = as.Date('2025-03-14'))

# Download the January - June 30-year averages at 4km resolution
get_prism_normals(type="tmean", resolution = "4km", mon = 1:6, keepZip = FALSE)

# Download the 30-year annual average precip and annual average temperature
get_prism_normals("ppt", "4km", annual = TRUE, keepZip = FALSE)
get_prism_normals("tmean", "4km", annual = TRUE, keepZip = FALSE)
```

If the archive has not already been set, calling any of the
`get_prism_*()` functions will prompt the user to specify the directory.
prism data are downloaded as zip files and then unzipped. If the
`keepZip` argument is `TRUE` the zip file will remain on your machine,
otherwise it will be automatically deleted. If `prism_set_keepZip()` has
been called, the `keepZip` argument use that value unless provided by
the function call.

### Download daily, monthly, and annual data

Let us download daily average temperatures from June 1 to June 14, 2013.
We can also download January average temperature data from 1982 to 2014.
Finally, we will download annual average precipitation for 2000 to 2015.
**Note that resolution must now be specified for all data downloads.**

``` r
get_prism_dailys(
  type = "tmean", 
  minDate = "2013-06-01", 
  maxDate = "2013-06-14", 
  resolution = "4km"
)
get_prism_monthlys(
  type = "tmean", 
  years = 1982:2014, 
  mon = 1, 
  resolution = "4km"
)
get_prism_annual(
  type = "ppt", 
  years = 2000:2015, 
  resolution = "4km"
)
```

Note that for daily data you need to give a well formed date string in
the form of “YYYY-MM-DD”.

## Interact with the archive and prism data

You can view all the prism data you have downloaded with a simple
command: `prism_archive_ls()`. This function gives a list of folder
names, i.e., prism data (`pd`). All the functions in the prism package
work off of one or more of these folder names (`pd`).

``` r
## Truncated to keep file list short
prism_archive_ls()
#>  [1] "prism_ppt_us_25m_2000"             "prism_ppt_us_25m_2001"            
#>  [3] "prism_ppt_us_25m_2002"             "prism_ppt_us_25m_2003"            
#>  [5] "prism_ppt_us_25m_2004"             "prism_ppt_us_25m_2005"            
#>  [7] "prism_ppt_us_25m_2006"             "prism_ppt_us_25m_2007"            
#>  [9] "prism_ppt_us_25m_2008"             "prism_ppt_us_25m_2009"            
#> [11] "prism_ppt_us_25m_2010"             "prism_ppt_us_25m_2011"            
#> [13] "prism_ppt_us_25m_2012"             "prism_ppt_us_25m_2013"            
#> [15] "prism_ppt_us_25m_2014"             "prism_ppt_us_25m_2015"            
#> [17] "prism_ppt_us_25m_2020_avg_30y"     "prism_ppt_us_25m_20200314_avg_30y"
#> [19] "prism_tmean_us_25m_198201"         "prism_tmean_us_25m_198301"        
....
```

While prism functions use this folder format, other files may need an
absolute path. The `pd_to_file()` function conveniently returns the
absolute path. Alternatively, you may want to see what the normal name
for the product is (not the file name), and we can get that with the
`pd_get_name()` function.

``` r
## Truncated to keep file list short
pd_to_file(prism_archive_ls()[1:10])
#>  [1] "C:\\Users\\RAButler\\Documents\\prismtmp\\prism_ppt_us_25m_2000\\prism_ppt_us_25m_2000.tif"
#>  [2] "C:\\Users\\RAButler\\Documents\\prismtmp\\prism_ppt_us_25m_2001\\prism_ppt_us_25m_2001.tif"
#>  [3] "C:\\Users\\RAButler\\Documents\\prismtmp\\prism_ppt_us_25m_2002\\prism_ppt_us_25m_2002.tif"
#>  [4] "C:\\Users\\RAButler\\Documents\\prismtmp\\prism_ppt_us_25m_2003\\prism_ppt_us_25m_2003.tif"
#>  [5] "C:\\Users\\RAButler\\Documents\\prismtmp\\prism_ppt_us_25m_2004\\prism_ppt_us_25m_2004.tif"
....

pd_get_name(prism_archive_ls()[1:10])
#>  [1] "2000 - 4km resolution - Precipitation"
#>  [2] "2001 - 4km resolution - Precipitation"
#>  [3] "2002 - 4km resolution - Precipitation"
#>  [4] "2003 - 4km resolution - Precipitation"
#>  [5] "2004 - 4km resolution - Precipitation"
....
```

See `?pd_get` for getting other information from the `pd`, like date,
time step, resolution, and variable.

Finally, `prism_archive_subset()` is a convenient way to search for
specific parameters, time steps, days, months, years, or ranges of days,
months, years. **Note that resolution must be specified for all archive
subset operations.**

``` r
# See what monthly 30-year normal mean temperature data are available 
prism_archive_subset("tmean", "monthly", resolution = "4km", data_class = "normals")
#> [1] "prism_tmean_us_25m_202001_avg_30y" "prism_tmean_us_25m_202002_avg_30y"
#> [3] "prism_tmean_us_25m_202003_avg_30y" "prism_tmean_us_25m_202004_avg_30y"
#> [5] "prism_tmean_us_25m_202005_avg_30y" "prism_tmean_us_25m_202006_avg_30y"

# or we can look for days between June 7 and June 10
prism_archive_subset(
  "tmean", "daily", 
  minDate = "2013-06-07", 
  maxDate = "2013-06-10",
  resolution = "4km", 
  data_class = "time series"
)
#> [1] "prism_tmean_us_25m_20130607" "prism_tmean_us_25m_20130608"
#> [3] "prism_tmean_us_25m_20130609" "prism_tmean_us_25m_20130610"
```

### Raster plots

You can easily make a quick plot of your data using the output of
`prism_archive_ls()` or `prism_archive_subset()` with `pd_image()`.

``` r
# Plot the precipitation in 2000
ppt2002 <- prism_archive_subset(
  "ppt", "annual", year = 2002, resolution = "4km"
)
pd_image(ppt2002)
```

![](man/figures/README-quick_plot-1.png)<!-- -->

It is easy to load the prism data with the terra package. This time we
will look at the difference in precipitation between 2011 and 2002.
Conveniently, we already downloaded these data. We just need to grab
them out of our archive.

``` r
library(terra)
# knowing the name of the files you are after allows you to find them in the 
# list of all files that exist
# ppt2002 <- "prism_ppt_us_25m_2002"
# ppt2011 <- "prism_ppt_us_25m_2011"
# but we will use prism_archive_subset() to find the files we need

ppt2002_name <- prism_archive_subset(
  "ppt", "annual", year = 2002, resolution = "4km"
)
ppt2011_name <- prism_archive_subset(
  "ppt", "annual", year = 2011, resolution = "4km"
)

# raster needs a full path, not the "short" prism data name
ppt2002 <- pd_to_file(ppt2002_name)
ppt2011 <- pd_to_file(ppt2011_name)

## Now we'll load the rasters.
ppt2002_rast <- terra::rast(ppt2002)
ppt2011_rast <- terra::rast(ppt2011)

# Now we can do simple subtraction to get the anomaly by subtracting 2014 
# from the 30 year normal map

anom_rast <- ppt2011_rast - ppt2002_rast

plot(anom_rast)
```

![](man/figures/README-raster_math-1.png)<!-- -->

The plot shows which regions were wetter in 2011 than 2002 (and the
reverse). It also shows how easy it is to use the terra library to work
with prism data. The prism package provides a simple framework to work
with a large number of rasters that you can easily download and
visualize or use with other data sets.

### Single grid cell plot

You can also visualize a single point across multiple prism data files
(slice) using `pd_plot_slice()`. This procedure will take a set of
rasters, create a “stack” or multiple layers of rasters, extract data at
a point, and then create a ggplot2 object.

Let’s now make a plot of January temperatures in Boulder between 1982
and 2014. First we’ll grab all the data from the US (downloaded in the
previous step), and then give our function a point to get data from. The
point must be a vector in the form of `c(longitude, latitude)`. Because
`pd_plot_slice()` returns a gg object, it can be combined with other
ggplot functions.

``` r
library(ggplot2)
# data already exist in the prism dl dir
boulder <- c(-105.2797, 40.0176)

# prism_archive_subset() will return prism data that matches the specified 
# variable, time step, years, months, days, etc.
to_slice <- prism_archive_subset(
  "tmean", 
  "monthly", 
  mon = 1, 
  resolution = "4km", 
  data_class = "time series"
)
p <- pd_plot_slice(to_slice, boulder)

# add a linear average and title
p + 
  stat_smooth(method="lm", se = FALSE) + 
  theme_bw() + 
  ggtitle("Average January temperature in Boulder, CO 1982-2014") +
  # pd_plot_slice() tries to guess a good x-axis scale, but you will probably 
  # need to adjust it to make the plot look good.
  scale_x_date(date_labels = "%Y", date_breaks = "5 years")
#> Scale for x is already present.
#> Adding another scale for x, which will replace the existing scale.
#> `geom_smooth()` using formula = 'y ~ x'
```

![](man/figures/README-plot_Boulder-1.png)<!-- -->

### leaflet map

Finally, the prism data are in a form that can be used with leaflet maps
(with the help of the raster package). The [leaflet
package](https://CRAN.R-project.org/package=leaflet) allows you to
easily make JavaScript maps using the [leaflet](https://leafletjs.com/)
mapping framework using prism data. These can easily be hosted on
websites like [Rpubs](https://rpubs.com/) or your own site. Here is a
simple example of plotting the [30-year normal for annual
temperature](https://rpubs.com/DistribEcology/122453). If you run this
code you will have an interactive map, instead of just the screen shot
shown here.

``` r
library(leaflet)
library(terra)
library(prism)

# January 2002 average temperature has already been downloaded
norm <- prism_archive_subset(
  "tmean", "monthly", mon = 1, year = 2002, resolution = "4km"
)
rast <- terra::rast(pd_to_file(norm))

# Create color palette and plot
pal <- colorNumeric(
  c("#0000FF", "#FFFF00", "#FF0000"), 
  domain = terra::values(rast, mat = FALSE),
  na.color = "transparent"
)

leaflet() |> 
  addTiles(
    urlTemplate = 'http://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
  ) |> 
  addRasterImage(rast, colors = pal, opacity=.65) |> 
  addLegend(pal = pal, values = values(rast), title = "Deg C")
```

\[![leaflet example figure](vignettes/leaflet_example.png)

## Maintain the Archive

PRISM data are updated up to eight times after they are first reported
and available. Therefore, when downloading recent data, it is necessary
to update those data in the future as they become final.

The `get_prism_dailys()` and `get_prism_monthlys()` functions will
download the most recent version of the data, but if you have already
downloaded a previous version, you will need to update your archive. The
`pd_check_versions()` function will check for updates to your prism data
and return a list of prism data that have updates available. The
`prism_archive_update()` functions will message the user if the
requested data are within 6 months of today:

``` r
get_prism_dailys(type = 'tmax', dates = format(Sys.Date() - 3, "%Y-%m-%d"))
#> You're downloading data that is within 7 months of today; you may need to update these data in the future as PRISM grids are finalized. See `?prism_archive_update()`
#>   |                                                                              |                                                                      |   0%  |                                                                              |======================================================================| 100%
```

`pd_check_versions()` will return a list of prism data that have updates
available and report if the available data matches the downloaded data.

``` r
prism_archive_subset("tmax", "daily", resolution = "4km") |>
  pd_check_versions()
#> Checked 1 file(s) against the PRISM release-date service; 0 flagged as update_available. 0 annual/normals file(s) skipped (not supported by the service).
#>                           pd type resolution  data_class time_step       date
#> 1 prism_tmax_us_25m_20261128 tmax        4km time series     daily 2026-11-28
#>   year month date_start release_number  status
#> 1 2026    11 2026-11-28              1 current
```

`prism_archive_update()` will download the most recent version of the
data and overwrite the previous version.

Finally, if you still have any PRISM data from the pre-September 2025
API, you can use `prism_archive_clean()` to remove those data from your
archive. This function is now defunct because PRISM no longer provides
early, provisional, and stable dataset names. Use `pd_check_versions()`
to identify available updates and `prism_archive_migrate_v1()` to
download the data in the new format.
