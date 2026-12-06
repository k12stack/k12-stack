// The caption reader (app/captions.js) turns a file a person chooses into timed captions for the Board's recordings (0170).
// It only parses. The server leaves out whatever falls inside a closed session; these tests are about reading the formats.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseCaptions, clock, seconds, linkAt } from '../captions.js';

test('WebVTT: ids, notes, voice tags and tags inside the words are read; blocks that are not captions are counted', () => {
  const r = parseCaptions(`WEBVTT

NOTE made by the meeting host

STYLE
::cue { color: white }

1
00:00:05.000 --> 00:00:14.500 align:start
<v Elena Whitfield>The meeting is called to order.</v>

00:01:02.250 --> 00:01:10.000
<v.loud Marcus Oyelaran>I move to <i>approve</i> the item &amp; adjourn.</v>
`);
  assert.equal(r.format, 'WebVTT');
  assert.equal(r.cues.length, 2);
  assert.deepEqual(r.cues[0], { start: 5, end: 14.5, speaker: 'Elena Whitfield', text: 'The meeting is called to order.' });
  assert.equal(r.cues[1].start, 62.25);
  assert.equal(r.cues[1].speaker, 'Marcus Oyelaran');
  assert.equal(r.cues[1].text, 'I move to approve the item & adjourn.');
  assert.equal(r.skipped, 3, 'the header, the note and the style block are counted, not lost silently');
});

test('SubRip: commas in the times, hours, and words on two lines', () => {
  const r = parseCaptions('1\r\n01:02:03,500 --> 01:02:06,000\r\nFirst line\r\nsecond line\r\n\r\n2\r\n01:02:06,000 --> 01:02:08,000\r\nThe next one.\r\n');
  assert.equal(r.format, 'SubRip');
  assert.equal(r.cues.length, 2);
  assert.equal(r.cues[0].start, 3723.5);
  assert.equal(r.cues[0].text, 'First line second line');
  assert.equal(r.cues[1].end, 3728);
});

test('a plain list of timestamps and lines: a caption ends where the next begins, and a name before a colon is the speaker', () => {
  const r = parseCaptions('[00:00:05] Elena Whitfield: Call to order.\n[00:00:20] Superintendent: The first item is the budget.\nIt continues here.\n00:01:00 No name on this one');
  assert.equal(r.format, 'Timed text');
  assert.equal(r.cues.length, 3);
  assert.deepEqual(r.cues[0], { start: 5, end: 20, speaker: 'Elena Whitfield', text: 'Call to order.' });
  assert.equal(r.cues[1].text, 'The first item is the budget. It continues here.');
  assert.equal(r.cues[2].speaker, null);
  assert.equal(r.cues[2].end, 65, 'the last one gets five seconds');
});

test('empty input, a file with no captions, and a byte-order mark', () => {
  assert.deepEqual(parseCaptions(''), { format: null, cues: [], skipped: 0 });
  assert.deepEqual(parseCaptions(null), { format: null, cues: [], skipped: 0 });
  const none = parseCaptions('Just some words\n\nand some more');
  assert.equal(none.cues.length, 0);
  assert.equal(none.format, null);
  assert.equal(parseCaptions('﻿WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello').cues.length, 1);
});

test('clock and seconds are each other\'s inverse, and say no to what is not a time', () => {
  assert.equal(clock(3725), '1:02:05');
  assert.equal(clock(65), '1:05');
  assert.equal(clock(0), '0:00');
  assert.equal(clock(-4), '0:00');
  assert.equal(clock(12.9), '0:12');
  for (const s of [0, 7, 65, 3600, 3725, 7499]) assert.equal(seconds(clock(s)), s);
  assert.equal(seconds('62:05'), 3725);
  assert.equal(seconds('3725'), 3725);
  assert.equal(seconds(' 1:02:05 '), 3725);
  assert.equal(seconds('1:2:5'), null);
  assert.equal(seconds('soon'), null);
  assert.equal(seconds(''), null);
});

test('a time link is made only for the services that take one', () => {
  assert.equal(linkAt('https://www.youtube.com/watch?v=abc', 90.7), 'https://www.youtube.com/watch?v=abc&t=90s');
  assert.equal(linkAt('https://youtu.be/abc', 5), 'https://youtu.be/abc?t=5s');
  assert.equal(linkAt('https://vimeo.com/123', 61), 'https://vimeo.com/123#t=61s');
  assert.equal(linkAt('https://example.com/video', 61), 'https://example.com/video');
  assert.equal(linkAt('not a link', 61), 'not a link');
});
