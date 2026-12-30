// 卫星过境提醒名单：设置页自定义卫星目录搜索、添加/移除（默认 ISS/天宫/哈勃固定，自定义最多 6 颗）。
// 仅经 CommandPort 查询本地卫星目录，不 import ArkUI/@ohos/getUIContext，不直接处理权限/订阅；
// 名单落盘与订阅对账由 NotificationController 负责，经 hooks.commitWatchlist 回注。
import { CommandPort } from '../bridge/CommandPort'
import { StellariumBridgeResponse } from '../pages/StellariumTypes'
import { NotificationStore } from '../state/NotificationStore'
import { SatelliteListItem, SatellitesResponse } from '../common/types/MainWindowModels'
import { SatellitePassWatchlistCandidate, SatellitePassWatchlistEntry, addSatellitePassWatchlistEntry, normalizeSatellitePassWatchlistEntries, normalizeSatellitePassWatchlistId, removeSatellitePassWatchlistEntry, watchlistSatelliteIds } from '../common/derive/satellitePassWatchlist'

export interface SatellitePassWatchlistHostHooks {
  commitWatchlist(entries: SatellitePassWatchlistEntry[]): void
  language?(): string
}

const SEARCH_DEBOUNCE_MS: number = 260
const SEARCH_QUERY_MAX: number = 48
const SEARCH_FETCH_LIMIT: number = 20
const SEARCH_RESULT_MAX: number = 12

export class SatellitePassWatchlistController {
  private port: CommandPort
  private store: NotificationStore
  private hooks: SatellitePassWatchlistHostHooks
  private searchTimer: number = 0
  private searchSequence: number = 0
  private disposed: boolean = false

  constructor(port: CommandPort, store: NotificationStore, hooks: SatellitePassWatchlistHostHooks) {
    this.port = port
    this.store = store
    this.hooks = hooks
  }

  private isZh(): boolean {
    const lang = this.hooks.language !== undefined ? this.hooks.language() : 'zh'
    return lang.toLowerCase().startsWith('zh')
  }

  dispose(): void {
    this.disposed = true
    this.searchSequence += 1
    if (this.searchTimer !== 0) {
      clearTimeout(this.searchTimer)
      this.searchTimer = 0
    }
    this.store.satelliteWatchlistSearching = false
  }

  setSearchQuery(query: string): void {
    if (this.disposed) return
    const clean = (query ?? '').split('|').join(' ').slice(0, SEARCH_QUERY_MAX)
    this.store.satelliteWatchlistQuery = clean
    this.store.satelliteWatchlistMessage = ''
    this.searchSequence += 1
    if (this.searchTimer !== 0) {
      clearTimeout(this.searchTimer)
      this.searchTimer = 0
    }
    const trimmed = clean.trim()
    if (trimmed.length === 0) {
      this.store.satelliteWatchlistResults = []
      this.store.satelliteWatchlistSearching = false
      return
    }
    this.searchTimer = setTimeout(() => {
      this.searchTimer = 0
      this.runSearch(trimmed)
    }, SEARCH_DEBOUNCE_MS) as number
  }

