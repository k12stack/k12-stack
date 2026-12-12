# Vendored browser libraries

The app serves these itself instead of loading them from a CDN (work order 2026-12-01, task 14), so the browser policy
in vercel.json allows scripts from this site only, and a CDN outage or a changed file can't change what runs here.
Only `supabase-js-2.45.4.mjs` loads with the app; the others load when a screen needs them.

| File | What it is | Size | SHA-256 |
|---|---|---|---|
| `msal-browser-3.27.0.min.js` | @azure/msal-browser 3.27.0, lib/msal-browser.min.js from the npm package, unchanged | 298 KB | `2af4229888a0345141af2e858862d435e2e6446a5c65628e379f8c0739ff8641` |
| `pdfjs-4.10.38.min.mjs` | pdfjs-dist 4.10.38 (Apache-2.0), build/pdf.min.mjs from the npm package, unchanged; Core › Signatures renders PDFs with it | 348 KB | `27fc2a057a00f92a4334ad06e17dbd7259912954e9fb7f76400bcca5fd190a9c` |
| `pdfjs-4.10.38.worker.min.mjs` | pdfjs-dist 4.10.38, build/pdf.worker.min.mjs, unchanged (pdf.js's worker, loaded from this site) | 1,344 KB | `1baa1844c89c80a5b2797c916e75ab29254be46d8e9cb53cb6364d7aad84be36` |
| `supabase-js-2.120.0.mjs` | @supabase/supabase-js 2.120.0, bundled with esbuild (dist/index.mjs); only the OAuth consent page uses it | 226 KB | `e5c21575dbf442b8450bbc934abe2232b30ae48c129ea7ec173bb0bb1a854474` |
| `supabase-js-2.45.4.mjs` | @supabase/supabase-js 2.45.4, bundled to one ES module with esbuild (dist/module/index.js) | 100 KB | `43cb8ce82bf6b8caba0856cc8663d0523c78a1101e5dad97e29578c6e579af01` |
| `xlsx-0.18.5.mjs` | xlsx 0.18.5, xlsx.mjs from the npm package, unchanged | 875 KB | `992eec8c1a888e7f6c9b2a3cbba014bedade473da4cbd8fc9bb95de56a87f222` |

To update one: `npm pack` the version, bundle supabase-js with `esbuild <entry> --bundle --format=esm --minify
--platform=browser`, replace the file under a new name with the version in it, update the imports, and update this
table. A file here is never edited by hand.
