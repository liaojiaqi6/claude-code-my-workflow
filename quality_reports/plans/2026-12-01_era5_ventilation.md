# ERA5 city ventilation for the 11th FYP

1 December 2026

1. Verify Hering and Poncet’s published four-cell rule, the SO₂ target precedent, and the downloaded ERA5 fields, dimensions, units and dates.
2. Match the project’s historical target-city codes to documented seat coordinates. Map each point to the four nearest ERA5 grid centers by great-circle distance and retain their coordinates, distances, weights and source provenance.
3. Multiply monthly scalar 10-m wind speed by boundary-layer height at each grid center. Average the four products with equal weights. Export the monthly series and annual means for 2000–2011 and fixed pre-policy 2000–2004 and 2000–2005 means and logs keyed by city. Use only 2000–2004 for the primary instrument construction to leave 2005 out.
4. Check dates, coverage, the city-unit mapping, the pre-policy cutoff and independent numerical reconstruction from the NetCDF. Deliver merge-ready results, reproducible code and methods.
