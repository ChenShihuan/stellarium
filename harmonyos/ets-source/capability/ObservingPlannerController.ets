import { CommandPort } from '../bridge/CommandPort'
import { ObservationLogStore } from '../state/ObservationLogStore'
import { ObservationPlanStore } from '../state/ObservationPlanStore'
import {
  ObservationEntriesResponse,
  ObservationExportResponse,
  ObservationHistoryEntry,
  ObservationHistoryResponse,
  ObservationImportResponse,
  ObservationListsResponse,
  ObservationLogEntry,
  ObservationMigrationResponse,
  ObservationPlannerStateResponse,
  ObservationPlansResponse,
  ObservationPlanTargetInput,
  ObservationRecordInput,
  StellariumBridgeResponse
} from '../common/types/StellariumTypes'

// 观测计划/记录控制器：只依赖 CommandPort 与两个 store，不 import ArkUI/NAPI。
// C++ 插件负责采集观测时刻、地点行、J2000 坐标与摘要；控制器只组装命令与刷新快照。
export interface ObservingPlannerHostHooks {
  ensureObservingPanel(): void
  flashHint(text: string): void
}

export class ObservingPlannerController {
  private port: CommandPort | null = null
  private planStore: ObservationPlanStore | null = null
  private logStore: ObservationLogStore | null = null
  private hooks: ObservingPlannerHostHooks | null = null
  private loadSequence: number = 0

  attach(port: CommandPort, planStore: ObservationPlanStore, logStore: ObservationLogStore,
    hooks: ObservingPlannerHostHooks): void {
    this.port = port
    this.planStore = planStore
    this.logStore = logStore
    this.hooks = hooks
  }

  private requirePort(): CommandPort | null {
    return this.port
  }

  private requestReady(name: string, payload: string,
    onOk: (response: StellariumBridgeResponse) => void): boolean {
    const port = this.requirePort()
    if (port === null) return false
    port.requestWhenReady(name, payload, onOk, (failed) => {
      this.notify(failed.error !== undefined ? failed.error : '')
    }, 0, 200, 60)
    return true
  }

  private notify(text: string = ''): void {
    if (text.length > 0 && this.hooks !== null) this.hooks.flashHint(text)
  }

  private applyState(response: ObservationPlannerStateResponse): boolean {
    const planStore = this.planStore
    const logStore = this.logStore
    if (planStore !== null) planStore.applyState(response)
    if (logStore !== null) logStore.applyState(response)
    return response.ok === true
  }

  load(): boolean {
    const port = this.requirePort()
    if (port === null) return false
    const sequence = ++this.loadSequence
    // 唯一 payload 让桥的 consume-on-read 缓存不复用旧快照；命令本身忽略该字段。
    const refreshPayload = JSON.stringify({ nonce: sequence })
    const response = port.request('getObservingPlannerState', refreshPayload) as ObservationPlannerStateResponse
    if (response.ok === true) return this.applyState(response)
    if (response.pending === true || response.error === 'pending') {
      // 面板可能在插桩初始化完成前打开；保留空态而不是把 "pending" 当成错误显示。
      port.requestWhenReady('getObservingPlannerState', refreshPayload, (ready) => {
        if (sequence === this.loadSequence) {
          this.applyState(ready as ObservationPlannerStateResponse)
        }
      }, () => {}, 0, 200, 60)
    }
    return false
  }

  loadPlans(): boolean {
    return this.requestReady('getObservationPlans', '', (raw) => {
      const response = raw as ObservationPlansResponse
      if (this.planStore !== null) this.planStore.applyPlans(response)
    })
  }

  createPlan(name: string, description: string = ''): boolean {
    return this.requestReady('createObservationPlan',
      JSON.stringify({ name: name, description: description }), (raw) => {
        const response = raw as ObservationPlansResponse
        if (this.planStore !== null) this.planStore.applyPlans(response)
        if (response.ok === true && response.plan !== undefined) this.setActivePlan(response.plan.id)
      })
  }

  updatePlan(id: string, name: string, description: string = ''): boolean {
    return this.requestReady('updateObservationPlan',
      JSON.stringify({ id: id, name: name, description: description }), (raw) => {
        const response = raw as ObservationPlansResponse
        if (this.planStore !== null) this.planStore.applyPlans(response)
      })
  }

  deletePlan(id: string): boolean {
    return this.requestReady('deleteObservationPlan', JSON.stringify({ id: id }), () => {
      this.load()
    })
  }

  setActivePlan(id: string): boolean {
    return this.requestReady('setActiveObservationPlan', JSON.stringify({ id: id }), (raw) => {
      const response = raw as ObservationPlansResponse
      if (this.planStore !== null && response.activePlanId !== undefined) {
        this.planStore.activePlanId = response.activePlanId
      }
    })
  }

