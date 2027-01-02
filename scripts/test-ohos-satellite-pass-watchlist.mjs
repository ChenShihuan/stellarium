import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';

const root = new URL('../harmonyos/ets-source/', import.meta.url);
const read = name => readFileSync(new URL(name, root), 'utf8');
const plain = source => stripTypeScriptTypes(source
  .replace(/^import\s+(?:type\s+)?[\s\S]*?from\s+'[^']+'\s*$/gm, '')
  .replace(/^import\s+'[^']+'\s*$/gm, '')
  .replace(/^export\s+\{[\s\S]*?\}\s+from\s+'[^']+'\s*$/gm, '')
  .replaceAll('export ', ''));

const watchlistCode = plain(read('common/derive/satellitePassWatchlist.ts'));
const W = new Function(watchlistCode + `;return {
  SATELLITE_PASS_WATCHLIST_DEFAULT_IDS,
  SATELLITE_PASS_WATCHLIST_MAX_CUSTOM,
  normalizeSatellitePassWatchlistId,
  isDefaultSatellitePassWatchlistId,
  defaultSatellitePassWatchlistLabel,
  normalizeSatellitePassWatchlistEntries,
  addSatellitePassWatchlistEntry,
  removeSatellitePassWatchlistEntry,
  watchlistSatelliteIds,
  isWatchlistSatellitePassEvent,
  filterWatchlistAlertEvents
}`)();
const Controller = new Function(watchlistCode + plain(read('capability/SatellitePassWatchlistController.ets')) +
  ';return SatellitePassWatchlistController')();
const policyFns = new Function(plain(read('qability/AstronomyNotificationPolicy.ts')) +
  ';return { validNotificationPreferences }')();

test('default watchlist is fixed to ISS, CSS and Hubble; custom entries normalize, dedupe and cap at six', () => {
  assert.deepEqual(W.SATELLITE_PASS_WATCHLIST_DEFAULT_IDS, ['25544', '48274', '20580']);
  assert.equal(W.SATELLITE_PASS_WATCHLIST_MAX_CUSTOM, 6);
  assert.equal(W.defaultSatellitePassWatchlistLabel('25544', true), '国际空间站 ISS');
  assert.equal(W.defaultSatellitePassWatchlistLabel('48274', true), '中国空间站 天宫');
  assert.equal(W.defaultSatellitePassWatchlistLabel('20580', true), '哈勃空间望远镜');
  assert.equal(W.defaultSatellitePassWatchlistLabel('20580', false), 'HST (Hubble)');

  assert.deepEqual(W.normalizeSatellitePassWatchlistEntries([
    { id: ' 33591 ', name: '  NOAA 19  ', englishName: 'NOAA 19' },
    { id: '25544', name: 'ISS' },
    { id: '33591', name: 'duplicate' },
    { id: 'abc', name: 'invalid' },
    { id: '43013', name: '' },
    { id: '39084', name: 'Landsat 8', englishName: 'LANDSAT 8' },
  ]).map(entry => entry.id), ['33591', '39084']);

  let entries = [];
  for (const id of ['33591', '43013', '39084', '27424', '25994', '40697']) {
    const change = W.addSatellitePassWatchlistEntry(entries, { id, name: 'SAT ' + id });
    assert.equal(change.ok, true);
    entries = change.entries;
  }
  assert.equal(entries.length, 6);
  const overflow = W.addSatellitePassWatchlistEntry(entries, { id: '53807', name: 'BlueWalker 3' });
  assert.equal(overflow.ok, false);
  assert.equal(overflow.reason, 'limit');
  assert.equal(W.addSatellitePassWatchlistEntry(entries, { id: '20580', name: 'Hubble' }).reason, 'default');
  assert.equal(W.addSatellitePassWatchlistEntry(entries, { id: '33591', name: 'NOAA 19' }).reason, 'duplicate');
  entries = W.removeSatellitePassWatchlistEntry(entries, '33591');
  assert.equal(entries.length, 5);
  assert.deepEqual(W.watchlistSatelliteIds(entries), ['25544', '48274', '20580', '43013', '39084', '27424', '25994', '40697']);
});

