from pathlib import Path
import csv

BASE = Path(__file__).resolve().parent.parent
RAW = BASE / 'data' / 'raw' / 'diabetic_data.csv'

with open(RAW, mode='r', newline='', encoding='utf-8') as file:
    reader = csv.reader(file)
    header = next(reader, 'no header')
    print(len(header))
    print(header)