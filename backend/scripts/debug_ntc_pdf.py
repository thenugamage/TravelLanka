"""
Quick debug script — dumps raw table content from the NTC PDF so we can
see exactly what column names and city names are used.
Run: python scripts/debug_ntc_pdf.py
"""
import io
import requests
import pdfplumber

PDF_URL = "https://ntc.gov.lk/bus_fare/2026/March/Inter Provincial Full Bus Fare.pdf"
HEADERS = {"User-Agent": "Mozilla/5.0"}

print("Downloading PDF...")
content = requests.get(PDF_URL, headers=HEADERS, timeout=30).content
print(f"Downloaded {len(content):,} bytes\n")

with pdfplumber.open(io.BytesIO(content)) as pdf:
    for page_num, page in enumerate(pdf.pages, start=1):
        print(f"\n{'='*60}")
        print(f"PAGE {page_num}")
        print(f"{'='*60}")

        tables = page.extract_tables()
        if tables:
            for t_num, table in enumerate(tables, start=1):
                print(f"\n  TABLE {t_num} ({len(table)} rows):")
                for i, row in enumerate(table[:8]):  # show first 8 rows
                    print(f"    Row {i}: {row}")
        else:
            text = page.extract_text() or ""
            print("  No tables — raw text (first 500 chars):")
            print("  " + text[:500].replace("\n", "\n  "))

        if page_num >= 2:  # only inspect first 2 pages
            break