test('alert filtering keeps ISS/CSS/Hubble and custom satellites, hides other passes, and leaves trains and transits untouched', () => {
  const ids = W.watchlistSatelliteIds([{ id: '33591', name: 'NOAA 19 气象卫星' }]);
  const events = [
    { id: 'iss', kind: 'satellite-pass', satCatalogId: '25544' },
    { id: 'css', kind: 'satellite-pass', satCatalogId: '48274' },
    { id: 'hst', kind: 'satellite-pass', satCatalogId: '20580' },
    { id: 'noaa-custom', kind: 'satellite-pass', satCatalogId: '33591' },
    { id: 'noaa20-default-hidden', kind: 'satellite-pass', satCatalogId: '43013' },
    { id: 'landsat-hidden', kind: 'satellite-pass', satCatalogId: '39084' },
    { id: 'train', kind: 'satellite-pass', satCatalogId: '79021', satArchetype: 'starlink_train' },
    { id: 'transit', kind: 'satellite-solar-transit', satCatalogId: '33591' },
  ];
  assert.deepEqual(W.filterWatchlistAlertEvents(events, ids).map(event => event.id),
    ['iss', 'css', 'hst', 'noaa-custom', 'train', 'transit']);
  assert.equal(W.isWatchlistSatellitePassEvent({ kind: 'satellite-pass', satCatalogId: '43013' }, ids), false);
  assert.equal(W.isWatchlistSatellitePassEvent({ kind: 'satellite-pass', satCatalogId: '79021', satArchetype: 'starlink_train' }, ids), true);
});

test('notification preference validation accepts optional custom watchlist entries and rejects malformed lists', () => {
  const base = { astronomyEventsEnabled: true, dndEnabled: false, dndStartMinutes: 1350, dndEndMinutes: 390, passLeadMinutes: 10 };
  assert.equal(policyFns.validNotificationPreferences(base), true);
  assert.equal(policyFns.validNotificationPreferences({
    ...base, satellitePassCustom: [{ id: '33591', name: 'NOAA 19 气象卫星', englishName: 'NOAA 19' }]
  }), true);
  assert.equal(policyFns.validNotificationPreferences({ ...base, satellitePassCustom: [{ id: 'abc', name: 'x' }] }), false);
  assert.equal(policyFns.validNotificationPreferences({ ...base, satellitePassCustom: [{ id: '33591', name: '' }] }), false);
  assert.equal(policyFns.validNotificationPreferences({
    ...base, satellitePassCustom: [{ id: '33591', name: 'a' }, { id: '33591', name: 'b' }]
  }), false);
  assert.equal(policyFns.validNotificationPreferences({
    ...base, satellitePassCustom: ['1', '2', '3', '4', '5', '6', '7'].map(id => ({ id, name: 'SAT ' + id }))
  }), false);
});

test('native and calendar sources read the watchlist instead of the legacy flagship list', () => {
  const native = readFileSync(new URL('../src/StelMainView.cpp', import.meta.url), 'utf8');
  assert.match(native, /options\.value\("satelliteIds"\)/);
  assert.match(native, /watchlistIds << QStringLiteral\("25544"\) << QStringLiteral\("48274"\) << QStringLiteral\("20580"\)/);
  assert.doesNotMatch(native, /const QStringList flagshipIds/);
  assert.doesNotMatch(native, /if \(scanned >= 6\) break;/);
  const calendar = read('capability/AstronomyCalendarController.ets');
  assert.match(calendar, /satellitePassWatchlistIds\?\(\): string\[\]/);
  assert.match(calendar, /JSON\.stringify\(\{ satelliteIds: watchlistIds \}\)/);
});

