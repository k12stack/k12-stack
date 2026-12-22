#!/usr/bin/env python3
"""The made-up papers behind "Try a made-up one" in Scan a document (0310, 0311), for the demo district only.
Run: python3 scripts/build-doc-samples.py   (needs reportlab, pillow, python-docx and openpyxl). Writes app/samples/sample-*.
Every name, number and price here is invented. The orders are the demo district's own (PO-2304, PO-2305)."""
import io, os, random, zipfile
from docx import Document
from openpyxl import Workbook
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from reportlab.lib.pagesizes import letter
from reportlab.lib.utils import simpleSplit
from reportlab.pdfgen import canvas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'app', 'samples')
GOOD = [['ON-CALL ELECTRICAL SERVICES AGREEMENT',
 'This Agreement is entered into by and between Demo Independent School District (the "District") and Brightline Electrical (the "Contractor"). Effective date: January 4, 2027.',
 '1. Scope of work. The Contractor shall provide on-call electrical repair and preventive maintenance at District campuses, as described in Exhibit A.',
 '2. Term. The term of this Agreement begins January 4, 2027 and ends January 3, 2028. It does not renew without a new written agreement.',
 '3. Price. The District pays the hourly rates in Exhibit A. The total amount shall not exceed $120,000.00.',
 '4. Payment. The Contractor invoices monthly. The District pays each correct invoice within 30 days of receipt, as Chapter 2251, Government Code, requires.',
 '5. Termination. The District may terminate this Agreement for cause on 10 days written notice, or for convenience on 30 days written notice, and pays for work done to that day.',
 '6. Insurance. The Contractor keeps the insurance the District requires and gives a certificate before work starts.',
 '7. People on campus. Each worker with continuing duties and direct contact with students has a national criminal history review before starting. The District runs the review unless the Contractor is a qualified school contractor and certifies its own.',
 '8. State law verifications. The Contractor does not boycott Israel and will not boycott Israel during the term of the contract. The Contractor does not boycott energy companies and will not boycott energy companies during the term of the contract. The Contractor does not have a practice, policy, guidance, or directive that discriminates against a firearm entity or firearm trade association, and will not discriminate during the term of the contract against a firearm entity or firearm trade association.'],
 ['9. Felony notice. The Contractor states that no owner or operator has been convicted of a felony.',
 '10. Governing law. The laws of the State of Texas govern this Agreement. Venue is in the county where the District is located.',
 'IN WITNESS WHEREOF, the parties sign below.', 'Demo Independent School District', 'By: ______________________', 'Name: ____________________     Title: ___________________',
 'Brightline Electrical', 'By: ______________________', 'Name: ____________________     Title: ___________________',
 'Exhibit A', 'Hourly rates: journeyman $78.00, apprentice $46.00, emergency call $135.00.']]
DRAFT = ['SOFTWARE SUBSCRIPTION AGREEMENT',
 'This Agreement is between Lone Star School Supply ("Provider") and [INSERT CUSTOMER NAME] ("Customer").',
 '1. Services. Provider shall provide a hosted classroom ordering system described in Exhibit B.',
 '2. Fees. The total contract price is $148,500.00 for the initial term. The total annual fee is $52,000.00. Provider may increase its fees at any time.',
 '3. Payment. Customer shall pay each invoice net 60. Late amounts bear interest at 1.5% per month.',
 '4. Renewal. This Agreement shall automatically renew for successive one-year terms unless Customer gives notice.',
 '5. Indemnity. Customer shall indemnify, defend and hold harmless Provider from any claim arising from use of the service.',
 '6. Governing law. This Agreement is governed by the laws of the State of Delaware, and the courts of Delaware have exclusive jurisdiction.',
 '7. Claims. Any action must be brought within one year after the cause arises.',
 'Provider will store student records to run the service.', 'Provider: By: ______________________']

def pdf(name, title, pages, numbered=False):
    c = canvas.Canvas(os.path.join(OUT, name), pagesize=letter, invariant=1)
    c.setTitle(title); c.setAuthor('K12 Stack demo'); c.setSubject('Made-up sample')
    for n, lines in enumerate(pages, 1):
        y = 735
        for i, l in enumerate(lines):
            if isinstance(l, tuple):                       # a table row: (x, text) pairs
                c.setFont('Helvetica', 11)
                for x, t in l: c.drawString(x, y, t)
                y -= 20; continue
            head = i == 0 and n == 1
            font, size = ('Helvetica-Bold', 16) if head else ('Helvetica', 11)
            c.setFont(font, size)
            for part in simpleSplit(l, font, size, 480): c.drawString(66, y, part); y -= size * 1.4
            y -= 7
        c.setFont('Helvetica', 9); c.setFillGray(0.4)
        c.drawString(66, 40, 'Made-up sample for the K12 Stack demo.')
        if numbered: c.drawRightString(546, 40, f'Page {n} of {len(pages)}')
        c.setFillGray(0); c.showPage()
    c.save()

