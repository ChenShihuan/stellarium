import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = (path) => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const actions = read('harmonyos/ets-source/common/derive/actions.ets');
const labels = read('harmonyos/ets-source/common/derive/labels.ets');
const host = read('harmonyos/ets-source/pages/MainWindowNativeNode.ets');
const skycult = read('harmonyos/ets-source/common/derive/skycult.ets');
const i18n = read('harmonyos/ets-source/capability/I18n.ets');

function slice(source, start, end) {
  const begin = source.indexOf(start);
  const finish = source.indexOf(end, begin + 1);
  assert.ok(begin >= 0 && finish > begin, start);
  return source.slice(begin, finish);
}

function actionApi(zh = true, widgets = true) {
  const code = slice(actions, 'export function moreActions', 'export function automationHubActions')
    .replaceAll('export function ', 'function ');
  const I18n = {
    t: (key) => key,
    getLanguage: () => zh ? 'zh_CN' : 'en',
    pluginName: (name) => name
  };
  return new Function('I18n', 'DEV_TOOLS_ENABLED', 'WIDGETS_FEATURE_ENABLED',
    stripTypeScriptTypes(code) + '; return { moreActions, skyDataHubActions };')(
    I18n, false, widgets);
}

test('calendar and astronomy calculations are first-level More entries and world calendars live in sky data', () => {
  const api = actionApi(true);
  assert.ok(!actions.includes('astronomyHub'));
  assert.ok(!actions.includes('astronomyHubActions'));
  const dataPanels = api.skyDataHubActions().map((item) => item.panel);
  assert.deepEqual(dataPanels, ['catalogs', 'minorBodies', 'nomenclature', 'satellites',
    'meteorshowers', 'nebulaTextures', 'scenery3d', 'calendars']);
  assert.deepEqual(api.skyDataHubActions().map((item) => item.label),
    ['panel_catalogs', '小天体目录', '行星地貌图集', 'panel_satellites', 'panel_meteorshowers',
      'nebula_texture_title', 'Scenery3d', '世界多历法']);
  assert.deepEqual(actionApi(true, false).skyDataHubActions().map((item) => item.panel), dataPanels);
  const more = api.moreActions();
  const calendar = more.find((item) => item.panel === 'calendar');
  const astro = more.find((item) => item.panel === 'astro');
  const dataHub = more.find((item) => item.panel === 'dataHub');
  const automation = more.find((item) => item.panel === 'automationHub');
  assert.ok(calendar !== undefined && astro !== undefined);
  assert.equal(calendar.label, '天象日历');
  assert.equal(astro.label, 'i0274');
  assert.equal(calendar.section, 'more_section_astronomy_extensions');
  assert.equal(astro.section, 'more_section_astronomy_extensions');
  assert.equal(dataHub.label, 'more_sky_data');
  assert.ok(!more.some((item) => item.panel === 'astronomyHub'));
  assert.ok(more.findIndex((item) => item.panel === 'calendar') < more.findIndex((item) => item.panel === 'astro'));
  assert.ok(more.findIndex((item) => item.panel === 'astro') < more.findIndex((item) => item.panel === 'dataHub'));
  assert.ok(more.findIndex((item) => item.panel === 'dataHub') < more.findIndex((item) => item.panel === 'automationHub'));
  assert.equal(automation.label, 'more_automation');
  const notifications = more.find((item) => item.panel === 'notifications');
  assert.equal(notifications?.label, 'panel_notifications');
  assert.equal(notifications?.section, 'more_section_system');
  assert.ok(more.indexOf(notifications) > more.findIndex((item) => item.panel === 'settings'));
  assert.ok(!more.some((item) => item.panel === 'tools'));
  assert.ok(!more.some((item) => item.panel === 'widgets' && item.section === 'more_section_astronomy_extensions'));
  const withWidgets = actionApi(true, true).moreActions();
  assert.ok(withWidgets.some((item) => item.panel === 'widgets' && item.section === 'more_section_system'));
  const en = actionApi(false).moreActions();
  assert.equal(en.find((item) => item.panel === 'calendar').label, 'Astronomy calendar');
  assert.equal(en.find((item) => item.panel === 'astro').label, 'i0274');
  assert.equal(en.find((item) => item.panel === 'dataHub').label, 'more_sky_data');
});