test('watchlist details live in the satellite panel with a deep link from settings', () => {
  const satellitePanel = read('panels/panels/SatellitesPanel.ets');
  assert.match(satellitePanel, /import \{ SatellitePassWatchlistSection \} from '\.\.\/satellite\/SatellitePassWatchlistSection'/);
  assert.match(satellitePanel, /advancedMenuItem\('sat_pass_watchlist'/);
  assert.match(satellitePanel, /satPanelSection === 'watchlist'/);
  const section = read('panels/satellite/SatellitePassWatchlistSection.ets');
  assert.match(section, /SATELLITE_PASS_WATCHLIST_DEFAULT_IDS/);
  assert.match(section, /satelliteWatchlistQuery/);
  const related = read('panels/notifications/NotificationRelatedSection.ets');
  assert.doesNotMatch(related, /SatellitePassWatchlistSection/);
  assert.match(related, /settingsOpenSatPassWatchlist/);
  assert.match(related, /onOpenSatellitePassWatchlist/);
  assert.ok(related.indexOf('settingsOpenSatPassWatchlist') > related.indexOf('桌面小组件工作台'),
    'watchlist entry must remain the standalone item below the widget entry');
  const list = read('panels/notifications/SubscribedNotificationsSection.ets');
  assert.match(list, /已订阅的通知/);
  assert.match(list, /onClearAll\(\)/);
  const host = read('pages/MainWindowNativeNode.ets');
  assert.match(host, /satelliteStore\.satPanelSection = 'watchlist'/);
  assert.match(host, /openSubPanel\('satellites'\)/);
  assert.match(host, /setNotificationSatelliteWatchlist/);
  assert.match(host, /onSatelliteWatchlistQueryChange/);
});

test('watchlist controller searches catalog asynchronously, adds custom satellites, enforces the cap and removes entries', async () => {
  const store = {
    satellitePassCustom: [],
    satelliteWatchlistQuery: '',
    satelliteWatchlistResults: [],
    satelliteWatchlistSearching: false,
    satelliteWatchlistMessage: ''
  };
  const calls = [];
  const committed = [];
  const items = [
    { id: '25544', name: '国际空间站 ISS', englishName: 'ISS (ZARYA)', outdated: false, orbitValid: true },
    { id: '33591', name: 'NOAA 19 气象卫星', englishName: 'NOAA 19', outdated: false, orbitValid: true, ownerShort: '美国', craftType: '气象卫星' },
    { id: '43013', name: 'NOAA 20', englishName: 'NOAA 20 (JPSS-1)', outdated: false, orbitValid: true },
    { id: '99999', name: 'Stale Sat', englishName: 'STALE', outdated: true, orbitValid: true },
  ];
  const port = {
    requestInteractive(name, payload, onOk) {
      calls.push({ name, payload });
      onOk({ ok: true, satellites: { items } });
    }
  };
  const controller = new Controller(port, store, {
    commitWatchlist: entries => {
      committed.push(entries);
      store.satellitePassCustom = entries;
    },
    language: () => 'zh_CN'
  });
  controller.setSearchQuery('noaa');
  assert.equal(store.satelliteWatchlistQuery, 'noaa');
  await new Promise(resolve => setTimeout(resolve, 320));
  assert.equal(calls.length, 1);
  assert.equal(calls[0].name, 'getSatellites');
  assert.equal(calls[0].payload, '|noaa|20');
  assert.deepEqual(store.satelliteWatchlistResults.map(item => item.id), ['33591', '43013']);

  assert.equal(controller.addSatellite('33591'), true);
  assert.deepEqual(store.satellitePassCustom, [{ id: '33591', name: 'NOAA 19 气象卫星', englishName: 'NOAA 19' }]);
  assert.equal(committed.length, 1);
  assert.deepEqual(store.satelliteWatchlistResults.map(item => item.id), ['43013']);
  assert.equal(controller.addSatellite('99999'), false);

  controller.removeSatellite('33591');
  assert.deepEqual(store.satellitePassCustom, []);
  assert.equal(committed.length, 2);

  // Exceeding six entries is rejected with a localized message.
  store.satellitePassCustom = ['1', '2', '3', '4', '5', '6'].map(id => ({ id, name: 'SAT ' + id }));
  store.satelliteWatchlistResults = [{ id: '33591', name: 'NOAA 19', englishName: 'NOAA 19', orbitValid: true, outdated: false }];
  assert.equal(controller.addSatellite('33591'), false);
  assert.match(store.satelliteWatchlistMessage, /最多/);

  controller.setSearchQuery('');
  assert.deepEqual(store.satelliteWatchlistResults, []);
  controller.dispose();
});
