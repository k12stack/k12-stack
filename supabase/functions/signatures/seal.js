// The digital seal on a sealed copy: a PDF signature by the district's own seal certificate, which any PDF reader
// (Adobe Acrobat, Preview, Edge) checks: it shows who sealed the file and whether a single byte changed since.
// SignuDoc does the same with a PAdES seal (github.com/NYLLON-SOFTWARE/SignuDoc, MIT). Libraries are passed in, so
// Deno (the signatures function) and Node (the tests) run the same code:
//   lib = { forge, Buffer, pdflibAddPlaceholder, P12Signer, SignPdf }
//
// The certificate is the district's, made once on first use and kept encrypted in the database (migration 0206).
// It is self-issued: a reader shows the signature as intact and names the district, and says the identity is not yet
// trusted until the district (or its IT) adds the certificate to its trusted list or replaces it with one from a
// public certificate authority (docs/backlog.md).

export const SEAL_REASON = 'Signed electronically through K12 Stack; sealed when the last signer signed';

/** A new seal identity for a district: an RSA key and a self-issued certificate, both PEM. */
export function makeIdentity({ forge }, { district, years = 10, now = new Date() }) {
  const keys = forge.pki.rsa.generateKeyPair({ bits: 2048, e: 0x10001 });
  const cert = forge.pki.createCertificate();
  cert.publicKey = keys.publicKey;
  cert.serialNumber = '01' + forge.util.bytesToHex(forge.random.getBytesSync(15));
  cert.validity.notBefore = new Date(now.getTime() - 60_000);
  cert.validity.notAfter = new Date(now.getTime()); cert.validity.notAfter.setFullYear(now.getFullYear() + years);
  const name = String(district || 'School district').replace(/[^\x20-\x7E]/g, '?').slice(0, 60);
  const attrs = [{ name: 'commonName', value: `${name} document seal` }, { name: 'organizationName', value: name },
    { name: 'organizationalUnitName', value: 'K12 Stack Signatures' }, { name: 'countryName', value: 'US' }];
  cert.setSubject(attrs); cert.setIssuer(attrs);
  cert.setExtensions([{ name: 'basicConstraints', cA: false, critical: true },
    { name: 'keyUsage', digitalSignature: true, nonRepudiation: true, critical: true },
    { name: 'subjectKeyIdentifier' }]);
  cert.sign(keys.privateKey, forge.md.sha256.create());
  const certPem = forge.pki.certificateToPem(cert);
  return { cert_pem: certPem, key_pem: forge.pki.privateKeyToPem(keys.privateKey), subject: attrs[0].value,
    not_after: cert.validity.notAfter.toISOString(), fingerprint: fingerprint({ forge }, certPem) };
}

/** SHA-256 of the certificate's DER, as hex: what the Verify page and the certificate of completion print. */
export function fingerprint({ forge }, certPem) {
  const der = forge.asn1.toDer(forge.pki.certificateToAsn1(forge.pki.certificateFromPem(certPem))).getBytes();
  const md = forge.md.sha256.create(); md.update(der);
  return md.digest().toHex();
}

function p12({ forge, Buffer }, identity, passphrase) {
  const asn = forge.pkcs12.toPkcs12Asn1(forge.pki.privateKeyFromPem(identity.key_pem), [forge.pki.certificateFromPem(identity.cert_pem)], passphrase, { algorithm: '3des' });
  return Buffer.from(forge.asn1.toDer(asn).getBytes(), 'binary');
}

/** Adds the signature's place to the pdf-lib document. Call before doc.save(). */
/** @param {{ district?: string, signingTime?: Date }} opts */
export function addPlaceholder(lib, doc, { district, signingTime } = {}) {
  lib.pdflibAddPlaceholder({ pdfDoc: doc, reason: SEAL_REASON, contactInfo: '', name: `${district || 'School district'} document seal`,
    location: 'K12 Stack', signingTime: signingTime || new Date(), signatureLength: 16384, appName: 'K12 Stack Signatures' });
}

/** Signs the saved bytes (which must carry the placeholder) with the district's seal. Returns the signed bytes. */
export async function signBytes(lib, bytes, identity) {
  const pass = lib.forge.util.bytesToHex(lib.forge.random.getBytesSync(16));
  const signer = new lib.P12Signer(p12(lib, identity, pass), { passphrase: pass });
  const out = await new lib.SignPdf().sign(lib.Buffer.from(bytes), signer);
  return new Uint8Array(out);
}
