import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const root = new URL('../', import.meta.url);
const read = (file) => readFileSync(new URL('harmonyos/ets-source/' + file, root), 'utf8');

test('audio control lives in a dedicated Settings tab', () => {
  const settings = read('panels/panels/SettingsPanel.ets');
  const labels = read('common/derive/labels.ets');
  const tab = read('panels/settings/AudioSettingsTab.ets');
  assert.match(settings, /\{ label: I18n\.t\('panel_audio_ctrl'\), id: 9 \}/);
  const tabs = settings.slice(settings.indexOf('ForEach(['), settings.indexOf('] as TabItem[]'));
  assert.ok(tabs.indexOf("id: 3") < tabs.indexOf("id: 9"), 'audio tab must follow time tab');
  assert.ok(tabs.indexOf("id: 9") < tabs.indexOf("id: 6"), 'audio tab must precede extensions tab');
  assert.match(settings, /configTab === 9[\s\S]{0,120}AudioSettingsTab\(\{[\s\S]{0,80}audioStore: this\.audioStore/);
  assert.match(labels, /configTab === 9\) return I18n\.t\('panel_audio_ctrl'\)/);
  assert.match(tab, /@ObjectLink audioStore: AudioStore/);
  assert.match(tab, /this\.audioStore\.setMusicEnabled/);
  assert.match(tab, /this\.audioStore\.setSfxEnabled/);
  assert.doesNotMatch(tab, /^\s*Scroll\(\)/m);
});

test('legacy audio panel redirects to the Settings audio tab', () => {
  const host = read('pages/MainWindowNativeNode.ets');
  const actions = read('common/derive/actions.ets');
  const automation = actions.slice(actions.indexOf('export function automationHubActions'));
  assert.match(host, /panel === 'audio'\) \{[\s\S]{0,220}this\.configTab = 9[\s\S]{0,80}panel = 'settings'/);
  assert.doesNotMatch(host, /activePanel === 'audio'/);
  assert.doesNotMatch(host, /AudioPanel\(/);
  assert.ok(!automation.includes("panel: 'audio'"));
});
