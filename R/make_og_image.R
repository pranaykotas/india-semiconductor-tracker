# Build the social-media / OpenGraph preview card (images/og-card.png).
#
# 1200 x 630 px: text panel on the left, India map with every tracked site on
# the right. Counts are read from the YAML data, so re-run this script when the
# numbers change noticeably:
#
#   Rscript R/make_og_image.R
#
# Run locally, not in CI: it needs the Inter and Roboto Mono fonts installed.

suppressPackageStartupMessages({
  library(sf)
  library(ggplot2)
  library(grid)
  library(ragg)
})
source("R/helpers.R")

# ---- Data ----
india      <- st_read("data/shp/datameet/india-composite.geojson", quiet = TRUE)
facilities <- load_facilities("data/facilities.yml")
design_loc <- load_design_locations("data/design.yml")
design     <- load_design_firms("data/design.yml")
equipment  <- load_equipment("data/equipment_materials.yml")

# Design Services firms have no chip of their own; leave them off the card
design_loc <- design_loc[design_loc$category != "Design Services", ]

# one bubble per city, sized by number of design firms there
design_city <- aggregate(cbind(n = 1, lon, lat) ~ city, data = design_loc,
                         FUN = function(x) x[1])
design_city$n <- as.vector(table(design_loc$city)[design_city$city])

n_fac      <- nrow(facilities)
n_fabless  <- sum(design$category == "Indian Fabless")
n_gcc      <- sum(design$category == "GCC Design Centre")
n_equip    <- nrow(equipment)

# ---- Colours (Takshashila brand) ----
maroon <- "#620d3c"
gold   <- "#f1a222"
paper  <- "#fbf8f3"
ink    <- "#2b2b2b"
muted  <- "#6b6461"

# ---- Map panel ----
fac_cols <- mapply(type_color, facilities$type, facilities$category, USE.NAMES = FALSE)

map <- ggplot() +
  geom_sf(data = india, fill = "#efe6dc", colour = "#b9a99a", linewidth = 0.25) +
  # design firms: gold bubbles per city, area ~ firm count, underneath
  geom_point(data = design_city, aes(lon, lat, size = n),
             colour = gold, alpha = 0.55) +
  scale_size_area(max_size = 17, guide = "none") +
  # equipment & materials: hollow dark circles
  geom_point(data = equipment, aes(lon, lat),
             shape = 21, fill = "white", colour = "#455A64", stroke = 0.9, size = 2.6) +
  # fabs, OSATs, research fabs: large dots with white ring, on top
  geom_point(data = facilities, aes(lon, lat),
             fill = fac_cols, shape = 21, colour = "white", stroke = 0.9, size = 3.6) +
  coord_sf(xlim = c(67.5, 97.8), ylim = c(6.5, 37.3), expand = FALSE, datum = NA) +
  theme_void() +
  theme(plot.background = element_rect(fill = paper, colour = NA),
        panel.background = element_rect(fill = paper, colour = NA))

# ---- Draw card ----
out <- "images/og-card.png"
agg_png(out, width = 1200, height = 630, res = 144, background = paper)

grid.newpage()
grid.rect(gp = gpar(fill = paper, col = NA))
# maroon band on the left edge
grid.rect(x = 0, width = unit(14, "pt"), just = "left", gp = gpar(fill = maroon, col = NA))

# map on the right ~45%
print(map, vp = viewport(x = 0.775, y = 0.5, width = 0.43, height = 0.96))

# text block on the left
tx <- unit(42, "pt")
grid.text("TAKSHASHILA INSTITUTION", x = tx, y = 0.87, just = "left",
          gp = gpar(fontfamily = "Roboto Mono", fontsize = 8.5, col = maroon, fontface = "bold"))
grid.text("India Semiconductor\nTracker", x = tx, y = 0.70, just = "left",
          gp = gpar(fontfamily = "Inter", fontsize = 27, fontface = "bold", col = maroon, lineheight = 1.0))
grid.text("Every fab, OSAT, chip-design firm and\nsupplier in India, mapped and scored.",
          x = tx, y = 0.495, just = "left",
          gp = gpar(fontfamily = "Inter", fontsize = 11.5, col = ink, lineheight = 1.15))

# stats rows: number + label, with a legend dot matching the map
stats <- list(
  list(n_fac,     "fabs, OSATs & research fabs", "#2f6b6b", 21, "white"),
  list(n_fabless, "Indian fabless firms",        gold,   16, NA),
  list(n_gcc,     "global chip-design centres",  gold,   16, NA),
  list(n_equip,   "equipment & materials sites", "white", 21, "#455A64")
)
y0 <- 0.355
for (i in seq_along(stats)) {
  s <- stats[[i]]
  y <- y0 - (i - 1) * 0.062
  grid.points(x = tx + unit(4, "pt"), y = unit(y, "npc"), pch = s[[4]], size = unit(8, "pt"),
              gp = gpar(fill = s[[3]], col = if (is.na(s[[5]])) s[[3]] else s[[5]], lwd = 1.2))
  grid.text(s[[1]], x = tx + unit(16, "pt"), y = y, just = "left",
            gp = gpar(fontfamily = "Inter", fontsize = 11, fontface = "bold", col = ink))
  grid.text(s[[2]], x = tx + unit(40, "pt"), y = y, just = "left",
            gp = gpar(fontfamily = "Inter", fontsize = 10, col = muted))
}

grid.text("fabs.pranaykotas.com", x = tx, y = 0.065, just = "left",
          gp = gpar(fontfamily = "Roboto Mono", fontsize = 9, col = maroon))

invisible(dev.off())
message("Wrote ", out, " (", n_fac, " facilities, ", n_fabless, " fabless, ",
        n_gcc, " GCCs, ", n_equip, " equipment)")
