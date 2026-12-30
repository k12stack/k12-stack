#!/usr/bin/env python3
"""Builds the made-up papers for New hires and Personnel files (app/samples/device-agreement.pdf, sample-transcript.pdf). Everything in them is
made up. No library needed, and the same bytes every time: the server knows each paper by its fingerprint (made_up_files, 0873).
Usage: python3 scripts/build-new-hire-samples.py"""
import hashlib, pathlib
OUT = pathlib.Path(__file__).resolve().parent.parent / 'app' / 'samples'

def pdf(name, title, lines):
    esc = lambda t: t.replace('\\', r'\\').replace('(', r'\(').replace(')', r'\)')
    draw = [f'BT /{font} {size} Tf {x} {y} Td ({esc(t)}) Tj ET' if t != '---' else f'0.8 w {x} {y} m {x + 260} {y} l S' for x, y, size, font, t in lines]
    body = '\n'.join(draw + ['BT /R 8 Tf 60 30 Td (SAMPLE - synthetic demo document) Tj ET']).encode('latin-1')
    objs = [b'<< /Type /Catalog /Pages 2 0 R >>', b'<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
            b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /R 5 0 R /B 6 0 R >> >> >>',
            b'<< /Length %d >>\nstream\n%s\nendstream' % (len(body), body), b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>', b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>',
            b'<< /Title (%s) /Producer (K12 Stack demo) >>' % esc(title).encode('latin-1')]
    out, at = b'%PDF-1.4\n', []
    for n, o in enumerate(objs, 1): at.append(len(out)); out += b'%d 0 obj\n%s\nendobj\n' % (n, o)
    xref = len(out); out += b'xref\n0 %d\n0000000000 65535 f \n' % (len(objs) + 1) + b''.join(b'%010d 00000 n \n' % a for a in at)
    out += b'trailer\n<< /Size %d /Root 1 0 R /Info 7 0 R >>\nstartxref\n%d\n%%%%EOF\n' % (len(objs) + 1, xref)
    (OUT / name).write_bytes(out); print(name, len(out), hashlib.sha256(out).hexdigest())

pdf('device-agreement.pdf', 'Using district devices (demo)', [(60, 750, 9, 'R', 'Demo ISD (synthetic)'), (60, 710, 20, 'B', 'Using district devices and accounts'),
    (60, 670, 11, 'R', 'I use district devices and accounts for school work, and keep my password to myself.'), (60, 650, 11, 'R', 'I tell the Technology help desk the same day if a device is lost, stolen or broken.'),
    (60, 630, 11, 'R', 'I give everything back when I leave. The district may look at what is on its own devices.'), (60, 560, 11, 'B', 'Employee signature'), (60, 510, 0, 'R', '---'), (340, 560, 11, 'B', 'Date')])
pdf('sample-transcript.pdf', 'College transcript (demo)', [(60, 750, 9, 'R', 'Sample Valley College (synthetic)'), (60, 710, 20, 'B', 'Transcript'), (60, 680, 11, 'R', 'Student: Demo Teacher'), (60, 662, 11, 'R', 'Degree: Bachelor of Arts, Early Childhood Education, May 2016')]
    + [(60, 620 - 18 * i, 10, 'R', t) for i, t in enumerate(['EDU 101  Foundations of Teaching          A', 'EDU 214  Reading in the Early Grades      A', 'EDU 230  Mathematics for Young Learners   B', 'EDU 340  Classroom Practice               A', 'ENG 102  Composition                      B'])])
