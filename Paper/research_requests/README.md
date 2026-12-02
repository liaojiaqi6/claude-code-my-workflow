# Empirical requests and research handoffs

Use one identifier per question, such as `YYYY-MM-DD_<topic>_<short-id>`. The writer creates `<id>.request.md`. The research owner replies in `<id>.handoff.md` and links to the request. Keep the two files and session logs under their respective owners. Coordinate any reassignment before editing.

### Request from writing

- **Question and destination** — What claim, chapter, table or figure needs evidence?
- **Scope** — Specify the outcome, pollutant, release, population, comparison, period and unit as far as known. Link any existing estimate and explain what is missing.
- **Requested return** — Identify the desired table cells, figure series, uncertainty measure or diagnostic. Include the requesting task log and any agreed research owner.

### Handoff from research

- **Disposition** — Record whether the evidence is verified for the requested use, provisional, or unavailable. Give the verification date and research task log.
- **Version and location** — Record the full research commit, entry point, dataset release or manifest, exact result path and table/row/column or panel. For local artifacts give the SHA-256 and authorized access route. Keep restricted microdata and identifiers in the research environment.
- **Finding** — Give the sample, years, outcome and units, specification and reference group, estimate and uncertainty, and relevant diagnostics or limitations. State what can be concluded if results are mixed.
- **Verification** — Link the validation record and identify the check covering this result. State what remains open. A code commit alone establishes the version of the code.

The writer records the accepted handoff and dissertation location in the writing log. For a revision, use a versioned handoff (for example, `<id>.handoff-v2.md`) that names the superseded file. Keep the earlier evidence available so a reader can trace an older draft.
