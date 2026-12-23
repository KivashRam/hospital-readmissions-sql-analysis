-- 06_powerbi_export.sql — row-level export for the Power BI dashboard
-- Source: clean_encounters. Grain: 1 row per eligible encounter.
-- Output: power_bi_export.csv (not uploaded: row-level data)
USE readmissions;
WITH ranked AS (
				SELECT patient_nbr, encounter_id, readmit_30, number_inpatient, diag_1_group, discharge_group,
           ROW_NUMBER() OVER(PARTITION BY patient_nbr
                              ORDER BY encounter_id) AS visit_seq
    FROM clean_encounters
    WHERE is_eligible = 1
),
bucketed AS (
    SELECT encounter_id, readmit_30, number_inpatient, diag_1_group, discharge_group,
    		
 		   CASE WHEN visit_seq = 1 THEN 1 ELSE 0 END AS first_eligible_encounter,
           CASE WHEN number_inpatient = 0 THEN '0'
                WHEN number_inpatient = 1 THEN '1'
                WHEN number_inpatient = 2 THEN '2'
                WHEN number_inpatient = 3 THEN '3'
                ELSE '4+'
           END AS prior_inpatient,
           CASE WHEN number_inpatient >= 4 THEN 4
                ELSE number_inpatient
           END AS sort_key
    FROM ranked
)

SELECT  encounter_id, 
		readmit_30, 
		first_eligible_encounter, 
		prior_inpatient, 
		sort_key, 
		diag_1_group, 
		discharge_group
FROM bucketed;
/* SELECT COUNT(*), COUNT(DISTINCT encounter_id) AS encounter_count, 
		SUM(readmit_30) AS readmit_count, 
		SUM(first_eligible_encounter) AS first_eligible_count,
		SUM(readmit_30 * first_eligible_encounter) AS flag_check
FROM bucketed; */ 

-- check (swap in for the final SELECT to run):
--   rows 99,343 ✓ | distinct encounter_id 99,343 ✓ | readmits 11,314 ✓
--   first encounters 69,990 ✓ | first-encounter readmits 6,285 ✓