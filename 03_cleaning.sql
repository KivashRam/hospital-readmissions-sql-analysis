-- 03_cleaning.sql — clean_encounters view
-- Source: raw_encounters (untouched). Grain: 1 row per encounter.
-- DECISIONS (from 02_baseline.sql)
--   weight:            excluded — 96.9% missing
--   payer_code:        excluded — 39.6% missing, codes undefined
--   medical_specialty: excluded — 49.1% missing
--   race:              '?' → 'Unknown' (2.2%)
--   gender:            3 'Unknown/Invalid' kept, labeled 'Unknown'
--   A1Cresult / max_glu_serum: 'None' = test NOT performed → 'Not tested'
--                      (meaningful value, NOT missing)
--   eligibility:       exclude discharge 11,13,14,19,20,21 (expired/hospice)
--   readmit_30:        1 only when readmitted = '<30'
--   diag_1 groups:     grouping used in the original paper for this dataset
--  discharge_group: 30 IDs → 8 groups (Home, Home w/ services, Facility, Transferred, Left AMA, Unknown, Other, Excluded); ELSE 'Unmapped' = tripwire, expect 0
--   A1C: 83.3% not tested → usable as tested vs. not tested
--   glucose: 94.7% not tested → not analyzed
--   diag codes: no trailing zeros in source (e.g., 250.7); grouping uses 3-digit category, unaffected
USE readmissions;

CREATE OR REPLACE VIEW clean_encounters AS 
SELECT
    -- identifiers
    CAST(re.encounter_id AS UNSIGNED) AS encounter_id,   -- number: needed for correct ordering
    re.patient_nbr,                                       -- text: only grouped, never sorted
    CASE WHEN re.race = '?' THEN 'Unknown' ELSE re.race END AS race, 
    CASE WHEN re.gender = 'Unknown/Invalid' THEN 'Unknown' ELSE re.gender END AS gender,                                     
    
    -- demographics
    re.age,                                               -- keep bracket text e.g. '[70-80)'
    -- lookup IDs as numbers
    CAST(re.admission_type_id AS UNSIGNED) AS admission_type_id,
    CAST(re.discharge_disposition_id AS UNSIGNED) AS discharge_disposition_id,
    CAST(re.admission_source_id AS UNSIGNED) AS admission_source_id,
  

    -- utilization & stay (all whole numbers)
    CAST(re.time_in_hospital AS UNSIGNED)  AS time_in_hospital,
    CAST(re.num_lab_procedures AS UNSIGNED) AS num_lab_procedures,
    CAST(re.num_procedures AS UNSIGNED) AS num_procedures,
    CAST(re.num_medications AS UNSIGNED) AS num_medications,
    CAST(re.number_outpatient AS UNSIGNED) AS number_outpatient, 
    CAST(re.number_emergency AS UNSIGNED) AS number_emergency, 
    CAST(re.number_inpatient AS UNSIGNED) AS number_inpatient, 
    CAST(re.number_diagnoses AS UNSIGNED) AS number_diagnoses, 
 
    -- diagnosis codes stay TEXT
    re.diag_1, re.diag_2, re.diag_3,
	-- lab tests 
    CASE WHEN re.max_glu_serum = 'None' THEN 'Not tested' ELSE re.max_glu_serum END AS max_glu_serum,
    CASE WHEN re.A1Cresult = 'None' THEN 'Not tested' ELSE re.A1Cresult END AS A1Cresult,
    -- medication summary
    re.metformin,
    re.repaglinide,
    re.nateglinide,
    re.chlorpropamide,
    re.glimepiride,
    re.acetohexamide,
    re.glipizide,
    re.glyburide,
    re.tolbutamide,
    re.pioglitazone,
    re.rosiglitazone,
    re.acarbose,
    re.miglitol,
    re.troglitazone,
    re.tolazamide,
    re.examide,
    re.citoglipton,
    re.insulin,
    re.`glyburide-metformin`,
    re.`glipizide-metformin`,
    re.`glimepiride-pioglitazone`,
    re.`metformin-rosiglitazone`,
    re.`metformin-pioglitazone`,
    re.diabetesMed,
	re.`change`, 
    re.readmitted, 
    CASE WHEN re.readmitted = '<30' THEN 1 ELSE 0 END AS readmit_30,
	CASE WHEN re.discharge_disposition_id IN ('11','13','14','19','20','21') THEN 0 ELSE 1 END AS is_eligible,
	CASE WHEN re.diag_1 = '?'                              THEN 'Missing'
    	 WHEN re.diag_1 LIKE 'V%' OR re.diag_1 LIKE 'E%'    THEN 'Other'
    	 WHEN re.diag_1 LIKE '250%'                         THEN 'Diabetes'
   		 WHEN FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) BETWEEN 390 AND 459
      	 OR FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) = 785  THEN 'Circulatory'
      	 WHEN FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) BETWEEN 460 AND 519
      	 OR FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) = 786  THEN 'Respiratory'
      	 WHEN FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) BETWEEN 520 AND 579
      	 OR FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) = 787 THEN 'Digestive'
      	 WHEN FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) BETWEEN 800 AND 999 THEN 'Injury'
      	 WHEN FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) BETWEEN 710 AND 739 THEN 'Musculoskeletal'
      	 WHEN FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) BETWEEN 580 AND 629
      	 OR FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) = 788  THEN 'Genitourinary'
       	 WHEN FLOOR(CAST(re.diag_1 AS DECIMAL(6,2))) BETWEEN 140 AND 239 THEN 'Neoplasms'
         ELSE 'Other' END AS diag_1_group,
     CASE WHEN re.discharge_disposition_id IN ('11','13','14','19','20','21') THEN 'Excluded'
     	 WHEN re.discharge_disposition_id = '1' THEN 'Home'
     	 WHEN re.discharge_disposition_id IN ('6', '8') THEN 'Home with health services'
     	 WHEN re.discharge_disposition_id IN ('3', '4', '15', '22', '23', '24') THEN 'Facility'
     	 WHEN re.discharge_disposition_id IN ('2', '5', '10', '27', '28', '29', '30') THEN 'Transferred'
     	 WHEN re.discharge_disposition_id = '7' THEN 'Left AMA' 
     	 WHEN re.discharge_disposition_id IN ('18', '25', '26') THEN 'Unknown'
     	 WHEN re.discharge_disposition_id IN ('9', '12', '16', '17') THEN 'Other'
      	 ELSE 'Unmapped' END AS discharge_group,
	at.description AS admission_type_desc,
	asi.description AS source_desc,
	dd.description AS discharge_desc
