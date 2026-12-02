# Literature Review: Holm Adjustment and Multiple Testing

Date: 2026-10-22.
Query: Literature discussing Holm-adjusted p-values and their relevance to this project.

## Summary

Holm adjustment controls familywise error: the probability of one or more false
rejections in a specified hypothesis family, provided the individual tests are valid.
The foundational reference is Holm (1979). Applied economic work discusses the
problem when researchers examine many outcomes, subgroups and treatments; List,
Shaikh and Xu (2019) is especially relevant to that motivation. These papers do
not all use the Holm procedure: dependence-aware resampling is an important
alternative.

For this project, treating four slopes, five ASIF outcomes and two industry
definitions as one 40-test family is an exploratory reporting choice. It is not
a universal requirement of DDD. A final inferential plan should connect families
to substantive claims and distinguish primary outcomes from secondary analyses.
Changing families after inspecting significance would undermine that rationale.
Neither this adjustment nor a different multiple-testing method repairs failed
parallel trends or sample selection.

## Key papers

### Holm (1979)

Sture Holm. A Simple Sequentially Rejective Multiple Test Procedure.
Scandinavian Journal of Statistics, 6(2), 65–70.

Introduces the sequentially rejective procedure underlying our Holm p-values.
It controls familywise error without requiring independence of the individual
tests; valid marginal p-values remain necessary. This is the direct method citation.
[Original article](https://www.jstor.org/stable/4615733);
[article copy](https://sci2s.ugr.es/keel/pdf/specific/articulo/0052_001.pdf).

### List, Shaikh and Xu (2019)

John A. List, Azeem M. Shaikh and Yang Xu. Multiple hypothesis testing in
experimental economics. Experimental Economics, 22(4), 773–793.

Organizes multiplicity around outcomes, subgroups and treatments. Develops
bootstrap-based simultaneous inference that uses dependence across tests.
Its motivating problem fits our multiple outcome/exposure comparisons, but its
experimental assignment framework is not automatically an implementation recipe
for our observational city-clustered DDD.
[Publisher article](https://doi.org/10.1007/s10683-018-09597-5).

### Anderson (2008)

Michael L. Anderson. Multiple Inference and Gender Differences in the Effects of
Early Intervention: A Reevaluation of the Abecedarian, Perry Preschool, and Early
Training Projects. Journal of the American Statistical Association, 103(484),
1481–1495.

Reanalyzes early-childhood interventions with attention to gender heterogeneity
and overrejection arising from multiple inference. Useful as an applied example
of why many outcome/subgroup findings should not be interpreted as unrelated
single tests. It is not a paper specifically establishing Holm as the mandatory
choice for regression tables.
[Publisher article](https://doi.org/10.1198/016214508000000841).

### Romano and Wolf (2005)

Joseph P. Romano and Michael Wolf. Stepwise Multiple Testing as Formalized Data
Snooping. Econometrica, 73(4), 1237–1282.

Develops stepwise inference with asymptotic familywise error control that exploits
dependence between test statistics. Relevant to correlated firm outcomes and
overlapping classifications. Any proposed application here would need a resampling
design appropriate to city-level dependence; it has not been implemented in our
current analysis.
[Publisher article](https://doi.org/10.1111/j.1468-0262.2005.00615.x).

### Romano and Wolf (2016)

Joseph P. Romano and Michael Wolf. Efficient computation of adjusted p-values
for resampling-based stepdown multiple testing. Statistics & Probability Letters,
113, 38–40.

Provides an algorithm for adjusted p-values associated with their resampling-based
stepdown procedures. It is an implementation companion, not a new empirical finding
about environmental regulation.
[Publisher article](https://doi.org/10.1016/j.spl.2016.02.012).

## Themes and open design choices

- Theory and methodology: Holm supplies a dependence-robust correction using
  marginal p-values; Romano–Wolf procedures use joint dependence to improve power
  under their validity conditions.
- Empirical applications: Anderson illustrates multiplicity in intervention
  evaluation; List and coauthors connect it to outcomes, subgroups and treatments.
- Project-specific choices: define the economic claims and hypothesis families;
  explain whether I1 and I3 are co-primary definitions or sensitivity analyses;
  retain raw p-values, effect sizes and uncertainty alongside adjusted results.
- Current limits: our within-run adjustments do not cover every historical
  specification search. An adjusted non-rejection is not proof of zero effects
  or parallel trends. A joint Wald test and multiple individual tests answer
  different questions.

Suggested reading order: List et al. for motivation, Holm for the exact procedure,
then Anderson and Romano–Wolf for applied interpretation and alternatives.

## BibTeX entries

```bibtex
@article{holm1979sequential,
  author = {Holm, Sture},
  title = {A Simple Sequentially Rejective Multiple Test Procedure},
  journal = {Scandinavian Journal of Statistics},
  year = {1979},
  volume = {6},
  number = {2},
  pages = {65--70},
  url = {https://www.jstor.org/stable/4615733}
}

@article{list2019multiple,
  author = {List, John A. and Shaikh, Azeem M. and Xu, Yang},
  title = {Multiple Hypothesis Testing in Experimental Economics},
  journal = {Experimental Economics},
  year = {2019},
  volume = {22},
  number = {4},
  pages = {773--793},
  doi = {10.1007/s10683-018-09597-5}
}

@article{anderson2008multiple,
  author = {Anderson, Michael L.},
  title = {Multiple Inference and Gender Differences in the Effects of Early Intervention: A Reevaluation of the Abecedarian, Perry Preschool, and Early Training Projects},
  journal = {Journal of the American Statistical Association},
  year = {2008},
  volume = {103},
  number = {484},
  pages = {1481--1495},
  doi = {10.1198/016214508000000841}
}

@article{romano2005stepwise,
  author = {Romano, Joseph P. and Wolf, Michael},
  title = {Stepwise Multiple Testing as Formalized Data Snooping},
  journal = {Econometrica},
  year = {2005},
  volume = {73},
  number = {4},
  pages = {1237--1282},
  doi = {10.1111/j.1468-0262.2005.00615.x}
}

@article{romano2016adjusted,
  author = {Romano, Joseph P. and Wolf, Michael},
  title = {Efficient Computation of Adjusted p-Values for Resampling-Based Stepdown Multiple Testing},
  journal = {Statistics & Probability Letters},
  year = {2016},
  volume = {113},
  pages = {38--40},
  doi = {10.1016/j.spl.2016.02.012}
}
```

## Verification

Citation titles, authors, journal volumes and pages were checked against original
article records or publisher/author copies. Use publication years, not later
website migration dates (notably the 2019 List paper). This is a focused
bibliographic note, not a systematic literature review or an empirical reanalysis.
Existing bibliography, regression settings and estimates were not modified.
