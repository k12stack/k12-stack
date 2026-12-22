# Vendored browser libraries

The app serves these itself instead of loading them from a CDN (work order 2026-12-01, task 14), so the browser policy
in vercel.json allows scripts from this site only, and a CDN outage or a changed file can't change what runs here.
Only `supabase-js-2.45.4.mjs` loads with the app; the others load when a screen needs them.

| File | What it is | Size | SHA-256 |
|---|---|---|---|
| `maplibre-gl-6.22.0/maplibre-gl.mjs` | maplibre-gl 6.22.0 (BSD-3-Clause), dist/maplibre-gl.mjs from the npm package, unchanged; it draws the maps. `app/maps.js` loads it only when a map screen opens (Transportation › Map) | 1,104 KB | `69aabd76b8f12c0ea23ad7baa1aa2450bf03779260c27cec184c17db25468dbc` |
| `maplibre-gl-6.22.0/maplibre-gl-worker.mjs` | the same package, dist/maplibre-gl-worker.mjs, unchanged: MapLibre's worker. MapLibre starts it itself from beside the file above, so the two keep their published names in one folder | 512 KB | `14531afed0d916ee11ae33d6be255a0ed815e705f4215cf7bf742c871290f850` |
| `maplibre-gl-6.22.0/maplibre-gl.css` | the same package, dist/maplibre-gl.css, unchanged: the styles for the map's own controls. Its only images are inline | 70 KB | `6ab12996c35314b14b2d5fdb0a151bc40c20a94a3b8ef02128c8e82202ce6cf2` |
| `msal-browser-3.27.0.min.js` | @azure/msal-browser 3.27.0, lib/msal-browser.min.js from the npm package, unchanged | 298 KB | `2af4229888a0345141af2e858862d435e2e6446a5c65628e379f8c0739ff8641` |
| `pdfjs-4.10.38.min.mjs` | pdfjs-dist 4.10.38 (Apache-2.0), build/pdf.min.mjs from the npm package, unchanged; Core › Signatures renders PDFs with it | 348 KB | `27fc2a057a00f92a4334ad06e17dbd7259912954e9fb7f76400bcca5fd190a9c` |
| `pdfjs-4.10.38.worker.min.mjs` | pdfjs-dist 4.10.38, build/pdf.worker.min.mjs, unchanged (pdf.js's worker, loaded from this site) | 1,344 KB | `1baa1844c89c80a5b2797c916e75ab29254be46d8e9cb53cb6364d7aad84be36` |
| `onnxruntime-web-1.31.0-dev.20260914/ort-wasm-simd-threaded.asyncify.mjs` | onnxruntime-web 1.31.0-dev.20260914-8d85527a0 (MIT), dist/ort-wasm-simd-threaded.asyncify.mjs from the npm package, unchanged: the loader for the file below. It is the build `transformers-4.3.2.min.js` asks for, and it keeps its own name so the two find each other | 52 KB | `0966b6105cd936744498aa60df7a22cbd47af3374dbc64a9ab561c08a71e3611` |
| `onnxruntime-web-1.31.0-dev.20260914/ort-wasm-simd-threaded.asyncify.wasm` | the same package, dist/ort-wasm-simd-threaded.asyncify.wasm, unchanged: the runtime that runs the model on the device (WebAssembly and WebGPU). Loaded only after a person chooses to put the model on their device (app/me/gemma.js) | 26,232 KB | `49871f5a4409519797e127440868a6d1923339d9185907f301a5b2a1d90af082` |
| `pmtiles-4.5.0.js` | pmtiles 4.5.0 (BSD-3-Clause), dist/pmtiles.js from the npm package, unchanged; it reads a district's street map file (one PMTiles file) for MapLibre. It is published as a plain script, so `app/maps.js` loads it as one, and only when a district has set a map file | 20 KB | `caf981bc46f6327ee7e65d5dc964d89d38a69f60edca2bd4c5c890c21b554c6c` |
| `supabase-js-2.120.0.mjs` | @supabase/supabase-js 2.120.0, bundled with esbuild (dist/index.mjs); only the OAuth consent page uses it | 226 KB | `e5c21575dbf442b8450bbc934abe2232b30ae48c129ea7ec173bb0bb1a854474` |
| `supabase-js-2.45.4.mjs` | @supabase/supabase-js 2.45.4, bundled to one ES module with esbuild (dist/module/index.js) | 100 KB | `43cb8ce82bf6b8caba0856cc8663d0523c78a1101e5dad97e29578c6e579af01` |
| `tesseract-6.0.1/eng.traineddata.gz` | @tesseract.js-data/eng 1.0.0 (MIT; the Tesseract model in it is Apache-2.0), 4.0.0_best_int/eng.traineddata.gz from the npm package, unchanged: the English model it reads with | 2,884 KB | `45b4cb346724ac1774f1c36f42f182b887bcdb28ebe63e6fff90ac41f3fcff91` |
| `tesseract-6.0.1/tesseract-core-simd-lstm.js` | tesseract.js-core 6.1.2 (Apache-2.0), tesseract-core-simd-lstm.js from the npm package, unchanged: starts the recognizer below, which it loads from this folder | 122 KB | `be3504705d7111d1d1f3f7f9dff326c26d334031ede36e31c4d3cf883027e982` |
| `tesseract-6.0.1/tesseract-core-simd-lstm.wasm` | the same package, tesseract-core-simd-lstm.wasm, unchanged: the recognizer itself, in WebAssembly | 2,804 KB | `187d76742dfc0d8929f0b49a619f145bb6370730776c7bd0d3e20c6b2098808d` |
| `tesseract-6.0.1/tesseract.esm.min.js` | tesseract.js 6.0.1 (Apache-2.0), dist/tesseract.esm.min.js from the npm package, unchanged. `app/doc-read.js` loads it only when a photo or a scanned page has to be read. Everything it needs is served from this folder, so a picture never leaves the browser to be read | 62 KB | `da6267cfe5036ae718a59eece3b5744a4655b0b8faa9f16259362b783d74c9bb` |
| `tesseract-6.0.1/worker.min.js` | the same package, dist/worker.min.js, unchanged: its worker | 109 KB | `38645599043239c0eb6db08a6504a92dcdc292200535f3e9339cd77c4443b842` |
| `transformers-4.3.2.min.js` | @huggingface/transformers 4.3.2 (Apache-2.0), dist/transformers.min.js from the npm package, unchanged; the App's assistant bar runs the model on the device with it (app/me/gemma.js), and loads it only then | 574 KB | `8b5a3171f8876bab2b1820a7d65eb87628e3d30bb5ea85b9dd398e76eb34decb` |
| `xlsx-0.18.5.mjs` | xlsx 0.18.5, xlsx.mjs from the npm package, unchanged | 875 KB | `992eec8c1a888e7f6c9b2a3cbba014bedade473da4cbd8fc9bb95de56a87f222` |

To update one: `npm pack` the version, bundle supabase-js with `esbuild <entry> --bundle --format=esm --minify
--platform=browser`, replace the file under a new name with the version in it, update the imports, and update this
table. A file here is never edited by hand.

The model itself is not here. `transformers-4.3.2.min.js` would by default fetch its runtime from a CDN; `app/me/gemma.js`
points it at the two onnxruntime-web files above instead, so the only thing a phone fetches from outside this site is
the model's own files, from the published copy named in `docs/design/app.md` (Assistant). To update the library, take
the onnxruntime-web version its package.json names, replace all three files together, and update `app/me/gemma.js`.

The map library fetches nothing by itself. A map's only outside file is the district's own street map file, named in
Settings and kept in the project's storage (`app/maps.js`, migration 0228); with none set the map is a plain background.
The two `.mjs` files name a source map the browser's developer tools may ask for; it is not here and nothing needs it.
To update: replace all three MapLibre files together under a folder named for the new version, and update `app/maps.js`.