  private runSearch(query: string): void {
    if (this.disposed) return
    const port = this.port
    if (port === null) return
    const sequence = ++this.searchSequence
    this.store.satelliteWatchlistSearching = true
    port.requestInteractive('getSatellites', '|' + query + '|' + SEARCH_FETCH_LIMIT.toString(),
      (r: StellariumBridgeResponse): void => {
        if (this.disposed || sequence !== this.searchSequence) return
        this.store.satelliteWatchlistSearching = false
        const resp = r as Object as SatellitesResponse
        const data = resp.satellites
        const items: SatelliteListItem[] = data !== undefined && Array.isArray(data.items) ? data.items : []
        const occupied: string[] = watchlistSatelliteIds(this.store.satellitePassCustom)
        const results: SatellitePassWatchlistCandidate[] = []
        for (let i = 0; i < items.length && results.length < SEARCH_RESULT_MAX; i++) {
          const item = items[i]
          const id = normalizeSatellitePassWatchlistId(item.id ?? '')
          if (id.length === 0 || occupied.indexOf(id) >= 0) continue
          if (item.orbitValid === false || item.outdated === true) continue
          const rawName = (item.name ?? '').trim()
          const englishName = (item.englishName ?? '').trim()
          if (rawName.length === 0 && englishName.length === 0) continue
          const candidate: SatellitePassWatchlistCandidate = {
            id: id,
            name: rawName.length > 0 ? rawName : englishName,
            englishName: englishName,
            orbitValid: true,
            outdated: false
          }
          if (item.ownerShort !== undefined && item.ownerShort.length > 0) candidate.ownerShort = item.ownerShort
          if (item.craftType !== undefined && item.craftType.length > 0) candidate.craftType = item.craftType
          results.push(candidate)
        }
        this.store.satelliteWatchlistResults = results
        this.store.satelliteWatchlistMessage = results.length === 0
          ? (this.isZh() ? '未找到可添加的卫星，请检查名称或 NORAD 编号。'
            : 'No addable satellite found. Check the name or NORAD ID.')
          : ''
      },
      (_failure: StellariumBridgeResponse): void => {
        if (this.disposed || sequence !== this.searchSequence) return
        this.store.satelliteWatchlistSearching = false
        this.store.satelliteWatchlistResults = []
        this.store.satelliteWatchlistMessage = this.isZh()
          ? '卫星目录查询失败，请稍后重试。' : 'Satellite catalog query failed. Please retry.'
      })
  }

  private changeFailureText(reason: string): string {
    const zh = this.isZh()
    if (reason === 'limit') return zh ? '最多只能添加 6 颗自定义卫星。' : 'Up to 6 custom satellites can be added.'
    if (reason === 'duplicate') return zh ? '该卫星已在名单中。' : 'This satellite is already in the list.'
    if (reason === 'default') return zh ? '国际空间站、中国空间站与哈勃已默认包含。' : 'ISS, CSS and Hubble are included by default.'
    return zh ? '无法添加该卫星。' : 'This satellite cannot be added.'
  }

  addSatellite(id: string): boolean {
    if (this.disposed) return false
    const cleanId = normalizeSatellitePassWatchlistId(id)
    if (cleanId.length === 0) return false
    let candidate: SatellitePassWatchlistCandidate | undefined = undefined
    for (let i = 0; i < this.store.satelliteWatchlistResults.length; i++) {
      const item = this.store.satelliteWatchlistResults[i]
      if (item.id === cleanId) {
        candidate = item
        break
      }
    }
    if (candidate === undefined) {
      this.store.satelliteWatchlistMessage = this.isZh()
        ? '请从搜索结果中选择要添加的卫星。' : 'Choose a satellite from the search results.'
      return false
    }
    const entry: SatellitePassWatchlistEntry = { id: candidate.id, name: candidate.name }
    const englishName = candidate.englishName.trim()
    if (englishName.length > 0) entry.englishName = englishName
    const change = addSatellitePassWatchlistEntry(this.store.satellitePassCustom, entry)
    if (!change.ok) {
      this.store.satelliteWatchlistMessage = this.changeFailureText(change.reason)
      return false
    }
    this.store.satelliteWatchlistMessage = ''
    this.hooks.commitWatchlist(change.entries)
    this.store.satelliteWatchlistResults = this.store.satelliteWatchlistResults.filter(
      (item: SatellitePassWatchlistCandidate): boolean => item.id !== cleanId)
    return true
  }

  removeSatellite(id: string): void {
    if (this.disposed) return
    const before = normalizeSatellitePassWatchlistEntries(this.store.satellitePassCustom)
    const next = removeSatellitePassWatchlistEntry(this.store.satellitePassCustom, id)
    if (next.length === before.length) return
    this.store.satelliteWatchlistMessage = ''
    this.hooks.commitWatchlist(next)
  }
}
