// The outbound personal-information filter for Help on a work order is now the shared one (../_shared/outbound.js,
// scrub), so every service filters the same way (policy R7: "All PII that gets sent out should be filtered."). The
// rules first written here (names after a title or "student", card numbers, long bare numbers) moved there.
export { scrub } from '../_shared/outbound.js';
