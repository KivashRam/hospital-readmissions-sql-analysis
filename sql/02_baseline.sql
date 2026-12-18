-- 02_baseline.sql — raw data profile, BEFORE any cleaning
-- BASELINE FACTS
--   rows:                101,766
--   distinct encounters: 101,766
--   distinct patients:   71,518
--   readmitted:          NO 54,864 / >30 35,545 / <30 11,357
--   max visits per patient: 40 (1 patient)
--   missing: weight 96.9%, med_specialty 49.1%, payer 39.6%, race 2.2%
--   expired/hospice encounters: 2,423 → eligible cohort 99,343
--   lookup coverage: all IDs match (source ID 16 unused)
USE readmissions;

-- Grain check 
-- My prediction is that encouter id is unique hence the two counts should match 
SELECT COUNT(*) AS unfilter_count, COUNT(DISTINCT encounter_id) AS distinct_encounter_count
FROM raw_encounters re;
-- Returned 101,766 for both

-- Patients vs encounters 
-- my prediction is that it will be 70%-80% distinct 
SELECT COUNT(DISTINCT re.patient_nbr)
FROM raw_encounters re 
;
-- 71,518 distinct patients 

WITH per_patient AS (
	SELECT patient_nbr, count(*) AS visits
	FROM raw_encounters re
	GROUP BY re.patient_nbr 
)

SELECT visits, COUNT(*) AS patients 
FROM per_patient 
GROUP BY visits 
ORDER BY visits
;
-- 54745 patients had 1 visit, the largest visit count is 40 with a total of 1 patient, 
-- largest with more than one patient is 23 visits and sum total equal to matching 71,518

-- Readmitted breakdown 
-- predicted lower than 15% for <30 
SELECT re.readmitted, COUNT(*) as n,
		ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) as pct
FROM raw_encounters re 
GROUP BY re.readmitted 
ORDER BY n DESC;
-- <30 readmitted percent is 11.2

-- Missing value profile 
-- Weight is definitely the most missing column, and race is least unsure about the other two
SELECT 
	SUM(CASE WHEN re.race  = '?' THEN 1 ELSE 0 END) AS race_missing, 
	SUM(CASE WHEN re.weight  = '?' THEN 1 ELSE 0 END) AS weight_missing, 
	SUM(CASE WHEN re.payer_code  = '?' THEN 1 ELSE 0 END) AS payer_code_missing,
	SUM(CASE WHEN re.medical_specialty  = '?' THEN 1 ELSE 0 END) AS medical_specialty_missing, 
	COUNT(*) AS total_rows
FROM raw_encounters re;
-- Weight missing 98,569, medical specialty missing 49,949, payer code missing 40,256, race missing 2,273.

SELECT re.gender, COUNT(*) AS count
FROM raw_encounters re 
GROUP BY re.gender;
-- 3 unknown/invalid gender entries

-- Lookup coverage

SELECT re.admission_source_id, COUNT(*)
FROM raw_encounters AS re
LEFT JOIN admission_source AS aso ON aso.admission_source_id  = CAST(re.admission_source_id AS UNSIGNED)
WHERE aso.admission_source_id  IS NULL 
GROUP BY re.admission_source_id;

SELECT re.admission_type_id, COUNT(*)
FROM raw_encounters AS re
LEFT JOIN admission_type AS t ON t.admission_type_id = CAST(re.admission_type_id AS UNSIGNED)
WHERE t.admission_type_id IS NULL 
GROUP BY re.admission_type_id;

SELECT re.discharge_disposition_id, COUNT(*)
FROM raw_encounters AS re
LEFT JOIN discharge_disposition AS dd ON dd.discharge_disposition_id = CAST(re.discharge_disposition_id AS UNSIGNED)
WHERE dd.discharge_disposition_id IS NULL 
GROUP BY re.discharge_disposition_id;
-- No return counts from any of the three

-- Encounters per missing label 
SELECT t.admission_type_id, t.description, COUNT(*) AS n
FROM raw_encounters AS re
LEFT JOIN admission_type t 
	ON CAST(re.admission_type_id AS UNSIGNED) = t.admission_type_id 
GROUP BY t.admission_type_id, t.description 
ORDER BY n DESC;
-- 6-Null: 5,291, 5-Not available: 4,785, 8-Not mapped: 320 

SELECT t.admission_source_id, t.description, COUNT(*) AS n
FROM raw_encounters AS re
LEFT JOIN admission_source t 
	ON CAST(re.admission_source_id AS UNSIGNED) = t.admission_source_id 
GROUP BY t.admission_source_id, t.description 
ORDER BY n DESC;
-- 17-Null: 6,781, 20-Not Mapped: 161, 9-Not available: 125

SELECT dd.discharge_disposition_id, dd.description, COUNT(*) AS n
FROM raw_encounters AS re
LEFT JOIN discharge_disposition dd 
	ON CAST(re.discharge_disposition_id AS UNSIGNED) = dd.discharge_disposition_id 
GROUP BY dd.discharge_disposition_id, dd.description 
ORDER BY n DESC;
-- 18-Null: 3,691, 25-Not mapped: 989

-- Expired and hospice preview
SELECT re.discharge_disposition_id, re.readmitted, COUNT(*) AS n
FROM raw_encounters AS re
WHERE re.discharge_disposition_id IN ('11', '13', '14', '19', '20', '21')
GROUP BY re.discharge_disposition_id, re.readmitted 
ORDER BY re.discharge_disposition_id, re.readmitted; 

-- | Discharge ID | Disposition Description                 | Readmitted | Encounters |
-- | :----------- | :-------------------------------------- | :--------- | ---------: |
-- | 11           | Expired                                 | NO         |      1,642 |
-- | 13           | Hospice / home                          | <30        |         19 |
-- | 13           | Hospice / home                          | >30        |         36 |
-- | 13           | Hospice / home                          | NO         |        344 |
-- | 14           | Hospice / medical facility              | <30        |         24 |
-- | 14           | Hospice / medical facility              | >30        |          7 |
-- | 14           | Hospice / medical facility              | NO         |        341 |
-- | 19           | Expired at home (Medicaid only, hospice)| NO         |          8 |
-- | 20           | Expired in a medical facility (hospice) | NO         |          2 |

