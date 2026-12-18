-- 04_findings.sql — analysis queries on clean_encounters
-- Rates are encounter-level unless stated otherwise.
-- Assumption: encounter_id increases over time (no date column in source);
--             used to identify each patient's first encounter.
USE readmissions;

SELECT  
		COUNT(ce.encounter_id) AS total_encounters,
		SUM(ce.readmit_30) AS total_readmits,
		ROUND(100.0 * SUM(CASE WHEN ce.readmitted = '<30' THEN 1 ELSE 0 END)/COUNT(ce.encounter_id), 1) AS raw_rate,
		SUM(CASE WHEN ce.is_eligible = 1 THEN 1 ELSE 0 END) AS eligible_encounters,
		SUM(CASE WHEN ce.is_eligible = 1 AND ce.readmit_30 = 1 THEN 1 ELSE 0 END) AS eligible_readmits,
		ROUND(100.0 * SUM(CASE WHEN ce.is_eligible = 1 AND ce.readmit_30 = 1 THEN 1 ELSE 0 END)/SUM(CASE WHEN ce.is_eligible = 1 THEN 1 ELSE 0 END), 1) AS eligible_rate
FROM clean_encounters ce;
-- raw rate: 11.2%, eligible rate: 11.4%

WITH ranked AS (
    SELECT patient_nbr, encounter_id, readmit_30,
           ROW_NUMBER() OVER(PARTITION BY patient_nbr
                              ORDER BY encounter_id) AS visit_seq
    FROM clean_encounters
    WHERE is_eligible = 1
)
SELECT COUNT(*)                          AS patients,
       SUM(readmit_30)                   AS readmits,
       ROUND(100.0 * AVG(readmit_30), 1) AS first_encounter_rate
FROM ranked
WHERE visit_seq = 1;	

-- patients: 69,990, readmits: 6285, first encounter rate: 9.0%

WITH ranked AS (
    SELECT patient_nbr, encounter_id, readmit_30,
           ROW_NUMBER() OVER(PARTITION BY patient_nbr
                              ORDER BY encounter_id) AS visit_seq
    FROM clean_encounters
    WHERE is_eligible = 1
)
SELECT COUNT(*)                          AS patients,
       SUM(readmit_30)                   AS readmits,
       ROUND(100.0 * AVG(readmit_30), 1) AS repeat_encounter_rate
FROM ranked
WHERE visit_seq > 1;	
-- repeat encounters: 29,353, readmits: 5,029, rate: 17.1%

SELECT COUNT(DISTINCT ce.patient_nbr) AS eligible_distinct_patients
FROM clean_encounters ce
WHERE ce.is_eligible = 1;
-- 69,990 eligible distinct patients

-- HEADLINE 30-DAY READMISSION RATES
--   raw (all encounters):          11.2%  (11,357 / 101,766)
--   eligible encounters:           11.4%  (11,314 / 99,343)
--   first eligible encounter/pt:   9.0%   (6,285/ 69,990)
-- 	 repeat encounter rate: 		17.1%  (5,029/ 29,353)

-- =====================================================================
-- FINDING 1: 30-day readmission by prior-year inpatient stays
-- Population: eligible encounters (is_eligible = 1)
-- =====================================================================
-- Encounters with no prior-year inpatient stays had an 8.6% 30-day readmission rate (n=66,245), rising steadily to 21.0% with 3 prior stays (n=3,271) 
-- and 31.4% with 4+ (n=3,543), 2.75× the overall rate. The gradient held when each patient was counted once (8.1% → 29.3%, 
-- though the top buckets are smaller: n=463 and 433). 
-- This is an association: prior stays likely reflect underlying illness severity or limited access to outpatient care, not a cause in themselves.


WITH ranked AS(
SELECT ce.number_inpatient, COUNT(*) AS n, 
		ROUND(100.0 * SUM(COUNT(*)) OVER (ORDER BY number_inpatient)
            / SUM(COUNT(*)) OVER (), 1) AS cumulative_pct
FROM clean_encounters ce
WHERE ce.is_eligible = 1
GROUP BY ce.number_inpatient 
)
	SELECT number_inpatient, n, cumulative_pct 
	FROM ranked;


WITH bucketed AS (
    SELECT readmit_30,
           CASE WHEN number_inpatient = 0 THEN '0'
                WHEN number_inpatient = 1 THEN '1'
                WHEN number_inpatient = 2 THEN '2'
                WHEN number_inpatient = 3 THEN '3'
                ELSE '4+'
           END AS prior_inpatient,
           CASE WHEN number_inpatient >= 4 THEN 4
                ELSE number_inpatient
           END AS sort_key
    FROM clean_encounters
    WHERE is_eligible = 1
)
SELECT prior_inpatient,
       COUNT(*)                           AS encounters,
       SUM(readmit_30)                    AS readmits,
       ROUND(100.0 * AVG(readmit_30), 1)  AS rate_pct,
       ROUND(AVG(readmit_30)
             / (SUM(SUM(readmit_30)) OVER () / SUM(COUNT(*)) OVER ()), 2) AS vs_overall
