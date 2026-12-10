import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { stripTypeScriptTypes } from 'node:module'

const root = new URL('../', import.meta.url)
const read = (file) => readFileSync(new URL('harmonyos/ets-source/' + file, root), 'utf8')
const stripImports = (source) => source
  .replace(/import\s+\{[\s\S]*?\}\s+from\s+'[^']+'/g, '')
  .replace(/^import\s+.*$/gm, '')

const modules = [
  'common/derive/coords.ets',
  'common/derive/observing.ets',
  'common/derive/observingExport.ets',
  'common/derive/observationShare.ets',
  'common/derive/pngText.ets',
]
const combined = modules.map((file) => stripImports(read(file))).join('\n')
const m = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(combined)))

function entry(overrides = {}) {
  return {
    entryId: 'e1', designation: 'M 42', name: 'M 42', nameI18n: '猎户座大星云',
    type: 'Nebula', objtype: '星云', ra: '05h35m17s', dec: '-05d23m28s',
    magnitude: '4.0', constellation: 'Orion', jd: 2461000.5,
    location: '南京\t江苏\t\t\t\tN32.06\tE118.78\t1.0\tAsia/Shanghai\tEarth\t\t',
    landscapeID: '', fov: 1.5, isVisibleMarker: false, notes: '',
    timeMode: 'live', observedJd: -1, observedAt: 0,
    locationName: '南京', planet: 'Earth', timeZone: 'Asia/Shanghai',
    localTime: '2026-10-01 22:30',
    ...overrides,
  }
}

test('groups duplicate observations by target and keeps the latest entry', () => {
  const groups = m.groupObservationEntries([
    entry({ entryId: 'a', jd: 2461000.5, localTime: '2026-10-01 22:30' }),
    entry({ entryId: 'b', jd: 2461002.5, localTime: '2026-10-03 23:10', magnitude: '4.2' }),
    entry({ entryId: 'c', designation: 'M 31', name: 'M 31', nameI18n: '仙女座星系',
      type: 'Galaxy', jd: 2461001.5 }),
  ])
  assert.equal(groups.length, 2)
  assert.equal(groups[0].key, 'nebula|m 42')
  assert.equal(groups[0].count, 2)
  assert.equal(groups[0].latest.entryId, 'b')
  assert.equal(groups[0].magnitude, '4.2')
  assert.equal(groups[1].key, 'galaxy|m 31')
})

test('builds a grouped share view with local time, count and location', () => {
  const view = m.buildObservationShareView([
    entry({ entryId: 'a', jd: 2461000.5 }),
    entry({ entryId: 'b', jd: 2461002.5, localTime: '2026-10-03 23:10' }),
    entry({ entryId: 'c', designation: 'M 31', name: 'M 31', nameI18n: '仙女座星系',
      type: 'Galaxy', jd: 2461001.5, locationName: '上海' }),
  ], {
    simulatedSuffix: '模拟',
    loggedSuffix: '记录',
    summary: (targets, entries) => `${targets}/${entries}`,
    count: (count) => `x${count}`,
    typeLabel: (e) => e.objtype,
    magnitude: (value) => `${value} mag`,
    moreRows: (count) => `+${count}`,
  })
  assert.equal(view.heroDisplayName, '猎户座大星云')
  assert.match(view.heroDatetimeText, /2026-10-03 23:10/)
  assert.match(view.heroMetaText, /x2/)
  assert.match(view.summaryText, /2\/3/)
  assert.match(view.locationLine, /南京/)
  assert.match(view.locationLine, /N32\.06° E118\.78°/)
  assert.equal(view.rows.length, 1)
  assert.equal(view.rows[0].displayName, '仙女座星系')
  assert.equal(view.rows[0].timeText, '2026-10-01 22:30')
})

test('encodes a v2 QR with target time and simulated flag', () => {
  const qr = m.buildObservationQrContent([
    entry({ entryId: 'a', jd: 2461002.5, timeMode: 'simulated' }),
  ], '我的记录')
  assert.equal(qr.truncated, false)
  assert.equal(qr.included, 1)
  const payload = JSON.parse(m.decodeBase64UrlUtf8(qr.content.split('d=')[1]))
  assert.equal(payload.v, 2)
  assert.equal(payload.n, '我的记录')
  assert.equal(payload.o[0].k, 'nebula|m 42')
  assert.equal(payload.o[0].t, Math.round((2461002.5 - 2440587.5) * 86400))
  assert.equal(payload.o[0].s, 1)
})

test('converts a v2 QR back into an importable observing document', () => {
  const qr = m.buildObservationQrContent([
    entry({ entryId: 'a', jd: 2461002.5, timeMode: 'simulated' }),
    entry({ entryId: 'b', designation: 'M 31', name: 'M 31', nameI18n: '仙女座星系',
      type: 'Galaxy', jd: 2461001.5 }),
  ], '分享列表')
  const document = m.observationShareQrDocument(qr.content, '默认分享')
  assert.ok(document)
  const parsed = JSON.parse(document)
  const list = parsed.observingLists['shared-observations']
  assert.equal(list.name, '分享列表')
  assert.equal(list.objects.length, 2)
  assert.equal(list.objects[0].designation, 'm 42')
  assert.equal(list.objects[0].name, '猎户座大星云')
  assert.equal(list.objects[0].type, 'Nebula')
  assert.equal(list.objects[0].ohos.timeMode, 'simulated')
  assert.ok(Math.abs(list.objects[0].jd - 2461002.5) < 0.000001)
  assert.equal(m.observationShareQrDocument('https://example.invalid/other', 'x'), null)
})

test('inserts and extracts a UTF-8 iTXt block before IEND', () => {
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
  const iend = [0, 0, 0, 0, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82]
  const png = new Uint8Array([...signature, ...iend])
  const text = '{"observingLists":{"a":{"name":"记录"}}}'
  const output = m.insertPngText(png, 'stellarium-observing', text)
  assert.ok(output)
  assert.ok(output.length > png.length)
  assert.equal(m.extractPngText(output, 'stellarium-observing'), text)
  assert.equal(m.extractPngText(output, 'other-keyword'), '')
  assert.equal(m.insertPngText(new Uint8Array([1, 2, 3]), 'k', 'v'), null)
})
