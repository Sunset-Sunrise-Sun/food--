#!/usr/bin/env python3
"""Generate the initial Excel collection workbook for 中深觅食 V1.0.

Requires: openpyxl
Run: python generate_food_data_template.py
Output: food_data_template.xlsx in this directory.
"""
from pathlib import Path

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.utils import get_column_letter


RESTAURANT_HEADERS = [
    "import_code", "name", "address", "latitude", "longitude",
    "location_source", "location_accuracy_m", "location_note",
    "description", "source_url",
]
DISH_HEADERS = [
    "import_code", "restaurant_import_code", "dish_name", "category_name",
    "description", "price", "initial_score", "source_url",
]
CATEGORY_HEADERS = ["category_name", "description", "sort_order"]


def setup_sheet(ws, headers, widths, last_row=101):
    ws.append(headers)
    ws.freeze_panes = "A2"
    ws.auto_filter.ref = f"A1:{get_column_letter(len(headers))}{last_row}"
    ws.row_dimensions[1].height = 26
    for col, (header, width) in enumerate(zip(headers, widths), start=1):
        cell = ws.cell(row=1, column=col)
        cell.fill = PatternFill("solid", fgColor="2F5597")
        cell.font = Font(name="等线", bold=True, color="FFFFFF")
        cell.alignment = Alignment(horizontal="center", vertical="center")
        ws.column_dimensions[get_column_letter(col)].width = width


def main():
    wb = Workbook()
    restaurants = wb.active
    restaurants.title = "restaurants"
    dishes = wb.create_sheet("dishes")
    categories = wb.create_sheet("categories")

    setup_sheet(
        restaurants, RESTAURANT_HEADERS,
        [16, 24, 36, 16, 16, 28, 20, 30, 34, 32],
    )
    setup_sheet(dishes, DISH_HEADERS, [16, 22, 24, 20, 34, 14, 16, 32])
    setup_sheet(categories, CATEGORY_HEADERS, [24, 40, 16], last_row=2)

    for i in range(1, 101):
        restaurants.cell(row=i + 1, column=1, value=f"R{i:04d}")
        dishes.cell(row=i + 1, column=1, value=f"D{i:04d}")

    lat = DataValidation(type="decimal", operator="between", formula1="-90", formula2="90", allow_blank=True)
    lon = DataValidation(type="decimal", operator="between", formula1="-180", formula2="180", allow_blank=True)
    price = DataValidation(type="decimal", operator="greaterThanOrEqual", formula1="0", allow_blank=True)
    score = DataValidation(type="decimal", operator="between", formula1="1", formula2="5", allow_blank=True)
    restaurants.add_data_validation(lat)
    restaurants.add_data_validation(lon)
    dishes.add_data_validation(price)
    dishes.add_data_validation(score)
    lat.add("D2:D101")
    lon.add("E2:E101")
    price.add("F2:F101")
    score.add("G2:G101")

    for ws in (restaurants, dishes, categories):
        ws.sheet_view.showGridLines = True
        for row in ws.iter_rows(min_row=2):
            for cell in row:
                cell.font = Font(name="等线", size=10)
                cell.alignment = Alignment(vertical="center")

    output = Path(__file__).with_name("food_data_template.xlsx")
    wb.save(output)
    print(f"Generated: {output}")


if __name__ == "__main__":
    main()