test('routes, titles and panel dispatch remove the astronomy hub level', () => {
  assert.match(actions, /panel === 'observeHub' \|\| panel === 'dataHub' \|\| panel === 'automationHub'\) return 'more'/);
  assert.ok(!actions.includes("'astronomyHub'"));
  assert.ok(!labels.includes("activePanel === 'astronomyHub'"));
  assert.ok(!labels.includes("more_astronomy"));
  assert.ok(!host.includes('astronomyHub'));
  assert.ok(!host.includes('astronomyHubActions'));
  assert.ok(!skycult.includes("'astronomyHub'"));
  assert.match(skycult, /'calendars'/);
  assert.match(i18n, /'more_section_astronomy_extensions': \{ 'en': 'Astronomy & extensions', 'zh_CN': '天文与扩展'/);
  assert.ok(!i18n.includes("'more_astronomy':") && !i18n.includes("'more_astronomy_desc':"));
  assert.match(i18n, /'more_sky_data': \{ 'en': 'Sky data', 'zh_CN': '天体数据'/);
  assert.match(i18n, /'more_sky_data_desc': \{ 'en': 'Star catalogs, minor bodies, satellites, meteor showers, scenes and world calendars', 'zh_CN': '星表、小天体、卫星、流星雨、地景与世界历法'/);
  assert.ok(actions.includes("export function moreActions"));
  assert.ok(actions.includes("export function skyDataHubActions"));
});

test('legacy tools links stay on the tools hub while diagnostic log is opened only from Help and About', () => {
  const more = actionApi(true).moreActions();
  assert.ok(!more.some((item) => item.panel === 'tools'));
  assert.ok(!more.some((item) => item.panel === 'diagnosticsLog'));
  assert.match(host, /if \(panel === 'tools'\) panel = 'automationHub'/);
  assert.match(actions, /if \(panel === 'tools'\) return 'more'/);
  assert.match(host, /onOpenDiagnostics: \(\) => \{ this\.openSubPanel\('diagnosticsLog'\) \}/);
  assert.match(host, /else if \(this\.activePanel === 'diagnosticsLog'\)/);
  assert.match(labels, /activePanel === 'notifications'/);
  assert.match(labels, /activePanel === 'diagnosticsLog'/);
  assert.match(labels, /I18n\.t\('panel_diagnostics'\)/);
  const helpHome = read('harmonyos/ets-source/panels/help/HelpHome.ets');
  const about = read('harmonyos/ets-source/panels/settings/AboutSection.ets');
  assert.match(helpHome, /onOpenDiagnostics\(\)/);
  assert.match(about, /onOpenDiagnostics\(\)/);
  assert.match(host, /SkyRelayPanel\(\{/);
  assert.match(host, /onSessionExport: \(\) => \{ this\.sessionToolStore\.sessionExport\(\) \}/);
  assert.match(host, /HubActionList\(\{[^}]*actions: automationHubActions\(\)/);
  const relay = read('harmonyos/ets-source/panels/panels/SkyRelayPanel.ets');
  assert.match(relay, /onScreenshot/);
  assert.match(relay, /tools_config_backup/);
  assert.match(relay, /SessionContinuitySection/);
  assert.doesNotMatch(relay, /loadLog|logVisible|onLoadLog/);
  assert.doesNotMatch(host, /ToolsAutomationPanel|ToolsUtilitiesSection/);
});

test('Sky Relay is a child action of Tools & Automation rather than an inline hub section', () => {
  assert.match(actions, /icon: 'forward', label: I18n\.t\('panel_sky_relay'\), panel: 'skyRelay'/);
  assert.match(actions, /automationHubActions\(\)\.some\(\(item: ShellAction\) => item\.panel === panel\)\) return 'automationHub'/);
  assert.match(skycult, /'skyRelay'/);
  assert.match(labels, /activePanel === 'skyRelay'[\s\S]{0,80}panel_sky_relay/);
  assert.match(i18n, /'panel_sky_relay': \{ 'en': 'Sky Relay', 'zh_CN': '星空接力'/);
  assert.match(host, /else if \(this\.activePanel === 'skyRelay'\)/);
});