FROM bucketed
GROUP BY prior_inpatient, sort_key
ORDER BY sort_key;


-- First encounter 
WITH ranked AS (
				SELECT patient_nbr, encounter_id, readmit_30, number_inpatient,
           ROW_NUMBER() OVER(PARTITION BY patient_nbr
                              ORDER BY encounter_id) AS visit_seq
    FROM clean_encounters
    WHERE is_eligible = 1
),
first_visits AS (
    SELECT * FROM ranked WHERE visit_seq = 1
),
bucketed AS (
    SELECT readmit_30,
           CASE WHEN number_inpatient = 0 THEN '0'
                WHEN number_inpatient = 1 THEN '1'
                WHEN number_inpatient = 2 THEN '2'
                WHEN number_inpatient = 3 THEN '3'
                ELSE '4+'
           END AS prior_inpatient,
           CASE WHEN number_inpatient >= 4 THEN 4
                ELSE number_inpatient
           END AS sort_key
    FROM first_visits
)
SELECT prior_inpatient,
       COUNT(*)                           AS encounters,
       SUM(readmit_30)                    AS readmits,
       ROUND(100.0 * AVG(readmit_30), 1)  AS rate_pct,
       ROUND(AVG(readmit_30)
             / (SUM(SUM(readmit_30)) OVER () / SUM(COUNT(*)) OVER ()), 2) AS vs_overall
FROM bucketed
GROUP BY prior_inpatient, sort_key
ORDER BY sort_key;
-- 66.7% have 0 prior stays; max 21; cumulative passes 95% at 3.
-- Buckets 0/1/2/3/4+: 4 alone has 1,574 (≥1,000); 5+ thin, grouped into 4+.

-- ALL ELIGIBLE ENCOUNTERS (n = 99,343, overall 11.4%)
-- bucket | encounters | readmits | rate  | vs_overall
-- 0      |   66,245   |  5,690   | 8.6%  |  0.75×
-- 1      |   18,984   |  2,516   | 13.3% |  1.16×
-- 2      |    7,300   |  1,309   | 17.9% |  1.57×
-- 3      |    3,271   |  688     | 21%   |  1.85×
-- 4+     |    3,543   |  1,111   | 31.4% |  2.75×
-- check: encounters sum 99,343 ✓  readmits sum 11,314 ✓

-- FIRST ENCOUNTER PER PATIENT (n = 69,990, overall 9.0%)
-- bucket | encounters | readmits | rate  | vs_overall
-- 0      |   61,795   | 5,023    | 8.1%  |  0.91×
-- 1      |   5,798    |  747     | 12.9% |  1.43×
-- 2      |    1,501   |  278     | 18.5% |  2.06×
-- 3      |    463     |  110     | 23.8% |  2.65×
-- 4+     |    433     |  127     | 29.3% |  3.27×
--- check: encounter sum 69,990 ✓  readmits sum 6,285 ✓


-- =====================================================================  -- [IN PROGRESS]
-- FINDING 2: 30-day readmission by primary diagnosis group (diag_1)
-- Population: eligible encounters (is_eligible = 1) 
-- =====================================================================

-- [finding statement]
SELECT ce.diag_1_group, COUNT(*) as encounters,
		ROUND(100.0 * COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct_total
FROM clean_encounters AS ce
WHERE ce.is_eligible = 1
GROUP BY ce.diag_1_group ;

	SELECT ce.diag_1_group,
		   COUNT(*) 						  AS encounters,
		   SUM(readmit_30)                    AS readmits,
      	   ROUND(100.0 * AVG(readmit_30), 1)  AS rate_pct,
           ROUND(AVG(readmit_30)/ (SUM(SUM(readmit_30)) OVER () / SUM(COUNT(*)) OVER ()), 2) AS vs_overall, 
           CASE WHEN COUNT(*) < 1000 THEN 'small n' ELSE '' END AS note
	FROM clean_encounters AS ce
	WHERE ce.is_eligible = 1
	GROUP BY ce.diag_1_group 
	ORDER BY rate_pct DESC;
	

-- readmits
	WITH ranked AS (
				SELECT patient_nbr, encounter_id, readmit_30, diag_1_group,
           ROW_NUMBER() OVER(PARTITION BY patient_nbr 
                              ORDER BY encounter_id) AS visit_seq
    FROM clean_encounters
    WHERE is_eligible = 1
),
first_visits AS (
    SELECT * FROM ranked WHERE visit_seq = 1
)

SELECT diag_1_group,
       COUNT(*)                           AS encounters,
       SUM(readmit_30)                    AS readmits,
       ROUND(100.0 * AVG(readmit_30), 1)  AS rate_pct,
       ROUND(AVG(readmit_30)
             / (SUM(SUM(readmit_30)) OVER () / SUM(COUNT(*)) OVER ()), 2) AS vs_overall
FROM first_visits
GROUP BY diag_1_group
ORDER BY rate_pct DESC;