  addTarget(target: ObservationPlanTargetInput): boolean {
    return this.requestReady('addPlanTarget', JSON.stringify({ target: target }), () => {
      this.load()
    })
  }

  updateTarget(targetKey: string, target: ObservationPlanTargetInput): boolean {
    return this.requestReady('updatePlanTarget',
      JSON.stringify({ targetKey: targetKey, target: target }), () => {
        this.load()
      })
  }

  removeTarget(targetKey: string): boolean {
    return this.requestReady('removePlanTarget', JSON.stringify({ targetKey: targetKey }), () => {
      this.load()
    })
  }

  loadLists(): boolean {
    return this.requestReady('getObservationLists', '', (raw) => {
      const response = raw as ObservationListsResponse
      if (this.logStore !== null) this.logStore.applyLists(response)
    })
  }

  createList(name: string, description: string = ''): boolean {
    return this.requestReady('createObservationList',
      JSON.stringify({ name: name, description: description }), () => {
        this.load()
      })
  }

  renameList(id: string, name: string, description: string = ''): boolean {
    return this.requestReady('renameObservationList',
      JSON.stringify({ id: id, name: name, description: description }), () => {
        this.load()
      })
  }

  deleteList(id: string): boolean {
    return this.requestReady('deleteObservationList', JSON.stringify({ id: id }), () => {
      this.load()
    })
  }

  loadEntries(listId: string = ''): boolean {
    return this.requestReady('getObservationEntries',
      listId.length > 0 ? JSON.stringify({ listId: listId }) : '', (raw) => {
        const response = raw as ObservationEntriesResponse
        if (this.logStore !== null) this.logStore.applyEntries(response)
      })
  }

  // 分享等一次性读取，不替换面板当前 entries，避免改变记录页正在查看的列表。
  entriesFor(listId: string, onDone: (entries: ObservationLogEntry[]) => void): boolean {
    return this.requestReady('getObservationEntries',
      listId.length > 0 ? JSON.stringify({ listId: listId }) : '', (raw) => {
        const response = raw as ObservationEntriesResponse
        const entries = response.ok === true && response.list !== undefined &&
          response.list.entries !== undefined ? response.list.entries : []
        onDone(entries)
      })
  }

  recordObservation(input: ObservationRecordInput, onDone?: () => void): boolean {
    return this.requestReady('appendObservationEntry', JSON.stringify(input), () => {
      this.load()
      if (onDone !== undefined) onDone()
    })
  }

  updateEntry(listId: string, entryId: string, notes: string, magnitude: string,
    onDone?: () => void): boolean {
    return this.requestReady('updateObservationEntry',
      JSON.stringify({ listId: listId, entryId: entryId, notes: notes, magnitude: magnitude }), () => {
        this.load()
        if (onDone !== undefined) onDone()
      })
  }

  deleteEntry(listId: string, entryId: string, onDone?: () => void): boolean {
    return this.requestReady('deleteObservationEntry',
      JSON.stringify({ listId: listId, entryId: entryId }), () => {
        this.load()
        if (onDone !== undefined) onDone()
      })
  }

  history(targetKey: string, onDone: (entries: ObservationHistoryEntry[]) => void): boolean {
    return this.requestReady('getTargetObservationHistory',
      JSON.stringify({ targetKey: targetKey }), (raw) => {
        const response = raw as ObservationHistoryResponse
        onDone(response.ok === true && response.history !== undefined ? response.history : [])
      })
  }

  importContent(content: string, mode: string, strategy: string,
    onDone: (response: ObservationImportResponse | null) => void): boolean {
    return this.requestReady('importObservations',
      JSON.stringify({ content: content, mode: mode, strategy: strategy }), (raw) => {
        const response = raw as ObservationImportResponse
        if (response.ok === true) this.load()
        onDone(response.ok === true ? response : null)
      })
  }

  exportList(all: boolean, listId: string,
    onDone: (response: ObservationExportResponse | null) => void): boolean {
    return this.requestReady('exportObservationList',
      JSON.stringify({ all: all, listId: listId }), (raw) => {
        const response = raw as ObservationExportResponse
        onDone(response.ok === true ? response : null)
      })
  }

  migrateLegacy(legacyJson: string,
    onDone: (response: ObservationMigrationResponse | null) => void): boolean {
    return this.requestReady('migrateLegacyObservingRecords',
      JSON.stringify({ legacy: legacyJson }), (raw) => {
        const response = raw as ObservationMigrationResponse
        if (response.ok === true) this.load()
        onDone(response.ok === true ? response : null)
      })
  }

  ensurePanel(): void {
    if (this.hooks !== null) this.hooks.ensureObservingPanel()
  }
}
