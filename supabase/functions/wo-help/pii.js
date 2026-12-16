// The outbound personal-information filter for Help on a work order. Every piece of text this service sends to
// ChatGPT or Claude passes through scrub() first (help.js, outbound()). It takes out what identifies a person and
// leaves what a technician needs: equipment, rooms, symptoms, model numbers.
// The owner's rule: only personal information is blocked, and all of it that would go out is filtered. When the shared
// outbound filter lands in supabase/functions/_shared, index.ts passes that one to help() instead of this one; nothing
// else changes. Until then this one is used, so nothing goes out unfiltered.
const RULES = [
  // Order matters: the longer number shapes first, so a card or ID number is not half-read as a phone number.
  { label: '[email]', re: /[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi },
  { label: '[number]', re: /\b(?:\d[ -]?){13,19}\b/g }, // card numbers
  { label: '[ID]', re: /\b\d{3}-\d{2}-\d{4}\b/g }, // social security numbers
  { label: '[phone]', re: /(?:\+?1[\s.-]?)?(?:\(\d{3}\)|\b\d{3})[\s.-]?\d{3}[\s.-]?\d{4}\b/g },
  { label: '[birth date]', re: /\b(?:DOB|D\.O\.B\.|date of birth|birth ?date|born(?: on)?)\s*[:\-]?\s*[A-Za-z0-9,/.\- ]{4,20}\d/gi },
  { label: '[ID]', re: /\b(?:student|employee|staff|badge|ID|SSN|TSDS|PEIMS)\s*(?:ID|number|no\.?|#)?\s*[:#]?\s*\d{4,}\b/gi },
  { label: '[number]', re: /\b\d{6,}\b/g }, // long bare numbers: student and staff IDs
  { label: '[address]', re: /\b\d{1,6}\s+(?:[NSEW]\.?\s+)?(?:[A-Z][A-Za-z']+\s+){1,3}(?:St|Street|Ave|Avenue|Rd|Road|Dr|Drive|Ln|Lane|Blvd|Boulevard|Ct|Court|Way|Pkwy|Parkway|Cir|Circle|Trl|Trail|Hwy|Highway)\b\.?/g },
  { label: '[name]', re: /\b(?:Mr|Mrs|Ms|Mx|Miss|Dr|Coach|Principal|Officer)\.?\s+[A-Z][A-Za-z'\-]+(?:\s+[A-Z][A-Za-z'\-]+)?/g },
  { label: 'student [name]', re: /\b(?:[Ss]tudents?|[Cc]hild|[Kk]id|[Pp]upil)\s+(?:named\s+)?[A-Z][a-z'\-]+(?:\s+[A-Z][a-z'\-]+)?/g },
];

// Returns the text with personal details replaced, and how many were taken out.
export function scrub(text) {
  let out = String(text ?? '');
  let count = 0;
  for (const { label, re } of RULES) {
    out = out.replace(re, () => { count += 1; return label; });
  }
  return { text: out, count };
}