FROM raw_encounters re
LEFT JOIN  admission_type AS at 
	ON at.admission_type_id = CAST(re.admission_type_id AS UNSIGNED)
LEFT JOIN admission_source AS asi
	ON asi.admission_source_id = CAST(re.admission_source_id AS UNSIGNED)
LEFT JOIN discharge_disposition AS dd 
	ON dd.discharge_disposition_id = CAST(re.discharge_disposition_id AS UNSIGNED);
    
   
-- Cleaned row count check
SELECT COUNT(*) AS row_count, 
SUM(ce.readmit_30) AS readmits, 
SUM(ce.is_eligible) AS eligible,
SUM(CASE WHEN ce.discharge_desc IS NULL THEN 1 ELSE 0 END) AS discharge_check,
SUM(CASE WHEN ce.source_desc IS NULL THEN 1 ELSE 0 END) AS source_check,
SUM(CASE WHEN ce.admission_type_desc IS NULL THEN 1 ELSE 0 END) AS admission_type_check
FROM clean_encounters ce;
-- returns 101,766, 11,357 and 99,343 and (0 | 0 | 0)

-- Converted field test
SELECT
	SUM(CASE WHEN re.encounter_id NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_encounter,
	SUM(CASE WHEN re.admission_type_id  NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_admission_type,
	SUM(CASE WHEN re.discharge_disposition_id NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_discharge_disposition,
    SUM(CASE WHEN re.admission_source_id  NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_admission_source,
    SUM(CASE WHEN re.time_in_hospital NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) as bad_time_in_hospital,
    SUM(CASE WHEN re.num_lab_procedures  NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_lab_procedures,
    SUM(CASE WHEN re.num_medications NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) as bad_medications, 
    SUM(CASE WHEN re.num_procedures NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_procedures,
    SUM(CASE WHEN re.number_outpatient  NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_outpatient,
    SUM(CASE WHEN re.number_emergency NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_emergency, 
    SUM(CASE WHEN re.number_inpatient  NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_inpatient,
	SUM(CASE WHEN re.number_diagnoses NOT REGEXP '^[0-9]+$' THEN 1 ELSE 0 END) AS bad_diagnosis 
FROM raw_encounters re;
-- Result all 0s

-- Cross Check
SELECT diag_1, COUNT(*) AS n
FROM raw_encounters
WHERE diag_1 <> '?'
  AND diag_1 NOT LIKE 'V%'
  AND diag_1 NOT LIKE 'E%'
  AND diag_1 NOT REGEXP '^[0-9]+(\\.[0-9]+)?$'
GROUP BY diag_1;
-- Blank result

SELECT diag_1_group, 
		COUNT(*) AS n,
		ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM clean_encounters
GROUP BY diag_1_group
ORDER BY n DESC;

-- circulatory is largest group at 29.9%, diabetes as primary diagnosis is only 8.6%
-- while other at 17.9%, respiratory at 14.2%, digestive at 9.3%, genitourinary at 5%,
-- musculoskeletal at 4.9%, neoplasms 3.4% and injury 6.9% and 21 missing in total
-- Sum is 101,766 confirmed 

SELECT discharge_group, COUNT(*)
FROM clean_encounters
GROUP BY discharge_group;
-- Home 60,234 | Facility 17,285 | Home w/ services 13,010 | Unknown 4,680 | Transferred 3,462 
-- | Excluded 2,423 | Left AMA 623 | Other 49 → sum 101,766
-- Excluded cross check
SELECT COUNT(*)
FROM clean_encounters
WHERE is_eligible = 0;
-- 2,423 (matches Excluded)
SELECT ROUND(100.0 * AVG(readmit_30), 1) AS eligible_rate
FROM clean_encounters
WHERE is_eligible = 1;
-- 11.4% eligible rate


-- Label reconcilliation
SELECT 
		SUM(CASE WHEN re.race = '?' THEN 1 ELSE 0 END) AS raw_race_count, 
		SUM(CASE WHEN re.gender = 'Unknown/Invalid' THEN 1 ELSE 0 END) AS raw_gender_count,
		SUM(CASE WHEN re.A1Cresult = 'None' THEN 1 ELSE 0 END) AS raw_a1c_count,
		SUM(CASE WHEN re.max_glu_serum  = 'None' THEN 1 ELSE 0 END) AS raw_glu_count
FROM raw_encounters re;
-- race: 2,273, gender: 3, a1c: 84748, glu: 96,420
SELECT 
		SUM(CASE WHEN ce.race = 'Unknown' THEN 1 ELSE 0 END) AS clean_race_count, 
		SUM(CASE WHEN ce.gender = 'Unknown' THEN 1 ELSE 0 END) AS clean_gender_count,
		SUM(CASE WHEN ce.A1Cresult = 'Not tested' THEN 1 ELSE 0 END) AS clean_a1c_count,
		SUM(CASE WHEN ce.max_glu_serum  = 'Not tested' THEN 1 ELSE 0 END) AS clean_glu_count
FROM clean_encounters ce;
-- race: 2,273, gender: 3, a1c: 84748, glu: 96420

SELECT re.encounter_id,
       re.time_in_hospital AS raw_time,  ce.time_in_hospital AS clean_time,
       re.race             AS raw_race,  ce.race,
       re.discharge_disposition_id AS raw_dd, ce.discharge_desc, ce.is_eligible,
       re.readmitted,      ce.readmit_30,
       re.diag_1,          ce.diag_1_group
FROM raw_encounters re
JOIN clean_encounters ce
  ON ce.encounter_id = CAST(re.encounter_id AS UNSIGNED)
  LIMIT 5;


SELECT re.encounter_id,
       re.time_in_hospital AS raw_time,  ce.time_in_hospital AS clean_time,
       re.race             AS raw_race,  ce.race,
       re.discharge_disposition_id AS raw_dd, ce.discharge_desc, ce.is_eligible,
       re.readmitted,      ce.readmit_30,
       re.diag_1,          ce.diag_1_group
FROM raw_encounters re
JOIN clean_encounters ce
  ON ce.encounter_id = CAST(re.encounter_id AS UNSIGNED)
WHERE re.discharge_disposition_id = '11' 
  LIMIT 1;
-- is eligible equal to 0

-- ============ VERIFICATION (clean_encounters) ============
-- 1. Row count / flags / join check:  101,766 | 11,357 | 99,343 | 0  ✓
-- 2. Converted fields (REGEXP):        all 0  ✓
-- 3. diag_1 numeric safety check:      no rows  ✓
-- 4. diag_1_group totals:              sum = 101,766  ✓
-- 5. Label reconciliation:             raw = clean for all 4  ✓
-- 6. Spot-check:                       5 rows reviewed  ✓
-- 7. Eligible 30-day rate:             11.4%
-- 8. 83.3% of encounters had no A1C test, and 94.7% had no glucose test ✓
-- 9. discharge_group totals:          sum = 101,766, no 'Unmapped' rows  ✓
-- 10. Excluded = is_eligible 0:       2,423 = 2,423  ✓