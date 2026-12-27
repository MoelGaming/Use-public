# Use — shelf-life and date engine

## 1. Purpose

The engine produces a transparent recommendation, not a guarantee of safety.
It must preserve official printed information, distinguish safety from quality,
and explain automated estimates.

## 2. Date semantics

### Use by

Safety-oriented printed date. UI wording may state that the product is past its
use-by date, but the app must not independently certify safety.

### Best before

Quality-oriented printed date. Passing it is not automatically equivalent to
unsafe.

### Opened estimate

Category guidance measured from the confirmed opening date.

### Freezer quality estimate

Category guidance for quality while continuously frozen under expected
conditions. It is not an official product expiration date.

### Manual recommendation

Explicit user choice. It outranks automated recalculation.

### Unknown printed date

A printed date the user could not classify. It may be displayed and prioritized
conservatively but must retain the unknown label.

## 3. Inputs

```text
category ID
storage kind
added date
frozen date
printed date
printed date kind
opened date
manual recommendation
rule set
current local date
calendar and locale
```

## 4. Output

```text
recommendation date or nil
basis
classification: safety | quality | unknown
confidence: high | medium | low | manual
rule ID
ruleset version
calculation version
localized explanation key
needs review
```

## 5. Precedence

1. Manual recommendation exists:
   - Return manual.
2. Applicable printed date exists:
   - Retain as candidate.
3. Opened date and applicable opening rule exist:
   - Calculate opened candidate.
4. Fridge:
   - Select the earlier relevant printed/opened candidate.
   - If neither exists, use a sourced category estimate or review state.
5. Freezer:
   - Use frozen date plus quality rule unless user supplied a manual date.
   - Preserve a printed date for reference but do not automatically reinterpret
     it as the freezer recommendation without an explicit product rule.
6. Missing or conflicting inputs:
   - Return review-needed with explanation.

## 6. Calendar behavior

- Use local calendar dates for display thresholds.
- Normalize comparisons consistently.
- Do not define one day solely as 24 elapsed hours across daylight-saving
  transitions.
- Inject clock and calendar into tests.
- Store `Date` values but explain them as user-local dates.

## 7. Freshness display state

Display state is a presentation projection, not a stored safety verdict.

Suggested defaults:

```text
past recommendation: recommendation date before today
due today: same local date
use soon: within configurable category-independent UI window
fresh: later
requires review: no usable recommendation date (a flagged review item that
still has a candidate date projects from that date)
```

The exact Use Soon threshold should be a product setting or domain constant
with tests. It must not alter the underlying official date.

## 8. Rule-file schema

Bundled JSON should resemble:

```json
{
  "schemaVersion": 1,
  "rulesetVersion": "2026.08.1",
  "generatedAt": "2026-08-04",
  "rules": [
    {
      "id": "example-category-fridge-opened",
      "categoryID": "example-category",
      "storageKind": "fridge",
      "condition": "opened",
      "typicalDays": 3,
      "minimumDays": null,
      "maximumDays": null,
      "classification": "quality",
      "source": {
        "publisher": "Official authority",
        "title": "Source title",
        "url": "https://example.invalid",
        "retrievedAt": "2026-08-04"
      },
      "notes": "Example only; do not ship as food guidance."
    }
  ]
}
```

Never ship example durations as real rules.

## 9. Source policy

Before a rule enters a public build:

1. Prefer Danish official food guidance.
2. Use EU official date-marking guidance for semantics.
3. Use another official government source for uncovered categories.
4. Record publisher, source title, URL, retrieval date, and interpretation.
5. Review translations and category mapping.
6. Distinguish quality guidance from safety guidance.
7. Add tests and a decision record.

Potential research sources:

- Danish Veterinary and Food Administration.
- European Commission food-safety and date-marking guidance.
- FoodSafety.gov / FoodKeeper for categories not covered locally.

## 10. Rule updates

- Rules are bundled and versioned.
- A later remote update mechanism is out of scope for v1.
- Updated rules may recalculate estimate-driven items.
- User manual dates and corrections are preserved.
- Printed dates are never overwritten.
- UI may explain that an estimate was updated.

## 11. Examples of required tests

- Printed use-by only.
- Printed best-before only.
- Opened estimate earlier than printed date.
- Printed date earlier than opened estimate.
- Frozen item with known frozen date.
- Frozen item missing frozen date.
- Manual override.
- Unknown printed kind.
- Missing category rule.
- Daylight-saving boundary.
- Ruleset version change.
- Existing manual correction during recalculation.

## 12. Safety copy rules

Allowed:

- “Past use-by date.”
- “Best quality until…”
- “Estimated from when you froze it.”
- “Check the package.”
- “This is an estimate.”

Avoid:

- “Definitely safe.”
- “Guaranteed fresh.”
- “Safe for three more days.”
- “Expired” for every best-before or freezer-quality estimate.
