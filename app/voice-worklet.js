// Hands what the microphone hears to app/voice-note.js, a little at a time.
registerProcessor('k12-voice', class extends AudioWorkletProcessor {
  process(inputs) { const a = inputs[0]?.[0]; if (a) this.port.postMessage(a.slice(0)); return true; }
});
