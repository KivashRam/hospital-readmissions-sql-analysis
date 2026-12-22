-- 04_findings.sql — analysis queries on clean_encounters
-- Rates are encounter-level unless stated otherwise.
-- Assumption: encounter_id increases over time (no date column in source);
--             used to identify each patient's first encounter.
-- =====================================================================
-- SUMMARY
-- Headline:   11.4% of eligible encounters were readmitted within 30 days
--             (11,314 / 99,343); 9.0% counting only each patient's first
--             eligible encounter (6,285 / 69,990).
-- Finding 1:  Prior inpatient stays: 8.6% (0 stays) → 31.4% (4+),
--             about 3.7×. Held at first encounter.
-- Finding 2:  Diagnosis group: 9.5% (Musculoskeletal) → 13.1% (Diabetes),
--             about 1.4×. At first encounter, Diabetes fell from 1.15×
--             to 1.02× the overall rate.
-- Finding 3:  Discharge group: 9.3% (Home) → 18.5% (Transferred),
--             about 2×. Held at first encounter.
-- Takeaway:   Prior inpatient stays were most strongly associated with
--             30-day readmission, followed by discharge group; both held
--             at first eligible encounter. Diagnosis group was the weakest,
--             and its ranking changed at first eligible encounter.
-- Limitation: These are associations: the data can't separate how sick
--             patients were from their prior stays or where they were sent.
--             It covers only diabetes encounters from 1999–2008.
-- =====================================================================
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


-- First eligible encounter per patient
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
-- 3      |    3,271   |  688     | 21.0%   |  1.85×
-- 4+     |    3,543   |  1,111   | 31.4% |  2.75×
-- check: encounters sum 99,343 ✓  readmits sum 11,314 ✓

-- FIRST ELIGIBLE ENCOUNTER PER PATIENT(n = 69,990, overall 9.0%)
-- bucket | encounters | readmits | rate  | vs_overall
-- 0      |   61,795   | 5,023    | 8.1%  |  0.91×
-- 1      |   5,798    |  747     | 12.9% |  1.43×
-- 2      |    1,501   |  278     | 18.5% |  2.06×
-- 3      |    463     |  110     | 23.8% |  2.65×
-- 4+     |    433     |  127     | 29.3% |  3.27×
-- check: encounter sum 69,990 ✓  readmits sum 6,285 ✓


-- =====================================================================
-- FINDING 2: 30-day readmission by primary diagnosis group (diag_1)
-- Population: eligible encounters (is_eligible = 1) 
-- Also: first eligible encounter per patient (n = 69,990)
-- =====================================================================
-- 30-day readmission rates varied relatively little across primary
-- diagnosis groups, ranging from 9.5% for Musculoskeletal (n=4,935)
-- to 13.1% for Diabetes (n=8,661). This was a much smaller spread
-- than the difference observed across prior inpatient stay groups (8.6%–31.4%).
-- Circulatory had a near-average readmission rate (11.7%), but its
-- large share of encounters (29.9%) meant it accounted for 3,469
-- readmissions, or 30.7% of all eligible readmissions.
-- Looking at each patient's first eligible encounter changed the
-- picture. Diabetes dropped from the highest encounter-level rate
-- (13.1%) to 9.1%, while Injury and Circulatory remained among the
-- highest groups (10.8% and 9.7%, respectively). 
-- The decrease suggests that repeat encounters contribute to Diabetes' higher encounter-level readmission rate.
-- These results are descriptive associations. Primary diagnosis
-- showed less variation in readmission rates than prior inpatient
-- utilization, although the diagnosis groups are broad.

