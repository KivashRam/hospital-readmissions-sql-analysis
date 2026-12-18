# hospital-readmissions-sql-analysis




```mermaid
flowchart LR
    A[diabetic_data.csv] --> C[(raw_encounters<br/>all text)]
    B[IDS_mapping.csv] --> P[split_mappings.py] --> L[(3 lookup tables)]
    C --> V[clean_encounters view<br/>types, labels, flags, diag groups]
    L --> V
    V --> F[04_findings.sql]
```
