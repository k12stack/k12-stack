"""Writes the bulk-import workbook: a How to use sheet plus one sheet per import kind.
Called by build_templates.py."""
from openpyxl import Workbook
from openpyxl.comments import Comment
from openpyxl.styles import Alignment, Font, PatternFill, Border, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.datavalidation import DataValidation

FONT = 'Arial'
REQ = PatternFill('solid', start_color='FFF2CC')      # required column header
OPT = PatternFill('solid', start_color='DDEBF7')      # optional column header
EX = Font(name=FONT, italic=True, color='808080')
THIN = Border(bottom=Side(style='thin', color='808080'))

LOAD_ORDER = ['org_units', 'roles', 'people', 'org_units (again, with heads)', 'approval_paths', 'settings', 'records',
              'vendors', 'contracts', 'budgets', 'assets', 'inventory', 'inspection_points', 'venues', 'blackouts',
              'capital_projects', 'project_budgets', 'reservations']

def options(t):
    if '|' not in t:
        return None
    opts = [o.strip() for o in t.split('|')]
    return opts if all(o and ' ' not in o or o in ('As is', 'Assistant Director') for o in opts) else opts

def build(kinds, path):
    wb = Workbook()
    ws = wb.active
    ws.title = 'How to use'
    ws['A1'] = 'K12 Stack bulk import templates'
    ws['A1'].font = Font(name=FONT, bold=True, size=14)
    lines = [
        'Each sheet loads one kind of data. Fill a sheet, then upload it on the Core > Import screen (or save the sheet as CSV).',
        'Every upload is checked first. Nothing is saved until every row passes; problems are listed by row.',
        'Uploads run with your own permissions: you can load only what you could enter by hand.',
        'Do not rename or reorder the header row. Leave optional cells blank when you have nothing to enter.',
        'Dates are YYYY-MM-DD. Date-times are YYYY-MM-DD HH:MM in the district time zone. Money is a plain number (no $ or commas).',
    ]
    for i, t in enumerate(lines, start=3):
        ws.cell(row=i, column=1, value=t).font = Font(name=FONT)
    r = 9
    ws.cell(row=r, column=1, value='Legend').font = Font(name=FONT, bold=True)
    ws.cell(row=r + 1, column=1, value='Required column').fill = REQ
    ws.cell(row=r + 2, column=1, value='Optional column').fill = OPT
    c = ws.cell(row=r + 3, column=1, value='Example row (grey italic): replace it with your data, or leave it; an unchanged example row is skipped')
    c.font = EX
    ws.cell(row=r + 4, column=1, value='Hover a header for what to enter. Dropdowns appear where only certain values are allowed.').font = Font(name=FONT)
    r += 6
    ws.cell(row=r, column=1, value='Load in this order (later sheets refer to earlier ones)').font = Font(name=FONT, bold=True)
    for i, k in enumerate(LOAD_ORDER, start=1):
        ws.cell(row=r + i, column=1, value=f'{i}. {k}').font = Font(name=FONT)
    r += len(LOAD_ORDER) + 2
    for j, h in enumerate(['Sheet', 'Loads', 'Who can load it'], start=1):
        cell = ws.cell(row=r, column=j, value=h)
        cell.font = Font(name=FONT, bold=True)
        cell.border = THIN
    for k in kinds:
        r += 1
        ws.cell(row=r, column=1, value=k['title']).font = Font(name=FONT)
        ws.cell(row=r, column=2, value=k['description']).font = Font(name=FONT)
        ws.cell(row=r, column=3, value=k['who']).font = Font(name=FONT)
        ws.cell(row=r, column=2).alignment = Alignment(wrap_text=True, vertical='top')
    ws.column_dimensions['A'].width = 34
    ws.column_dimensions['B'].width = 90
    ws.column_dimensions['C'].width = 30

    for k in kinds:
        s = wb.create_sheet(k['title'][:31])
        for j, col in enumerate(k['columns'], start=1):
            h = s.cell(row=1, column=j, value=col['name'])
            h.font = Font(name=FONT, bold=True)
            h.fill = REQ if col['required'] else OPT
            h.border = THIN
            note = f"{'Required' if col['required'] else 'Optional'}. {col['type']}."
            if col['help']:
                note += f"\n{col['help']}"
            h.comment = Comment(note, 'K12 Stack', width=260, height=110)
            e = s.cell(row=2, column=j, value=col['example'] if col['example'] != '' else None)
            e.font = EX
            e.number_format = '@'
            width = max(len(col['name']), len(str(col['example'])), 10) + 4
            s.column_dimensions[get_column_letter(j)].width = min(width, 48)
            opts = options(col['type'])
            if opts and len(','.join(opts)) < 250:
                dv = DataValidation(type='list', formula1='"' + ','.join(opts) + '"', allow_blank=True)
                dv.error = 'Choose a value from the list.'
                dv.errorTitle = col['name']
                s.add_data_validation(dv)
                dv.add(f'{get_column_letter(j)}2:{get_column_letter(j)}5001')
            for row in range(3, 50):
                s.cell(row=row, column=j).number_format = '@'
        s.freeze_panes = 'A2'
    wb.save(path)
