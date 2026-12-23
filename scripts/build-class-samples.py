#!/usr/bin/env python3
"""The made-up class files of the demo district (demo_classroom.sql): a worksheet and three students' work on it.
Run: python3 scripts/build-class-samples.py   (needs reportlab and pillow). Writes app/samples/class-*.
Every word is invented. No real student's work or handwriting is copied."""
import os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from reportlab.lib.pagesizes import letter
from reportlab.pdfgen import canvas

OUT = os.path.join(os.path.dirname(__file__), '..', 'app', 'samples')
FONT = '/usr/share/fonts/truetype/freefont/FreeSansOblique.ttf'

def worksheet():
    c = canvas.Canvas(os.path.join(OUT, 'class-fractions-worksheet.pdf'), pagesize=letter, invariant=1)
    c.setTitle('Comparing fractions'); c.setAuthor('Demo district (made up)')
    c.setFont('Helvetica-Bold', 20); c.drawString(72, 720, 'Comparing fractions')
    c.setFont('Helvetica', 12); c.drawString(72, 700, 'Name ______________________     Math, Grade 3     (made-up worksheet)')
    y = 655
    for n, (q, parts) in enumerate([('Mark 3/4 on the number line.', 4), ('Mark 2/6 and 5/6. Which is greater?', 6), ('Draw a line of your own to show 1/2 and 2/4.', 0)], 1):
        c.setFont('Helvetica', 14); c.drawString(72, y, f'{n}. {q}')
        c.line(90, y - 50, 500, y - 50)
        for i in range(parts + 1) if parts else []:
            x = 90 + 410 * i / parts; c.line(x, y - 58, x, y - 42)
        c.setFont('Helvetica', 11); c.drawString(86, y - 75, '0'); c.drawString(496, y - 75, '1')
        y -= 130
    c.setFont('Helvetica', 14); c.drawString(72, y, '4. Pat says 1/8 is greater than 1/4 because 8 is greater than 4.')
    c.drawString(90, y - 20, 'Do you agree? Explain your thinking.')
    for i in range(4): c.line(90, y - 60 - i * 26, 520, y - 60 - i * 26)
    c.save()

def page(name, lines, seed):
    """A page of lined paper, written on in pencil and photographed a little crooked."""
    r = random.Random(seed); im = Image.new('RGB', (900, 1160), (251, 249, 242)); d = ImageDraw.Draw(im)
    for y in range(140, 1150, 52): d.line([(0, y), (900, y)], fill=(176, 200, 226), width=2)
    d.line([(92, 0), (92, 1160)], fill=(226, 150, 150), width=2)
    pencil = (62, 64, 74); y = 100
    for line in lines:
        if isinstance(line, tuple):      # a number line: parts, and the marks on it
            parts, marks = line; x0, x1 = 130, 800; yy = y + 22
            d.line([(x0, yy + r.randint(-3, 3)), (x1, yy + r.randint(-3, 3))], fill=pencil, width=4)
            for i in range(parts + 1): x = x0 + (x1 - x0) * i / parts + r.randint(-3, 3); d.line([(x, yy - 14), (x + r.randint(-2, 2), yy + 14)], fill=pencil, width=4)
            for at, label in marks:
                x = x0 + (x1 - x0) * at; d.ellipse([x - 9, yy - 9, x + 9, yy + 9], fill=pencil)
                d.text((x - 18, yy - 52), label, font=ImageFont.truetype(FONT, 26), fill=pencil)
            y += 104; continue
        x = 110
        for ch in line:
            f = ImageFont.truetype(FONT, 30 + r.randint(-1, 2)); d.text((x, y + r.randint(-3, 3)), ch, font=f, fill=pencil); x += d.textlength(ch, font=f) + 0.6
        y += 52
    im = im.rotate(r.uniform(-1.4, 1.4), expand=True, fillcolor=(120, 102, 84), resample=Image.BICUBIC).filter(ImageFilter.GaussianBlur(0.6))
    im.convert('RGB').save(os.path.join(OUT, name), quality=62, optimize=True)

worksheet()
page('class-work-number-lines.jpg', ['1.  3/4', '', (4, [(0.75, '3/4')]), '2.  5/6 is greater', '', (6, [(2 / 6, '2/6'), (5 / 6, '5/6')]), '3.  1/2 = 2/4', '', (4, [(0.5, '1/2')])], 4)
page('class-work-explain.jpg', ['4.  I do not agree with Pat.', 'If you cut a pizza in 8 pieces', 'each piece is small. If you cut', 'it in 4 the pieces are bigger.', 'So 1/4 is greater than 1/8.', '', 'The number on the bottom tells', 'how many pieces not how big.'], 9)
page('class-work-mixed-up.jpg', ['1.  3/4', '', (4, [(0.5, '3/4')]), '2.  2/6 is greater', '', (6, [(2 / 6, '2/6'), (5 / 6, '5/6')]), '4.  I agree with Pat', 'because 8 is more than 4.'], 21)
print('Wrote app/samples/class-*')
