#!/usr/bin/env python3
"""The made-up records behind the Release screen's demo (0371), for the demo district only.
Run: python3 scripts/build-pir-samples.py   (needs reportlab, pillow, pdftoppm and node). Writes app/samples/pir-*.pdf.
Every name, number and price is invented. The released copy is made the way the browser makes one: each page drawn as a
picture, the boxes painted into the picture, and a new file of nothing but those pictures (app/picture-pdf.js)."""
import io, json, os, subprocess, tempfile
from PIL import Image, ImageDraw
from reportlab.lib.pagesizes import letter
from reportlab.pdfgen import canvas

OUT = os.path.join(os.path.dirname(__file__), '..', 'app', 'samples')
W, H = letter

def paper(name, title, pages):
    """pages: lists of (text, size, bold, gap)."""
    path = os.path.join(OUT, name)
    c = canvas.Canvas(path, pagesize=letter, invariant=1)
    c.setTitle(title)
    for page in pages:
        c.setFont('Helvetica', 9); c.drawString(60, 752, 'Demo ISD (synthetic)')
        y = 720
        for line in page:
            text, size, bold, gap = (line + (11, False, None))[:4] if isinstance(line, tuple) and len(line) == 1 else (line if len(line) == 4 else line + (None,) * (4 - len(line)))
            size = size or 11
            c.setFont('Helvetica-Bold' if bold else 'Helvetica', size); c.drawString(60, y, text); y -= gap or size + 7
        c.setFont('Helvetica', 8); c.drawString(60, 30, 'SAMPLE - synthetic demo document')
        c.showPage()
    c.save()
    return path

def released(name, source, marks):
    """marks: {page: [(x, y, w, h)]} in fractions of the page, as the database keeps them."""
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(['pdftoppm', '-r', '120', '-png', source, os.path.join(tmp, 'p')], check=True)
        pages = []
        for n, f in enumerate(sorted(os.listdir(tmp)), 1):
            im = Image.open(os.path.join(tmp, f)).convert('RGB'); d = ImageDraw.Draw(im)
            for x, y, w, h in marks.get(n, []):
                d.rectangle([x * im.width - 1, y * im.height - 1, (x + w) * im.width + 1, (y + h) * im.height + 1], fill='black')
            j = os.path.join(tmp, f + '.jpg'); im.save(j, 'JPEG', quality=70, subsampling=2); pages.append(j)
        js = ("import{readFileSync as r,writeFileSync as w}from'node:fs';import{buildPicturePdf as b,cleanJpeg as c,checkPicturePdf as k}from'%s';"
              "const out=b(%s.map(f=>({jpeg:c(new Uint8Array(r(f))),w:%s,h:%s})));if(!k(out).ok)throw new Error(k(out).why);w('%s',out);"
              % (os.path.abspath(os.path.join(OUT, '..', 'picture-pdf.js')), json.dumps(pages), W, H, os.path.abspath(os.path.join(OUT, name))))
        subprocess.run(['node', '--input-type=module', '-e', js], check=True)

paper('pir-routing-email.pdf', 'Email: routing software terms (demo)', [[
    ('RE: Routing software contract terms', 16, True, 30),
    ('From: purchasing@sample-isd.example', 11, False, 18), ('To: sales@sample-vendor.example', 11, False, 18), ('Date: August 2', 11, False, 30),
    ('Thank you for the revised terms. Two things before we sign.', 11, False, 24),
    ('1. The price holds for three years, with no fee to add a campus.', 11, False, 18),
    ('2. Support answers the phone from 5:30 AM on school days.', 11, False, 30),
    ('On the problem from the trial: the morning route left a rider behind on Tuesday. The rider is', 11, False, 18),
    ('student Jamal Whitaker, student ID 4471902. The parent, Denise Whitaker, called from', 11, False, 18),
    ('(555) 010-0142 and wrote from denise.whitaker@example.com.', 11, False, 18),
    ('Please say what the software does when a stop is moved the same morning.', 11, False, 30),
    ('Purchasing, Demo ISD', 11, False, 18)], [
    ('Page 2: the terms we asked to change', 14, True, 28),
    ('Section 4. The district owns its data and may take it out at any time, in a common format.', 11, False, 18),
    ('Section 7. The vendor tells the district of a breach within 24 hours.', 11, False, 18),
    ('Section 9. No renewal without the district saying so in writing.', 11, False, 18)]])
paper('pir-salary-schedule.pdf', 'Teacher salary schedule (demo)', [[
    ('Teacher salary schedule, adopted', 16, True, 34), ('Sample figures. No district pays them.', 11, False, 30)]
    + [(f'Step {s}      ${a:,}', 11, False, 18) for s, a in [(0, 58000), (1, 58400), (2, 58850), (3, 59300), (4, 59800), (5, 60350)]]
    + [('', 11, False, 12), ('Coaching stipends', 14, True, 26), ('Head coach, middle school      $2,400', 11, False, 18), ('Assistant coach, middle school      $1,500', 11, False, 18)]])
notes = paper('pir-bus-stop-notes.pdf', 'Bus stop change notes (demo)', [[
    ('Bus stop change, Cedar and 4th', 16, True, 32),
    ('The stop at Cedar and 4th moved one block east on October 6, away from the road work.', 11, False, 18),
    ('Eleven riders use it. Families were told by message on October 3.', 11, False, 28),
    ('Notes from calls', 13, True, 24),
    ('Student Priscilla Moreno, student ID 5520817, needs the lift. Her mother asked for the old stop.', 11, False, 18),
    ('The driver reports the new stop is well lit and has a sidewalk on both sides.', 11, False, 28),
    ('Decision: the new stop stays until the road work ends.', 11, False, 18)]])
released('pir-bus-stop-notes-released.pdf', notes, {1: [(0.095, 0.2055, 0.475, 0.022)]})
