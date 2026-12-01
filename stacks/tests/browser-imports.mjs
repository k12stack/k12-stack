// Loader hooks for tests that import the browser app's modules in Node (stacks/tests/contract.test.mjs).
// The app loads a few libraries (app/vendor/, once from a CDN); in a test they resolve to an empty stand-in, so no network is needed and
// nothing runs. Site paths (/stacks/..., /app/...) resolve to the repository. Screens are only read for their names, never called.
const STUB = 'data:text/javascript,' + encodeURIComponent(
  'const any = new Proxy(function () {}, { get: () => any, apply: () => any });\n' +
  'export const createClient = () => any; export default any;');
const ROOT = new URL('../../', import.meta.url);
export async function resolve(specifier, context, next) {
  if (specifier.startsWith('https://') || /\/vendor\//.test(specifier)) return { url: STUB, shortCircuit: true };
  // The app imports some modules by site path (/stacks/rentals/index.js); on disk that is the repository root.
  if (/^\/(stacks|app)\//.test(specifier)) return { url: new URL('.' + specifier, ROOT).href, shortCircuit: true };
  return next(specifier, context);
}
