#!/usr/bin/env python3
"""The made-up Board papers of the demo district (supabase/seed/demo_board_desk.sql). Every name and number is invented.
Run: python3 scripts/build-board-samples.py   (needs reportlab). Writes app/samples/board-*.pdf, the same bytes every time,
and prints each file's SHA-256: the seed files the papers by it, so change both together."""
import hashlib, os
from reportlab import rl_config
rl_config.invariant = 1
from reportlab.lib.pagesizes import letter
from reportlab.lib.utils import simpleSplit
from reportlab.pdfgen import canvas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'app', 'samples')
PAPERS = {
 'board-boundary-study.pdf': ('Attendance boundary study', [
   'Prepared for the Board workshop. Demo Independent School District (synthetic). Every number here is made up.',
   '1. Why now. Riverbend Elementary is at 104 percent of its seats. Lakeview Middle is at 71 percent.',
   '2. Option A moves 88 students and adds no bus route.', '3. Option B moves 140 students and adds one bus route, at about $62,000 a year.',
   '4. Option C changes nothing and adds two portable classrooms, at about $310,000.',
   '5. What families said. 212 answered. 58 percent chose Option A, 17 percent Option B and 25 percent Option C.',
   'Staff recommend Option A. No action is asked for at the workshop.']),
 'board-financial-report.pdf': ('Monthly financial report', [
   'Demo Independent School District (synthetic). Every number here is made up.',
   'General fund. Budget $84,200,000. Spent or committed $27,960,000, or 33 percent, with 33 percent of the year gone.',
   'Payroll is 0.4 percent under budget. Utilities are 2.1 percent over, from a warm September.',
   'Debt service. The February payment of $3,140,000 is funded.', 'Child nutrition. Meals served are up 3 percent from last year.',
   'Nothing in this report needs a budget amendment.']),
 'board-closed-memo.pdf': ('Real property: a memo for closed session', [
   'Demo Independent School District (synthetic). This is a made-up sample. It is not a real memo and names no real place.',
   'A paper like this is kept apart from the district\'s documents. The head of Board Services releases it to the trustees they name, and it closes when the meeting day is over.']),
}
for name, (title, lines) in PAPERS.items():
    path = os.path.join(OUT, name)
    c = canvas.Canvas(path, pagesize=letter, invariant=1)
    c.setTitle(title); c.setFont('Helvetica-Bold', 18); c.drawString(72, 712, title); y = 680
    for line in lines:
        for part in simpleSplit(line, 'Helvetica', 12, 468):
            c.setFont('Helvetica', 12); c.drawString(72, y, part); y -= 17
        y -= 9
    c.save()
    print(hashlib.sha256(open(path, 'rb').read()).hexdigest(), name)
