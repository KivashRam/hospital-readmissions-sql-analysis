# Hospital 30-Day Readmissions Analysis (SQL, Excel, Power BI)

**Status:** Complete. Data profiling, cleaning, headline rates, Findings 1-3, Excel check and Power BI dashboard.

## Key findings
- **Prior hospital stays were the strongest signal:** 8.6% of encounters with no prior-year stays were readmitted vs. 31.4% with 4+, about 3.7× the rate for patients with no prior stays.
- **Where patients went after discharge also mattered:** rates ranged from 9.3% (Home) to 18.5% (Transferred to another hospital), about 2×.
- **Diagnosis was the weakest signal:** rates ranged only from 9.5% (Musculoskeletal) to 13.1% (Diabetes), about 1.4×.
- **Takeaway:** prior stays and discharge destination could help flag patients for extra discharge planning and follow-up.

The first two patterns held when each patient was counted only once (first eligible encounter).

![Power BI dashboard: 30-day readmission rates by prior stays, diagnosis and discharge group](images/powerbi_dashboard.png)

## Business question
Which encounter characteristics are associated with 30-day readmission among diabetic hospital patients? Readmissions are costly for hospitals and health plans, so identifying higher-risk groups helps target planning for discharge and follow-up care.

## Data
- **Diabetes 130-US Hospitals (1999–2008)**, UCI Machine Learning Repository, CC BY 4.0. https://archive.ics.uci.edu/dataset/296/diabetes+130-us+hospitals+for+years+1999-2008
- 101,766 encounters · 71,518 patients · 50 columns. One row = one hospital encounter.
- Raw data is not included. Download from UCI into `data/raw/`.
- Citation: Clore, J., Cios, K., DeShazo, J., & Strack, B. (2014). Diabetes 130-US Hospitals for Years 1999-2008 [Dataset]. UCI Machine Learning Repository. https://doi.org/10.24432/C5230J.

## Pipeline
```mermaid
flowchart LR
    A[diabetic_data.csv] --> C[(raw_encounters<br/>all text)]
    B[IDS_mapping.csv] --> P[split_mappings.py] --> L[(3 lookup tables)]
    C --> V[clean_encounters view<br/>types · labels · flags · diag groups · discharge groups]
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

I independently rebuilt the headline rates and Finding 1 in Excel. Beginning with the cleaned export file, I recalculated the 30-day readmission, eligibility, prior inpatient stay and first-encounter flags with formulas. They were summarized into three pivot tables and all nine measures matched the SQL results. 

![SQL vs. Excel comparison: all nine measures match](images/Excel_check_comparison.png)

[View the Excel pivots](images/Excel_check_pivots.png)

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

## Finding 2: Primary diagnosis group
| Diagnosis group | Encounters | 30-day rate | vs. overall | First-encounter rate |
|---|---|---|---|---|
| Diabetes | 8,661 | 13.1% | 1.15× | 9.1% |
| Injury | 6,853 | 12.4% | 1.09× | 10.8% |
| Circulatory | 29,681 | 11.7% | 1.03× | 9.7% |
| Other | 17,793 | 11.7% | 1.03× | 9.0% |
| Genitourinary | 5,002 | 11.0% | 0.97× | 9.0% |
| Neoplasms | 3,131 | 10.9% | 0.96× | 9.1% |
| Digestive | 9,333 | 10.8% | 0.95× | 8.0% |
| Respiratory | 13,934 | 10.1% | 0.88× | 7.3% |
| Musculoskeletal | 4,935 | 9.5% | 0.84× | 8.4% |

*Not shown: Missing diagnosis (n=20).*

Rates ranged from 9.5% (Musculoskeletal) to 13.1% (Diabetes), a much narrower spread than for prior stays (8.6% to 31.4%). Circulatory's rate was close to average (11.7%), but it accounted for 30.7% of eligible readmissions because it made up 29.9% of encounters. At first eligible encounter, Diabetes fell from 13.1% to 9.1%, and from 1.15× to 1.02× the overall rate. This suggests that repeat encounters contribute to its higher encounter-level rate.

## Finding 3: Discharge destination
| Discharge group | Encounters | 30-day rate | vs. overall | First-encounter rate |
|---|---|---|---|---|
| Transferred to another hospital | 3,462 | 18.5% | 1.62× | 16.9% |
| Facility (SNF, rehab, long-term care) | 17,285 | 16.0% | 1.41× | 14.8% |
| Left against medical advice* | 623 | 14.4% | 1.27× | 9.5% |
| Home with health services | 13,010 | 12.7% | 1.12× | 9.5% |
| Unknown | 4,680 | 11.8% | 1.03× | 9.2% |
| Home | 60,234 | 9.3% | 0.82× | 6.9% |

*\*Small group (under 1,000 encounters); interpret with caution. Not shown: Other (n=49).*

Rates rose with the level of care after discharge, from 9.3% (Home) to 18.5% (Transferred), about 2×. The pattern held at first eligible encounter, and the gap widened to about 2.4× (6.9% vs. 16.9%). This doesn't show that facilities cause readmissions: sicker patients are more likely to be sent there, and the data can't separate how sick patients were from where they went.

## Limitations
- Associations, not causes. Prior stays, discharge destinations and readmission likely share underlying causes (illness severity, access to care).
- No date column: "first encounter" assumes encounter IDs increase over time.
- Diagnosis codes appear without trailing zeros in the source (250.7 = 250.70). Grouping uses the 3-digit category, so it is unaffected.
- Data is from 1999–2008. Patterns are illustrative, not current benchmarks.

## How to run
1. Download the dataset from UCI into `data/raw/`.
2. `python3 scripts/split_mappings.py` (creates `data/lookups/`)
3. In MySQL, run `sql/01_setup.sql` → `04_findings.sql` in order (import steps noted in 01).
4. `05` and `06` export the data for Excel and Power BI.
   
## Tools
MySQL · DBeaver · Python (csv, pathlib) · Excel · Power BI
