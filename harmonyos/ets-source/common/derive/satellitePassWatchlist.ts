// 卫星过境提醒名单（纯函数，无 UI/NAPI/store 依赖）：
// 默认固定国际空间站 ISS（25544）、中国空间站天宫（48274）、哈勃空间望远镜（20580）；
// 用户可额外添加最多 6 颗本地卫星目录内的自定义卫星，总计不超过 9 颗。

export const SATELLITE_PASS_WATCHLIST_DEFAULT_IDS: string[] = ['25544', '48274', '20580']
export const SATELLITE_PASS_WATCHLIST_MAX_CUSTOM: number = 6
export const SATELLITE_PASS_WATCHLIST_MAX_TOTAL: number = 9
export const SATELLITE_PASS_WATCHLIST_NAME_MAX: number = 80

export interface SatellitePassWatchlistEntry {
  id: string
  name: string
  englishName?: string
}

export interface SatellitePassWatchlistCandidate {
  id: string
  name: string
  englishName: string
  orbitValid: boolean
  outdated: boolean
  ownerShort?: string
  craftType?: string
}

export interface SatellitePassWatchlistChange {
  entries: SatellitePassWatchlistEntry[]
  ok: boolean
  reason: string
}

export interface SatellitePassWatchlistPassLike {
  kind: string
  satCatalogId?: string
  satArchetype?: string
}

export function normalizeSatellitePassWatchlistId(raw: string): string {
  const clean = (raw ?? '').trim()
  if (clean.length === 0 || clean.length > 9) return ''
  for (let i = 0; i < clean.length; i++) {
    const code = clean.charCodeAt(i)
    if (code < 48 || code > 57) return ''
  }
  return clean
}

export function isDefaultSatellitePassWatchlistId(id: string): boolean {
  return SATELLITE_PASS_WATCHLIST_DEFAULT_IDS.indexOf(normalizeSatellitePassWatchlistId(id)) >= 0
}

export function defaultSatellitePassWatchlistLabel(id: string, chinese: boolean): string {
  const clean = normalizeSatellitePassWatchlistId(id)
  if (clean === '25544') return chinese ? '国际空间站 ISS' : 'ISS (ZARYA)'
  if (clean === '48274') return chinese ? '中国空间站 天宫' : 'CSS (TIANHE)'
  if (clean === '20580') return chinese ? '哈勃空间望远镜' : 'HST (Hubble)'
  return clean
}

function sanitizeWatchlistName(raw: string): string {
  const clean = (raw ?? '').replace(/\s+/g, ' ').trim()
  return clean.length > SATELLITE_PASS_WATCHLIST_NAME_MAX ? clean.substring(0, SATELLITE_PASS_WATCHLIST_NAME_MAX) : clean
}

export function normalizeSatellitePassWatchlistEntry(
  raw: SatellitePassWatchlistEntry | undefined
): SatellitePassWatchlistEntry | undefined {
  if (raw === undefined || raw === null) return undefined
  const id = normalizeSatellitePassWatchlistId(raw.id)
  if (id.length === 0 || isDefaultSatellitePassWatchlistId(id)) return undefined
  const name = sanitizeWatchlistName(raw.name ?? '')
  const englishName = sanitizeWatchlistName(raw.englishName ?? '')
  if (name.length === 0 && englishName.length === 0) return undefined
  const entry: SatellitePassWatchlistEntry = {
    id: id,
    name: name.length > 0 ? name : englishName
  }
  if (englishName.length > 0) entry.englishName = englishName
  return entry
}

export function normalizeSatellitePassWatchlistEntries(
  raw: SatellitePassWatchlistEntry[] | undefined
): SatellitePassWatchlistEntry[] {
  if (raw === undefined || raw === null || !Array.isArray(raw)) return []
  const out: SatellitePassWatchlistEntry[] = []
  const seen = new Set<string>()
  for (let i = 0; i < raw.length; i++) {
    if (out.length >= SATELLITE_PASS_WATCHLIST_MAX_CUSTOM) break
    const entry = normalizeSatellitePassWatchlistEntry(raw[i])
    if (entry === undefined || seen.has(entry.id)) continue
    seen.add(entry.id)
    out.push(entry)
  }
  return out
}

export function addSatellitePassWatchlistEntry(
  entries: SatellitePassWatchlistEntry[],
  raw: SatellitePassWatchlistEntry
): SatellitePassWatchlistChange {
  const clean = normalizeSatellitePassWatchlistEntries(entries)
  const id = normalizeSatellitePassWatchlistId(raw.id)
  if (id.length === 0) return { entries: clean, ok: false, reason: 'invalid' }
  if (isDefaultSatellitePassWatchlistId(id)) return { entries: clean, ok: false, reason: 'default' }
  for (let i = 0; i < clean.length; i++) {
    if (clean[i].id === id) return { entries: clean, ok: false, reason: 'duplicate' }
  }
  if (clean.length >= SATELLITE_PASS_WATCHLIST_MAX_CUSTOM) return { entries: clean, ok: false, reason: 'limit' }
  const entry = normalizeSatellitePassWatchlistEntry(raw)
  if (entry === undefined) return { entries: clean, ok: false, reason: 'invalid' }
  return { entries: clean.concat([entry]), ok: true, reason: '' }
}

export function removeSatellitePassWatchlistEntry(
  entries: SatellitePassWatchlistEntry[],
  id: string
): SatellitePassWatchlistEntry[] {
  const target = normalizeSatellitePassWatchlistId(id)
  return normalizeSatellitePassWatchlistEntries(entries).filter((entry: SatellitePassWatchlistEntry): boolean =>
    entry.id !== target)
}

export function watchlistSatelliteIds(entries: SatellitePassWatchlistEntry[] | undefined): string[] {
  const ids: string[] = SATELLITE_PASS_WATCHLIST_DEFAULT_IDS.slice()
  const normalized = normalizeSatellitePassWatchlistEntries(entries)
  for (let i = 0; i < normalized.length; i++) {
    if (ids.indexOf(normalized[i].id) < 0) ids.push(normalized[i].id)
  }
  return ids
}

/**
 * 仅筛选普通卫星过境事件（satellite-pass）：必须命中 watchlist；
 * 星链列车（satArchetype === 'starlink_train'）与卫星凌掩（satellite-*-transit）维持现状，不走本过滤。
 */
export function isWatchlistSatellitePassEvent(
  event: SatellitePassWatchlistPassLike,
  allowedIds: string[]
): boolean {
  if (event.kind !== 'satellite-pass') return false
  if ((event.satArchetype ?? '').trim() === 'starlink_train') return true
  const id = normalizeSatellitePassWatchlistId(event.satCatalogId ?? '')
  if (id.length === 0) return false
  return allowedIds.indexOf(id) >= 0
}

export function filterWatchlistAlertEvents<T extends SatellitePassWatchlistPassLike>(
  events: T[],
  allowedIds: string[]
): T[] {
  const ids = allowedIds.slice()
  return events.filter((event: T): boolean =>
    event.kind !== 'satellite-pass' || isWatchlistSatellitePassEvent(event, ids))
}