pdf('sample-invoice.pdf', 'Sample invoice', [['Coastal HVAC Supply', 'INVOICE', ((66, 'Invoice No: CH-90001'), (330, 'Invoice Date: 12/04/2026')), ((66, 'Bill To: Demo ISD'), (330, 'Purchase Order: PO-2304')),
  ((66, 'Description'), (330, 'Qty'), (450, 'Amount')), ((66, 'Rooftop unit, 10 ton, with curb'), (330, '1'), (450, '$41,000.00')), ((330, 'Subtotal'), (450, '$41,000.00')), ((330, 'Sales Tax'), (450, '$0.00')), ((330, 'Total Due'), (450, '$41,000.00')),
  'Terms: Net 30. Please remit to 1200 Harbor Road, Houston, Texas.']])
pdf('sample-quote.pdf', 'Sample quote', [['Brightline Electrical', 'QUOTATION', ((66, 'Quote No: Q-5518'), (330, 'Date: December 1, 2026')), 'Prepared for: Demo ISD Maintenance', ((66, 'Panel replacement, 200 amp'), (330, '1'), (450, '$8,450.00')),
  ((330, 'Total'), (450, '$8,450.00')), 'Valid until 01/15/2027']])
pdf('sample-contract.pdf', 'Sample contract', GOOD, numbered=True)

# A photographed receipt: printed text, a little tilt, blur and shadow, no text layer.
random.seed(1295)
font = lambda s, b=False: ImageFont.truetype(f'/usr/share/fonts/truetype/dejavu/DejaVuSansMono{"-Bold" if b else ""}.ttf', s)
im = Image.new('L', (900, 1250), 252); d = ImageDraw.Draw(im); y = 60
for t, s, b in [('HILL COUNTRY HARDWARE', 44, True), ('Store # 114   Register 3', 32, False), ('12/03/2026  10:42 AM', 32, False), ('', 20, False), ('SALES RECEIPT', 38, True), ('Extension cord 25 ft    24.99', 32, False), ('Cable ties               8.49', 32, False),
                ('Subtotal                33.48', 32, False), ('Sales tax                2.76', 32, False), ('TOTAL                  $36.24', 36, True), ('', 20, False), ('VISA ending in 4417', 32, False), ('Approval code 004413', 32, False), ('', 20, False), ('Thank you', 32, False), ('Made-up sample', 24, False)]:
    d.text((70, y), t, font=font(s, b), fill=25); y += int(s * 1.9)
im = im.rotate(-1.2, resample=Image.BICUBIC, expand=True, fillcolor=228).filter(ImageFilter.GaussianBlur(0.7))
im.save(os.path.join(OUT, 'sample-receipt.png'), optimize=True)

def steady(path):
    """The same bytes every time: fixed dates inside the zip."""
    src = zipfile.ZipFile(io.BytesIO(open(path, 'rb').read()))
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
        for n in src.namelist():
            b = src.read(n)
            z.writestr(zipfile.ZipInfo(n, (2026, 12, 1, 0, 0, 0)), b, zipfile.ZIP_DEFLATED)

wb = Workbook(); ws = wb.active; ws.title = 'Packing slip'
for r in [['Lone Star Technology Supply'], ['PACKING SLIP'], ['Ship Date', '12/05/2026', 'PO Number: PO-2305'], ['Ship To: Technology depot, Demo ISD'], ['Item', 'Description', 'Ordered', 'Shipped', 'Backordered'], ['T-HDMI', 'HDMI cable, 10 ft', 60, 40, 20], ['Carrier: ground', 'Tracking: made up']]: ws.append(r)
import datetime
wb.properties.created = wb.properties.modified = datetime.datetime(2026, 12, 1); wb.properties.creator = 'K12 Stack demo'
p = os.path.join(OUT, 'sample-packing-slip.xlsx'); wb.save(p); steady(p)

doc = Document(); doc.core_properties.author = 'K12 Stack demo'; doc.core_properties.created = doc.core_properties.modified = datetime.datetime(2026, 12, 1)
for i, l in enumerate(DRAFT): doc.add_heading(l, 1) if i == 0 else doc.add_paragraph(l)
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
ins = OxmlElement('w:ins')
for k, v in (('w:id', '1'), ('w:author', 'Vendor'), ('w:date', '2026-12-01T00:00:00Z')): ins.set(qn(k), v)
run = OxmlElement('w:r'); t = OxmlElement('w:t'); t.text = ' Fees are not refundable.'; t.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve'); run.append(t); ins.append(run)
doc.paragraphs[3]._p.append(ins)
p = os.path.join(OUT, 'sample-contract-draft.docx'); doc.save(p); steady(p)
print('Samples written to app/samples')
