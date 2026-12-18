# Hospital 30-Day Readmissions Analysis (SQL)

**Status:** In progress. Data profiling, cleaning, headline rates and Finding 1 complete; Findings 2–3 and Power BI dashboard next.

## Business question
Which encounter characteristics are associated with 30-day readmission among diabetic hospital patients? Readmissions are costly for hospitals and health plans, so identifying higher-risk groups helps target planning for discharge and follow-up care.
## Data
- **Diabetes 130-US Hospitals (1999–2008)**, UCI Machine Learning Repository, CC BY 4.0. [https://archive.ics.uci.edu/dataset/296/diabetes+130-us+hospitals+for+years+1999-2008]
- 101,766 encounters · 71,518 patients · 50 columns. One row = one hospital encounter.
- Raw data is not included. Download from UCI into `data/raw/`.
- Citation: Clore, J., Cios, K., DeShazo, J., & Strack, B. (2014). Diabetes 130-US Hospitals for Years 1999-2008 [Dataset]. UCI Machine Learning Repository. https://doi.org/10.24432/C5230J.

## Pipeline
```mermaid
flowchart LR
    A[diabetic_data.csv] --> C[(raw_encounters<br/>all text)]
    B[IDS_mapping.csv] --> P[split_mappings.py] --> L[(3 lookup tables)]
    C --> V[clean_encounters view<br/>types · labels · flags · diag groups]
    L --> V
    V --> F[04_findings.sql]
```

## Data profile (before cleaning)
| Check | Result |
|---|---|
| Grain | 1 row per encounter (101,766 unique encounter IDs) |
| Patients | 71,518; 76.5% had a single encounter; max 40 |
| Missing values | weight 96.9% · medical specialty 49.1% · payer code 39.6% · race 2.2% |
| Lookup coverage | all IDs matched (admission source ID 16 absent from lookup but unused) |

## Key cleaning decisions
| Decision | Reason |
|---|---|
| Raw table stored as all-text; types converted in a view | Protects codes like V57; raw data never modified |
| Excluded weight, medical specialty, payer code | Too much missing (40–97%) |
| A1C "None" kept as "Not tested" (not missing) | Means the test wasn't performed, which is real information |
| Excluded expired/hospice discharges (IDs 11, 13, 14, 19, 20, 21) | These patients can't be meaningfully followed for readmission |
| Primary diagnoses grouped into 9 clinical categories | Grouping used in the original study of this dataset |

## Validation
Every step is checked: row counts after every join, text-to-number conversions validated
with regex before casting, cleaned labels reconciled against raw counts, and every
results table's totals checked against the cohort (e.g., 99,343 encounters / 11,314 readmissions).

## Headline results
| Measure | 30-day rate | n |
|---|---|---|
| All encounters | 11.2% | 11,357 / 101,766 |
| Eligible (excl. expired/hospice) | 11.4% | 11,314 / 99,343 |
| First eligible encounter per patient | 9.0% | 6,285 / 69,990 |
| Repeat encounters | 17.1% | 5,029 / 29,353 |

Repeat encounters were readmitted at nearly twice the rate of first encounters (17.1% vs. 9.0%): a minority of frequent patients accounts for a disproportionate share of readmissions.


## Finding 1: Prior-year hospital stays
| Prior inpatient stays | Encounters | 30-day rate | vs. overall |
|---|---|---|---|
| 0 | 66,245 | 8.6% | 0.75× |
| 1 | 18,984 | 13.3% | 1.16× |
| 2 | 7,300 | 17.9% | 1.57× |
| 3 | 3,271 | 21.0% | 1.85× |
| 4+ | 3,543 | 31.4% | 2.75× |

Encounters with no prior-year inpatient stays had an 8.6% 30-day readmission rate (n=66,245), rising steadily to 21.0% with 3 prior stays (n=3,271)   
and 31.4% with 4+ (n=3,543), 2.75× the overall rate. The gradient held when each patient was counted once (8.1% → 29.3%,                              
though the top buckets are smaller: n=463 and 433).                                                                                        

## Limitations
- Associations, not causes. Prior stays and readmission likely share underlying causes (illness severity, access to care).
- No date column: "first encounter" assumes encounter IDs increase over time.
- Diagnosis codes appear without trailing zeros in the source (250.7 = 250.70). Grouping uses the 3-digit category, so it is unaffected.
- Data is from 1999–2008. Patterns are illustrative, not current benchmarks.

## How to run
1. Download the dataset from UCI into `data/raw/`.
2. `python3 scripts/split_mappings.py` (creates `data/lookups/`)
3. In MySQL, run `sql/01_setup.sql` → `04_findings.sql` in order (import steps noted in 01).

## Tools
MySQL · DBeaver · Python (csv, pathlib) · Excel and Power BI (in progress)
