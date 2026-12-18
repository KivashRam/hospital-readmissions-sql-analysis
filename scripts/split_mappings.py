import csv
from pathlib import Path
BASE = Path(__file__).resolve().parent.parent
RAW = BASE / 'data' / 'raw' / 'IDS_mapping.csv'
LOOKUPS = BASE / 'data' / 'lookups'
sections= {
    "admission_type_id": [],
    "discharge_disposition_id": [],
    "admission_source_id": [] 
}

with open(RAW, mode='r', newline='', encoding='utf-8') as file:
    reader = csv.reader(file)
    current_section = None
    for row in reader:
        if not row or row[0].strip() == "":
            continue
        if row[0].strip() in sections:
            current_section = row[0].strip() 
            continue
        id_val = int(row[0].strip())
        desc = row[1].strip() if len(row) > 1 else ""
        sections[current_section].append([id_val, desc])

for section_name, rows in sections.items():
    print(f"{section_name}: {len(rows)} ")
    for id_val, desc in rows:
        print(id_val, desc) 


for section_name, rows in sections.items():
    path = LOOKUPS / f"{section_name}.csv"
    with open(path, mode='w', newline='', encoding='utf-8') as out_file:
        writer = csv.writer(out_file)
        writer.writerow([section_name, "description"])
        writer.writerows(rows)
