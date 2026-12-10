import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

const root = new URL('../', import.meta.url)
const read = (file) => readFileSync(new URL('harmonyos/ets-source/' + file, root), 'utf8')

test('observing panel exposes plan tab and passes both planner stores', () => {
  const panel = read('panels/panels/ObservingPanel.ets')
  assert.match(panel, /import \{ ObservingPlanTab \}/)
  assert.match(panel, /@ObjectLink observationPlanStore: ObservationPlanStore/)
  assert.match(panel, /@ObjectLink observationLogStore: ObservationLogStore/)
  assert.match(panel, /id\('obs-tab-plan'\)/)
  assert.match(panel, /activeTab === 'plan'/)
  assert.match(panel, /ObservingPlanTab\(\{/)
  const host = read('pages/MainWindowNativeNode.ets')
  assert.match(host, /this\.observingPlannerCtl\(\)\.load\(\)/)
  assert.match(panel, /@StorageLink\('stellariumObservingTab'\) private activeTab: string = 'plan'/)
  assert.match(host, /observationPlanStore: this\.observationPlanStore/)
  assert.match(host, /observationLogStore: this\.observationLogStore/)
})

test('plan tab covers filters, target cards, record, edit and history anchors', () => {
  const tab = read('panels/observing/ObservingPlanTab.ets')
  for (const id of [
    'obs-plan-new', 'obs-plan-menu', 'obs-plan-menu-rename', 'obs-plan-menu-delete',
    'obs-plan-empty-search', 'obs-plan-empty-tonight',
    'obs-plan-name-input', 'obs-plan-description-input',
    'obs-plan-dialog-save', 'obs-plan-dialog-cancel',
    'obs-plan-date-input', 'obs-plan-notes-input',
    'obs-plan-edit-save', 'obs-plan-edit-cancel',
    'obs-record-magnitude', 'obs-record-notes', 'obs-record-save', 'obs-record-cancel',
    'obs-plan-history-close'
  ]) {
    assert.ok(tab.includes(`.id('${id}')`), `missing anchor ${id}`)
  }
  assert.match(tab, /obs-plan-filter-/)
  assert.match(tab, /obs-plan-rowmenu-history-/)
  assert.match(tab, /obs-plan-rowmenu-edit-/)
  assert.match(tab, /obs-plan-rowmenu-remove-/)
  assert.match(tab, /obs-plan-record-/)
  assert.match(tab, /onRecordTarget\(target, this\.recordListId/)
})

test('detail and tonight entry points add to the active observation plan', () => {
  const host = read('pages/MainWindowNativeNode.ets')
  assert.match(host, /private selectedObservationPlanTarget\(\)/)
  assert.match(host, /this\.observationPlanStore\.target\(key\)/)
  assert.match(host, /this\.observingPlannerCtl\(\)\.removeTarget\(key\)/)
  assert.match(host, /this\.observingPlannerCtl\(\)\.addTarget\(target\)/)
  assert.match(host, /private addWutTargetToObservingList/)
  assert.match(host, /this\.observingPlannerCtl\(\)\.addTarget\(input\)/)
  assert.match(host, /selectedObjectClass/)
  assert.match(host, /target\.objectType/)
})

test('records tab replaces the legacy list page with list/entry management anchors', () => {
  const panel = read('panels/panels/ObservingPanel.ets')
  assert.match(panel, /import \{ ObservingRecordsTab \}/)
  assert.match(panel, /ObservationsRecordsTab|ObservingRecordsTab\(\{/)
  assert.match(panel, /obs-tab-records/)
  assert.doesNotMatch(panel, /obs-tab-list/)
  assert.doesNotMatch(panel, /obs-add-target/)
  const tab = read('panels/observing/ObservingRecordsTab.ets')
  for (const id of [
    'obs-records-list-new', 'obs-records-list-menu', 'obs-records-list-rename',
    'obs-records-list-delete', 'obs-records-record-current', 'obs-records-import',
    'obs-records-export', 'obs-records-export-sol', 'obs-records-export-ol',
    'obs-records-list-name-input', 'obs-records-list-desc-input',
    'obs-records-record-magnitude', 'obs-records-record-notes',
    'obs-records-record-save', 'obs-records-record-cancel',
    'obs-records-edit-magnitude', 'obs-records-edit-notes',
    'obs-records-edit-save', 'obs-records-edit-cancel', 'obs-records-empty-record',
    'obs-records-import-file', 'obs-records-import-image', 'obs-records-share',
    'obs-records-share-embed', 'obs-records-share-cancel', 'obs-records-share-save',
    'obs-records-share-confirm'
  ]) {
    assert.ok(tab.includes(`.id('${id}')`), `missing records anchor ${id}`)
  }
  assert.match(tab, /obs-records-rowmenu-edit-/)
  assert.match(tab, /obs-records-rowmenu-delete-/)
  assert.match(tab, /onShare: \(listId: string, embedFull: boolean, saveOnly: boolean\)/)
  assert.match(tab, /onImportImage/)
  const planner = read('capability/ObservingPlannerController.ets')
  assert.match(planner, /entriesFor\(listId: string/)
  const host = read('pages/MainWindowNativeNode.ets')
  assert.match(host, /private shareObservationRecords/)
  assert.match(host, /renderObservationShare/)
  assert.match(host, /pickPngText\('stellarium-observing'\)/)
  assert.match(host, /observationShareQrDocument\(uri/)
  assert.match(host, /private recordCurrentObservation/)
  assert.match(host, /private importObservationRecords/)
  assert.match(host, /private exportObservationRecords/)
})

test('planner writes retry through the bridge and refresh with a unique snapshot', () => {
  const controller = read('capability/ObservingPlannerController.ets')
  assert.match(controller, /requestWhenReady/)
  assert.match(controller, /nonce: sequence/)
  assert.match(controller, /recordObservation\(input: ObservationRecordInput.*\): boolean/)
})
