-- 05_Excel_Export.sql — row-level export for the Excel check
-- Source: clean_encounters. Grain: 1 row per encounter (all 101,766).
-- Output: excel_check_export.csv (not uploaded: row-level data)
USE readmissions;

SELECT ce.encounter_id, 
	   ce.patient_nbr,
	   ce.discharge_disposition_id, 
	   ce.number_inpatient, 
	   ce.readmitted, 
	   ce.is_eligible, 
	   ce.readmit_30 
FROM clean_encounters ce;