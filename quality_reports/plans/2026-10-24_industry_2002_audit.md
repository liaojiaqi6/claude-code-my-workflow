# Audit of the 1994-to-2002 industry classification change

Scope: read-only diagnosis of how ASIF, CESD and the 2005 pollution-industry
definitions treat the industry classification revision. The user asked for
an audit, not a recode, new sample restriction, or regression rerun. Existing
data, geography-versioned panels, scripts and slides will remain unchanged;
new diagnostic scripts/reports may be saved separately.

## Plan

1. Establish the official classification revisions and implementation timing,
   distinguishing a standard's issue/effective dates from survey adoption.
2. Trace raw and harmonized industry fields and local 1994-to-2002 crosswalks
   in ASIF and CESD. Do not infer a vintage solely from observation year.
3. Run read-only aggregate diagnostics: code lengths/levels by year, field
   agreement, adjacent-year transitions, ambiguous mappings, and potential
   effects on existing industry-mover exclusions and I1/I3 S/C/B/N groups.
4. Independently review the audit logic and reconcile source evidence with
   diagnostics. Distinguish proven defects from unresolved provenance.
5. Report what is already harmonized, where further evidence/corrections are
   needed, and a proposed common-classification strategy. Apply no corrections
   without a subsequent user request.

Parallel deep-audit roles are bounded to official classification evidence,
ASIF lineage, CESD lineage, and pollution-definition/selection dependencies.
The main agent owns cross-dataset diagnostics and final synthesis. Data and
firm identifiers remain private; public reports contain aggregate results.

Status: initial read-only audit completed; final audit-only flag clarification
regenerated and checked successfully. Four specialist reviews cover official
sources, ASIF lineage, CESD lineage and pollution-definition dependencies.
The main report is `quality_reports/industry_2002_audit.md`.

Established findings: ASIF already has pre-2003 harmonization, but two
unresolved cross-sector last-write rules expose 164 early firm-years and
some conditional splits can pass old codes through. ASIF industry is also
used in upstream deflators. CESD's local producer and identifier/recode
provenance are missing; early code/name flags do not establish which field
is correct. The retained CESD panel has 2,240 exact-name/code flags in
2001–2002. No corrected classification or replacement panel is released.

No canonical source, sample, geography manifest, mover rule, model or slide
is changed. Further implementation requires official split adjudication and
CESD preparation/matching documentation, then a separate versioned change
request. Broad gap-spanning code changes are distinguished from strictly
adjacent 2002-to-2003 changes in the diagnostic outputs.
