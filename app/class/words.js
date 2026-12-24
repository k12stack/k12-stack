// What the picture view says (0692), in English and Spanish, and the small decisions behind it. No screen here, so Node can test it.
// The iPhone says the same (ios PictureClass.swift); app/tests/young-children.test.mjs compares the two lists.
export const SAY = {
  hello: ['Hello!', '¡Hola!'], badge: ['Show your badge', 'Muestra tu gafete'], tap: ['Tap your picture', 'Toca tu dibujo'], two: ['Tap your two pictures', 'Toca tus dos dibujos'],
  camera: ['Use the camera', 'Usar la cámara'], camera_says: ['The camera looks for your badge. No picture is taken.', 'La cámara busca tu gafete. No se toma ninguna foto.'], scanner: ['Or use the scanner.', 'O usa el lector.'],
  hold: ['Hold your badge up to the camera', 'Pon tu gafete frente a la cámara'], no_camera: ['The camera is off. Ask your teacher.', 'La cámara está apagada. Pide ayuda a tu maestra o maestro.'], no_reader: ['This camera can\'t read a badge here. Use the scanner, or ask your teacher.', 'Esta cámara no puede leer gafetes aquí. Usa el lector o pide ayuda.'],
  listen: ['Listen', 'Escuchar'], stop: ['Stop', 'Parar'], start: ['Start', 'Empezar'], back: ['Back', 'Atrás'], next: ['Next', 'Siguiente'], again: ['Try again', 'Otra vez'], bye: ['Bye', 'Adiós'], undo: ['Undo', 'Deshacer'], clear: ['Start over', 'Borrar todo'],
  photo: ['Take a photo', 'Tomar una foto'], draw: ['Draw', 'Dibujar'], voice: ['Say it', 'Decirlo'], do_it: ['Do it', 'Hacerlo'], take: ['Take it', 'Tomarla'], record: ['Record', 'Grabar'],
  turn_in: ['Turn it in', 'Entregar'], sending: ['Sending', 'Enviando'], done: ['You did it!', '¡Lo lograste!'], did: ['Done', 'Hecho'], all_done: ['All done for today', 'Todo listo por hoy'], none: ['Nothing to do right now', 'Nada que hacer por ahora'],
  pick: ['Pick one', 'Escoge una'], picked: ['Picked', 'Escogida'], yes: ['Yes', 'Sí'], no: ['No', 'No'], true: ['True', 'Verdadero'], false: ['False', 'Falso'], picture: ['Picture', 'Dibujo'],
  teacher_said: ['Your teacher says', 'Tu maestra o maestro dice'], sample_photo: ['This is our made-up photo. The demo never uses your camera.', 'Esta foto es inventada. La demostración nunca usa tu cámara.'],
  sample_draw: ['The demo keeps our made-up drawing, not yours.', 'La demostración guarda nuestro dibujo inventado, no el tuyo.'], sample_voice: ['This is a made-up tune. The demo never records you.', 'Esta es una melodía inventada. La demostración nunca te graba.'],
  teachers: ['Teachers', 'Maestros'], teachers_say: ['Close the class on this device? The children sign in here again after you open it.', '¿Cerrar la clase en este dispositivo? Los niños vuelven a entrar cuando usted la abra.'], close: ['Close the class', 'Cerrar la clase'], stay: ['Keep it open', 'Dejarla abierta'],
  teachers_open: ['Teachers: sign in, open Picture sign-in, and press Open the class on this device.', 'Maestros: entren, abran Entrada con dibujo y opriman Abrir la clase en este dispositivo.'], sign_in: ['Teacher sign-in', 'Entrada para maestros'],
  no_signal: ['No signal. Ask your teacher.', 'No hay señal. Pide ayuda.'], no_voice: ['This device can\'t read out loud in English.', 'Este dispositivo no puede leer en voz alta en español.'], pen: ['Pen', 'Lápiz'], canvas: ['Your drawing. Arrow keys move the pen, and Space puts it down or up.', 'Tu dibujo. Las flechas mueven el lápiz y la barra de espacio lo baja o lo sube.'],
};
export const say = (k, lang = 'en') => SAY[k][lang === 'es' ? 1 : 0];
export const named = (o, lang) => (lang === 'es' ? o.es : o.en) || o.en;

/** The piece to show first: one sent back, then the first not done, then the first. */
export const first = items => { const i = items.findIndex(x => x.again), j = items.findIndex(x => !x.done); return i >= 0 ? i : j >= 0 ? j : 0; };
/** The next piece still to do after this one, going round. -1 when every one is done. */
export const nextUp = (items, at) => { for (let k = 1; k <= items.length; k++) { const i = (at + k) % items.length; if (!items[i].done) return i; } return -1; };
/** The ways a child can do a piece of work here, in the order they are shown. */
export const ways = today => ['draw', ...(today.photo ? ['photo'] : []), ...(today.voice ? ['voice'] : [])];
/** What a camera or a scanner read, when it is a class badge; null for anything else. */
export const badgeIn = s => { const c = String(s ?? '').toUpperCase().replace(/[^A-Z0-9]/g, ''); return /^K12P[0-9A-F]{32}[A-Z2-9]{32}$/.test(c) ? c : null; };
/** Letters a scanner types, and Enter at the end. Answers the whole line once, and forgets what came too slowly to be a scanner. */
export function typed(gap = 400) {
  let line = '', at = 0;
  return (key, now) => { if (now - at > gap) line = ''; at = now; if (key === 'Enter') { const l = line; line = ''; return l || null; } if (key.length === 1) line = (line + key).slice(-200); return null; };
}
/** Two pictures picked, in any order; a third takes the place of the first. */
export const pickTwo = (have, key) => have.includes(key) ? have.filter(k => k !== key) : [...have, key].slice(-2);
/** A quiz: every question has an answer. */
export const answered = (questions, answers) => questions.every(q => q.id in answers);
export const word = w => /^[0-9a-f]{96}$/.test(w || '') ? w : null;
