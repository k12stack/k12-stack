// Builds the demo papers for Core › Signatures (app/samples/*.pdf). Synthetic. Needs pdf-lib:
//   PDF_LIB=/path/to/node_modules/pdf-lib/cjs/index.js node scripts/build_signature_samples.mjs
import { writeFileSync } from 'node:fs';
const M = await import(process.env.PDF_LIB || 'pdf-lib');
const { PDFDocument, StandardFonts, rgb } = M.PDFDocument ? M : M.default;
const out = new URL('../app/samples/', import.meta.url);

async function paper(file, title, pages) {
  const doc = await PDFDocument.create();
  doc.setTitle(title); doc.setProducer('K12 Stack demo'); doc.setCreationDate(new Date('2026-12-01T12:00:00Z')); doc.setModificationDate(new Date('2026-12-01T12:00:00Z'));
  const f = await doc.embedFont(StandardFonts.Helvetica), b = await doc.embedFont(StandardFonts.HelveticaBold);
  for (const lines of pages) {
    const p = doc.addPage([612, 792]); let y = 730;
    p.drawText('Demo ISD (synthetic)', { x: 60, y: 750, size: 9, font: f, color: rgb(0.4, 0.4, 0.45) });
    for (const [t, o = {}] of lines) {
      if (t === '---') { p.drawLine({ start: { x: 60, y }, end: { x: o.to || 300, y }, thickness: 0.8 }); y -= o.gap ?? 14; continue; }
      p.drawText(t, { x: o.x || 60, y, size: o.size || 11, font: o.bold ? b : f }); y -= o.gap ?? (o.size || 11) + 7;
    }
    p.drawText('SAMPLE - synthetic demo document', { x: 60, y: 30, size: 8, font: f, color: rgb(0.6, 0.6, 0.6) });
  }
  writeFileSync(new URL(file, out), await doc.save({ useObjectStreams: false }));
}

await paper('permission-slip.pdf', 'Field trip permission: Grade 5 museum (demo)', [[
  ['Field trip permission', { size: 22, bold: true, gap: 34 }],
  ['Trip: Grade 5 visit to the Houston Museum of Natural Science (demo)'], ['Date: Friday, January 15, 2027, 8:30 AM to 2:30 PM'],
  ['Travel: district school bus. Lunch: bring a sack lunch.', { gap: 28 }],
  ['I give permission for my child to attend this trip. I understand students follow the', {}], ['district\'s Student Code of Conduct on the trip.', { gap: 30 }],
  ['Student name', { bold: true, gap: 26 }], ['---', { to: 340, gap: 30 }],
  ['Emergency phone number', { bold: true, gap: 26 }], ['---', { to: 340, gap: 30 }],
  ['[  ]  My child may take medication the school nurse sends with the class.', { gap: 40 }],
  ['Parent or guardian signature', { bold: true, gap: 40 }], ['---', { to: 300, gap: 8 }],
  ['Date', { x: 340, size: 9, gap: 0 }]]]);

await paper('vendor-agreement.pdf', 'Vendor agreement: Coastal HVAC (demo)', [[
  ['Service agreement', { size: 22, bold: true, gap: 34 }],
  ['Between Demo ISD (the District) and Coastal HVAC Supply (demo) (the Vendor).', { gap: 26 }],
  ['1. Services. The Vendor provides preventive maintenance on rooftop HVAC units at'], ['the campuses listed in Exhibit A, four times a year.', { gap: 22 }],
  ['2. Term. January 1, 2027 through December 31, 2027.', { gap: 22 }],
  ['3. Price. As quoted in Exhibit B, not to exceed the purchase order amount.', { gap: 22 }],
  ['4. Insurance. The Vendor keeps the insurance in Exhibit C for the whole term.', { gap: 22 }],
  ['5. Records. The Vendor keeps records of the work for the District\'s retention period.', { gap: 22 }],
  ['Continued on page 2.']], [
  ['Signatures', { size: 16, bold: true, gap: 40 }],
  ['For the Vendor', { bold: true, gap: 44 }], ['---', { to: 300, gap: 14 }], ['Signature', { size: 9, gap: 24 }],
  ['Vendor ID', { size: 9, gap: 50 }],
  ['For the District', { bold: true, gap: 44 }], ['---', { to: 300, gap: 14 }], ['Signature', { size: 9, gap: 12 }]]]);
console.log('app/samples written');
