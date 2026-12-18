-- 01_setup.sql — create database, raw table (all text), import + verify
CREATE DATABASE readmissions;
USE readmissions;

CREATE TABLE raw_encounters (
  encounter_id VARCHAR(20), patient_nbr VARCHAR(20),
  race VARCHAR(50), gender VARCHAR(30), age VARCHAR(20), weight VARCHAR(20),
  admission_type_id VARCHAR(10), discharge_disposition_id VARCHAR(10),
  admission_source_id VARCHAR(10), time_in_hospital VARCHAR(10),
  payer_code VARCHAR(10), medical_specialty VARCHAR(100),
  num_lab_procedures VARCHAR(10), num_procedures VARCHAR(10),
  num_medications VARCHAR(10), number_outpatient VARCHAR(10),
  number_emergency VARCHAR(10), number_inpatient VARCHAR(10),
  diag_1 VARCHAR(10), diag_2 VARCHAR(10), diag_3 VARCHAR(10),
  number_diagnoses VARCHAR(10), max_glu_serum VARCHAR(10), A1Cresult VARCHAR(10),
  metformin VARCHAR(10), repaglinide VARCHAR(10), nateglinide VARCHAR(10),
  chlorpropamide VARCHAR(10), glimepiride VARCHAR(10), acetohexamide VARCHAR(10),
  glipizide VARCHAR(10), glyburide VARCHAR(10), tolbutamide VARCHAR(10),
  pioglitazone VARCHAR(10), rosiglitazone VARCHAR(10), acarbose VARCHAR(10),
  miglitol VARCHAR(10), troglitazone VARCHAR(10), tolazamide VARCHAR(10),
  examide VARCHAR(10), citoglipton VARCHAR(10), insulin VARCHAR(10),
  `glyburide-metformin` VARCHAR(10), `glipizide-metformin` VARCHAR(10),
  `glimepiride-pioglitazone` VARCHAR(10), `metformin-rosiglitazone` VARCHAR(10),
  `metformin-pioglitazone` VARCHAR(10),
  `change` VARCHAR(10), diabetesMed VARCHAR(10), readmitted VARCHAR(10)
);
-- data imported via dbeaver csv wizard

SELECT COUNT(*) AS header_count
FROM INFORMATION_SCHEMA.COLUMNS
WHERE table_name = 'raw_encounters'
  AND table_schema = DATABASE();
-- expect 50
-- result 50 ✓
SELECT COUNT(*) 
FROM raw_encounters;
-- expect 101,766
-- result 101,766 ✓

SELECT * FROM raw_encounters LIMIT 10;
-- visual checking columns 

SELECT diag_1 FROM raw_encounters WHERE diag_1 LIKE 'V%' LIMIT 5;	
-- V-codes intact?
-- intact ✓
SELECT diag_1 FROM raw_encounters WHERE diag_1 LIKE '%.%0' LIMIT 10;
-- codes ending in 0 kept their trailing zero?
-- no codes ending in 0 in source; see README

SELECT COUNT(*) FROM admission_type AS at;          -- expect 8, result 8
SELECT COUNT(*) FROM discharge_disposition AS dd;   -- expect 30, result 30
SELECT COUNT(*) FROM admission_source AS asi;        -- expect 25, result 25
-- Lookup CSVs (data/lookups/) imported via DBeaver into tables:
--   admission_type, discharge_disposition, admission_source (INT id, VARCHAR description)

SELECT * FROM discharge_disposition
WHERE discharge_disposition_id IN (19, 20, 21);
-- descriptions should be complete, commas included
-- commas intact ✓
SELECT readmitted, LENGTH(readmitted) AS len, COUNT(*) AS n
FROM raw_encounters
GROUP BY readmitted;
-- 11.2% 30 day readmissions proportion rate raw 	
-- NO 54,864 / >30 35,545 / <30 11,357
