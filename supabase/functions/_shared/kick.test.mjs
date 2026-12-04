import { test } from 'node:test';
import assert from 'node:assert/strict';
import { kickAllowed } from './kick.js';

test('with no secret set, the check is off', () => assert.equal(kickAllowed(new Headers(), ''), true));
test('with a secret set, a call without it is refused', () => assert.equal(kickAllowed(new Headers(), 's3cret-value'), false));
test('a wrong secret is refused', () => assert.equal(kickAllowed(new Headers({ 'x-k12-kick': 's3cret-valuX' }), 's3cret-value'), false));
test('the right secret passes', () => assert.equal(kickAllowed(new Headers({ 'x-k12-kick': 's3cret-value' }), 's3cret-value'), true));