SELECT diag_1_group,
		   COUNT(*) 						  AS encounters,
		   ROUND(100.0 * COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct_total,
		   SUM(readmit_30)                    AS readmits,
      	   ROUND(100.0 * AVG(readmit_30), 1)  AS rate_pct,
           ROUND(AVG(readmit_30)/ (SUM(SUM(readmit_30)) OVER () / SUM(COUNT(*)) OVER ()), 2) AS vs_overall,
           CASE WHEN COUNT(*) < 1000 THEN 'small n' ELSE '' END AS note
FROM clean_encounters
WHERE is_eligible = 1
GROUP BY diag_1_group 
ORDER BY AVG(readmit_30) DESC;
		

-- first encounter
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
	       COUNT(*)                           AS patients,
	       SUM(readmit_30)                    AS readmits,
	       ROUND(100.0 * AVG(readmit_30), 1)  AS rate_pct,
	       ROUND(AVG(readmit_30)
	             / (SUM(SUM(readmit_30)) OVER () / SUM(COUNT(*)) OVER ()), 2) AS vs_overall,
	             CASE WHEN COUNT(*) < 1000 THEN 'small n' ELSE '' END AS note
FROM first_visits
GROUP BY diag_1_group
ORDER BY AVG(readmit_30) DESC;

-- ALL ELIGIBLE ENCOUNTERS (n = 99,343, overall 11.4%)
-- diag group      | encounters | readmits | rate  | vs_overall | pct_total
-- Diabetes        |    8,661   |  1,135   | 13.1% |  1.15×     |  8.7%
-- Injury          |    6,853   |    850   | 12.4% |  1.09×     |  6.9%
-- Circulatory     |   29,681   |  3,469   | 11.7% |  1.03×     | 29.9%
-- Other           |   17,793   |  2,079   | 11.7% |  1.03×     | 17.9%
-- Genitourinary   |    5,002   |    552   | 11.0% |  0.97×     |  5.0%
-- Neoplasms       |    3,131   |    341   | 10.9% |  0.96×     |  3.2%
-- Digestive       |    9,333   |  1,010   | 10.8% |  0.95×     |  9.4%
-- Respiratory     |   13,934   |  1,402   | 10.1% |  0.88×     | 14.0%
-- Musculoskeletal |    4,935   |    471   |  9.5% |  0.84×     |  5.0%
-- Missing         |       20   |      5   | 25.0% |  2.19×     |  0.0%  (small n, ignore)
-- check: encounters sum 99,343 ✓  readmits sum 11,314 ✓  pct_total sum 100.0 ✓

-- FIRST ENCOUNTER PER PATIENT (n = 69,990, overall 9.0%)
-- diag group      | patients | readmits | rate  | vs_overall
-- Injury          |   4,696  |    507   | 10.8% |  1.20×
-- Circulatory     |  21,390  |  2,070   |  9.7% |  1.08×
-- Diabetes        |   5,748  |    524   |  9.1% |  1.02×
-- Neoplasms       |   2,538  |    230   |  9.1% |  1.01×
-- Other           |  12,124  |  1,089   |  9.0% |  1.00×
-- Genitourinary   |   3,441  |    309   |  9.0% |  1.00×
-- Musculoskeletal |   4,064  |    341   |  8.4% |  0.93×
-- Digestive       |   6,488  |    520   |  8.0% |  0.89×
-- Respiratory     |   9,491  |    693   |  7.3% |  0.81×
-- Missing         |      10  |      2   | 20.0% |  2.23×  (small n, ignore)
-- check: patients sum 69,990 ✓  readmits sum 6,285 ✓

-- =====================================================================
-- FINDING 3: 30-day readmission by Discharge group (discharge_group)
-- Population: eligible encounters (is_eligible = 1) 
-- Also: first eligible encounter per patient (n = 69,990)
-- =====================================================================
-- The readmission rate varies based on level of care after discharge starting with Home (n=60,234) (9.3%) ranging up to 
-- Home with health services (12.7%, n=13,010), Facility(n=17,285) (16.0%) and Transferred (n=3,462) (18.5%). The end-to-end size of range is about 2× (18.5 vs 9.3).
-- This held for first encounter of eligible patients with Transferred (16.9%), Facility (14.8%) and Home (6.9%). The gap actually widened with first-encounter ratio (16.9 vs 6.9 is about 2.4×).
-- Patients who were discharged home have the highest volume of readmissions (5,602) (49.5% of all eligible readmits) because a large share of encounters go home (60.6%). 
-- Left AMA is on the high end of the readmission gradient (14.4%) (n=623), but fell to 9.5% at first encounter (n=409); the sample is too small to interpret.
-- This is an association: main caveat is that patients are sent to facilities or other hospitals because they need continued care hence the data can't distinguish those who were sicker compared to only where they went. 

SELECT discharge_group ,
		   COUNT(*) 						  AS encounters,
		   ROUND(100.0 * COUNT(*)/SUM(COUNT(*)) OVER (),1) AS pct_total,
		   SUM(readmit_30)                    AS readmits,
      	   ROUND(100.0 * SUM(readmit_30)/COUNT(readmit_30), 1)  AS rate_pct,
           ROUND((1.0 * SUM(readmit_30) * SUM(COUNT(readmit_30)) OVER ()) /
    (COUNT(readmit_30) * SUM(SUM(readmit_30)) OVER ()), 2) AS vs_overall,
           CASE WHEN COUNT(*) < 1000 THEN 'small n' ELSE '' END AS note
FROM clean_encounters
WHERE is_eligible = 1
GROUP BY discharge_group
ORDER BY AVG(readmit_30) DESC;

-- first encounter
WITH ranked AS (
				SELECT patient_nbr, encounter_id, readmit_30, discharge_group,
	            ROW_NUMBER() OVER(PARTITION BY patient_nbr 
	                              ORDER BY encounter_id) AS visit_seq
FROM clean_encounters
WHERE is_eligible = 1
				),
	first_visits AS (
	    SELECT * FROM ranked WHERE visit_seq = 1
	)
	
SELECT discharge_group,
	       COUNT(*)                           AS patients,
	       SUM(readmit_30)                    AS readmits,
	       ROUND(100.0 * SUM(readmit_30)/COUNT(readmit_30), 1)  AS rate_pct,
	       ROUND((1.0 * SUM(readmit_30) * SUM(COUNT(readmit_30)) OVER ()) /
    (COUNT(readmit_30) * SUM(SUM(readmit_30)) OVER ()),2) AS vs_overall,
	             CASE WHEN COUNT(*) < 1000 THEN 'small n' ELSE '' END AS note
FROM first_visits
GROUP BY discharge_group
ORDER BY AVG(readmit_30) DESC;

-- ALL ELIGIBLE ENCOUNTERS (n = 99,343, overall 11.4%)
-- discharge group           | encounters | readmits | rate  | vs_overall | pct_total
-- Transferred               |    3,462   |    640   | 18.5% |  1.62×     |  3.5%
-- Facility                  |   17,285   |  2,767   | 16.0% |  1.41×     | 17.4%
-- Left AMA                  |      623   |     90   | 14.4% |  1.27×     |  0.6%  (small n)
-- Home with health services |   13,010   |  1,653   | 12.7% |  1.12×     | 13.1%
-- Unknown                   |    4,680   |    551   | 11.8% |  1.03×     |  4.7%
-- Home                      |   60,234   |  5,602   |  9.3% |  0.82×     | 60.6%
-- Other                     |       49   |     11   | 22.4% |  1.97×     |  0.0%  (small n, ignore)
-- check: encounters sum 99,343 ✓  readmits sum 11,314 ✓

-- FIRST ENCOUNTER PER PATIENT (n = 69,990, overall 9.0%)
-- discharge group           | patients | readmits | rate  | vs_overall
-- Transferred               |   2,553  |    432   | 16.9% |  1.88×
-- Facility                  |  11,068  |  1,635   | 14.8% |  1.65×
-- Home with health services |   8,364  |    798   |  9.5% |  1.06×
-- Left AMA                  |     409  |     39   |  9.5% |  1.06×  (small n)
-- Unknown                   |   3,252  |    299   |  9.2% |  1.02×
-- Home                      |  44,322  |  3,079   |  6.9% |  0.77×
-- Other                     |      22  |      3   | 13.6% |  1.52×  (small n, ignore)
-- check: patients sum 69,990 ✓  readmits sum 6,285 ✓
