import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';

const source = readFileSync(new URL('../harmonyos/ets-source/common/derive/subscribedNotifications.ts', import.meta.url), 'utf8');
const api = new Function(stripTypeScriptTypes(source.replaceAll('export ', '')) + '; return { subscribedNotificationEmptyKind, subscribedNotificationSourceLabel, subscribedNotificationTimeText };')();

test('empty reasons distinguish permission, loading, errors and a ready list', () => {
  assert.equal(api.subscribedNotificationEmptyKind(false, '', 0, true), 'loading');
  assert.equal(api.subscribedNotificationEmptyKind(false, '', 0, false), 'loading');
  assert.equal(api.subscribedNotificationEmptyKind(true, 'read failed', 0, true), 'error');
  assert.equal(api.subscribedNotificationEmptyKind(true, 'read failed', 2, true), 'ready');
  assert.equal(api.subscribedNotificationEmptyKind(true, '', 0, true), 'empty');
  assert.equal(api.subscribedNotificationEmptyKind(true, '', 0, false), 'permission');
});

test('source badges cover auto subscriptions, calendar bookings and widget bookings', () => {
  assert.equal(api.subscribedNotificationSourceLabel('astronomy', true), '自动订阅');
  assert.equal(api.subscribedNotificationSourceLabel('satellite', false), 'Auto');
  assert.equal(api.subscribedNotificationSourceLabel(undefined, true), '日历预约');
  assert.equal(api.subscribedNotificationSourceLabel('widget', false), 'Widget');
});

test('time labels use local clock parts and fall back for system-managed repeating reminders', () => {
  assert.equal(api.subscribedNotificationTimeText({ year: 2027, month: 1, day: 2, hour: 3, minute: 4 }, false), '2027-01-02 03:04');
  assert.match(api.subscribedNotificationTimeText(null, true), /倒计时或周期提醒/);
  assert.match(api.subscribedNotificationTimeText(undefined, false), /system managed/);
});
