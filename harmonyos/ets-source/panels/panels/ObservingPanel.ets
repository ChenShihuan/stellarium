import { Theme } from '@kit.ArkUI'
import { panelFontSize } from '../../common/ui/UiTypography'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import { I18n } from '../../pages/I18n'
import { WutTarget, ObservationHistoryEntry, ObservationPlanTarget } from '../../pages/StellariumTypes'
import { WutStore } from '../../state/WutStore'
import { ObservationPlanStore } from '../../state/ObservationPlanStore'
import { ObservationLogStore } from '../../state/ObservationLogStore'
import { ObservingPlanTab } from '../observing/ObservingPlanTab'
import { ObservingRecordsTab } from '../observing/ObservingRecordsTab'
import { observationPlanTargetKey } from '../../common/derive/observingPlan'
import { UI_RADIUS_CONTROL } from '../../common/ui/UiTokens'

// 观测面板：观测计划 / 观测记录 / 今晚推荐三页签。
// 计划与记录页各自消费 Observed stores；本组件只保留页签、WUT 列表与跨域回调。
@Component
export struct ObservingPanel {
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @ObjectLink wutStore: WutStore
  @ObjectLink observationPlanStore: ObservationPlanStore
  @ObjectLink observationLogStore: ObservationLogStore
  @State private c: ThemeSlots = DEFAULT_SLOTS
  // 语义 CLI setObservingTab 与面板页签共用同一状态。
  @StorageLink('stellariumObservingTab') private activeTab: string = 'plan'

  onOpenSearch: () => void = () => {}
  onSelectCategory: (category: string) => void = () => {}
  onRefreshTargets: () => void = () => {}
  onJumpTarget: (target: WutTarget) => void = () => {}
  onAddTarget: (target: WutTarget) => void = () => {}
  targetTitleOf: (target: WutTarget) => string = () => ''
  targetSubtitleOf: (target: WutTarget) => string = () => ''
  typeOf: (type: string) => string = (type: string) => type

  onCreatePlan: (name: string, description: string) => boolean = () => false
  onRenamePlan: (id: string, name: string, description: string) => boolean = () => false
  onDeletePlan: (id: string) => void = () => {}
  onSetActivePlan: (id: string) => void = () => {}
  onRemovePlanTarget: (targetKey: string) => void = () => {}
  onUpdatePlanTarget: (targetKey: string, priority: string, plannedDate: string, notes: string) => boolean =
    () => false
  onRecordPlanTarget: (target: ObservationPlanTarget, listId: string, magnitude: string, notes: string) => boolean =
    () => false
  onLoadTargetHistory: (targetKey: string, onDone: (entries: ObservationHistoryEntry[]) => void) => void =
    (targetKey: string, onDone: (entries: ObservationHistoryEntry[]) => void) => { onDone([]) }

  onLoadEntries: (listId: string) => void = () => {}
  onCreateList: (name: string, description: string) => boolean = () => false
  onRenameList: (id: string, name: string, description: string) => boolean = () => false
  onDeleteList: (id: string) => void = () => {}
  onRecordCurrent: (listId: string, magnitude: string, notes: string) => boolean = () => false
  onUpdateEntry: (listId: string, entryId: string, notes: string, magnitude: string) => boolean = () => false
  onDeleteEntry: (listId: string, entryId: string) => void = () => {}
  onImportFile: () => void = () => {}
  onImportImage: () => void = () => {}
  onExportCurrent: (listId: string) => void = () => {}
  onExportAll: () => void = () => {}
  onShare: (listId: string, embedFull: boolean, saveOnly: boolean) => void =
    (listId: string, embedFull: boolean, saveOnly: boolean) => {}

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  private wutInPlan(target: WutTarget): boolean {
    const designation = (target.englishName ?? '').trim().length > 0
      ? (target.englishName ?? '').trim() : (target.name ?? '').trim()
    if (designation.length === 0) return false
    return this.observationPlanStore.target(observationPlanTargetKey(target.objectType ?? '', designation)) !== null
  }

  @Builder
  private planTab() {
    ObservingPlanTab({
      planStore: this.observationPlanStore,
      logStore: this.observationLogStore,
      onCreatePlan: (name: string, description: string): boolean => this.onCreatePlan(name, description),
      onRenamePlan: (id: string, name: string, description: string): boolean =>
        this.onRenamePlan(id, name, description),
      onDeletePlan: (id: string): void => { this.onDeletePlan(id) },
      onSetActivePlan: (id: string): void => { this.onSetActivePlan(id) },
      onRemoveTarget: (targetKey: string): void => { this.onRemovePlanTarget(targetKey) },
      onUpdateTarget: (targetKey: string, priority: string, plannedDate: string, notes: string): boolean =>
        this.onUpdatePlanTarget(targetKey, priority, plannedDate, notes),
      onRecordTarget: (target: ObservationPlanTarget, listId: string, magnitude: string, notes: string): boolean =>
        this.onRecordPlanTarget(target, listId, magnitude, notes),
      onLoadHistory: (targetKey: string, onDone: (entries: ObservationHistoryEntry[]) => void): void =>
        this.onLoadTargetHistory(targetKey, onDone),
      onOpenSearch: (): void => { this.onOpenSearch() },
      onSetTab: (tab: string): void => { this.activeTab = tab }
    })
  }

  @Builder
  private recordsTab() {
    ObservingRecordsTab({
      logStore: this.observationLogStore,
      onLoadEntries: (listId: string): void => { this.onLoadEntries(listId) },
      onCreateList: (name: string, description: string): boolean => this.onCreateList(name, description),
      onRenameList: (id: string, name: string, description: string): boolean =>
        this.onRenameList(id, name, description),
      onDeleteList: (id: string): void => { this.onDeleteList(id) },
      onRecordCurrent: (listId: string, magnitude: string, notes: string): boolean =>
        this.onRecordCurrent(listId, magnitude, notes),
      onUpdateEntry: (listId: string, entryId: string, notes: string, magnitude: string): boolean =>
        this.onUpdateEntry(listId, entryId, notes, magnitude),
      onDeleteEntry: (listId: string, entryId: string): void => { this.onDeleteEntry(listId, entryId) },
      onImportFile: (): void => { this.onImportFile() },
      onImportImage: (): void => { this.onImportImage() },
      onExportCurrent: (listId: string): void => { this.onExportCurrent(listId) },
      onExportAll: (): void => { this.onExportAll() },
      onShare: (listId: string, embedFull: boolean, saveOnly: boolean): void =>
        { this.onShare(listId, embedFull, saveOnly) }
    })
  }

  @Builder
  private tonightTab() {
    Column({ space: 8 }) {
      Text(I18n.t('i0130')).fontSize(panelFontSize(13, this.readableUi)).fontColor(this.c.sub).width('100%').padding({ left: 4 }).margin({ top: 2 })
      Row({ space: 6 }) {
        ForEach(['planets', 'stars', 'messier'], (category: string) => {
          Text(category === 'planets' ? I18n.t('s0743') : (category === 'stars' ? I18n.t('s0744') : '梅西耶'))
            .fontSize(panelFontSize(11, this.readableUi)).fontColor(this.wutStore.wutCategory === category ? this.c.onAccent : this.c.sub)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .backgroundColor(this.wutStore.wutCategory === category ? this.c.accent : this.c.bg)
            .borderRadius(UI_RADIUS_CONTROL)
            .onClick(() => { this.onSelectCategory(category) })
        }, (category: string) => category)
        Text('').layoutWeight(1)
        Button(I18n.t('observing_refresh')).fontSize(10).fontColor(this.c.sub).backgroundColor(this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL).height(28).padding({ left: 9, right: 9 })
          .onClick(() => { this.onRefreshTargets() })
      }.width('100%').padding({ left: 4, right: 4 })
      if (this.wutStore.wutLoading) {
        Row({ space: 8 }) {
          LoadingProgress().width(20).height(20).color(this.c.accent)
          Text(this.wutStore.wutProgress.length > 0 ? this.wutStore.wutProgress : I18n.t('observing_loading')).fontSize(11).fontColor(this.c.sub)
        }.width('100%').padding({ left: 8, top: 7, bottom: 7 })
      } else if (this.wutStore.wutTargets.length > 0) {
        ForEach(this.wutStore.wutTargets.slice(0, 5), (target: WutTarget) => {
          Row({ space: 9 }) {
            Column({ space: 2 }) {
              Row({ space: 6 }) {
                Text(this.targetTitleOf(target)).fontSize(panelFontSize(14, this.readableUi)).fontColor(this.c.text).fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.typeOf(target.type ?? '')).fontSize(panelFontSize(11, this.readableUi)).fontColor(this.c.sub).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              }.width('100%')
              if (this.targetSubtitleOf(target).length > 0) {
                Text(this.targetSubtitleOf(target)).fontSize(panelFontSize(11, this.readableUi)).fontColor(this.c.sub).width('100%').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              Text('高度 ' + (target.altitude ?? 0).toFixed(0) + '°  方位 ' + (target.azimuth ?? 0).toFixed(0) + '°  ' + (target.magnitude ?? 0).toFixed(1) + ' 等')
                .fontSize(panelFontSize(11, this.readableUi)).fontColor(this.c.sub).width('100%').maxLines(1)
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Button(I18n.t('btn_center')).fontSize(panelFontSize(11, this.readableUi)).fontColor(this.c.accent).backgroundColor(this.c.bg)
              .borderRadius(UI_RADIUS_CONTROL).height(34).padding({ left: 10, right: 10 })
              .onClick(() => { this.onJumpTarget(target) })
            if (this.wutInPlan(target)) {
              Text(I18n.t('s0739')).fontSize(10).fontColor(this.c.accent).padding({ left: 5, right: 5, top: 7, bottom: 7 })
            } else {
              Button(I18n.t('s0738')).fontSize(panelFontSize(11, this.readableUi)).fontColor(this.c.text).backgroundColor(this.c.bg)
                .borderRadius(UI_RADIUS_CONTROL).height(34).padding({ left: 10, right: 10 })
                .onClick(() => { this.onAddTarget(target) })
            }
          }.width('100%').padding({ left: 10, right: 8, top: 8, bottom: 8 })
            .backgroundColor(this.c.bg).border({ width: 1, color: this.c.border }).borderRadius(UI_RADIUS_CONTROL)
        }, (target: WutTarget, index: number) => target.englishName ?? index.toString())
      } else if (this.wutStore.wutHint.length > 0) {
        Text(this.wutStore.wutHint).fontSize(panelFontSize(12, this.readableUi)).fontColor(this.c.sub).width('100%').padding({ left: 8, top: 8, bottom: 8 })
      }
    }.width('100%').padding({ left: 4, right: 4 })
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(I18n.t('panel_observing_planner')).fontSize(panelFontSize(16, this.readableUi)).fontColor(this.c.text).layoutWeight(1)
        if (this.observationLogStore.loaded) {
          Text(I18n.t('observing_list_saved')).fontSize(10).fontColor(this.c.sub).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.width('100%').padding({ left: 4, right: 4 })
      Row({ space: 8 }) {
        Text(I18n.t('obs_tab_plan'))
          .fontSize(panelFontSize(12, this.readableUi))
          .fontColor(this.activeTab === 'plan' ? this.c.onAccent : this.c.sub)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(this.activeTab === 'plan' ? this.c.accent : this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL)
          .id('obs-tab-plan')
          .onClick(() => { this.activeTab = 'plan' })
        Text(I18n.t('obs_tab_records'))
          .fontSize(panelFontSize(12, this.readableUi))
          .fontColor(this.activeTab === 'records' ? this.c.onAccent : this.c.sub)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(this.activeTab === 'records' ? this.c.accent : this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL)
          .id('obs-tab-records')
          .onClick(() => { this.activeTab = 'records' })
        Text(I18n.t('obs_tab_tonight'))
          .fontSize(panelFontSize(12, this.readableUi))
          .fontColor(this.activeTab === 'tonight' ? this.c.onAccent : this.c.sub)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(this.activeTab === 'tonight' ? this.c.accent : this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL)
          .id('obs-tab-tonight')
          .onClick(() => { this.activeTab = 'tonight' })
        Text('').layoutWeight(1)
      }.width('100%').padding({ left: 4, right: 4 })
      if (this.activeTab === 'plan') {
        this.planTab()
      } else if (this.activeTab === 'records') {
        this.recordsTab()
      } else {
        this.tonightTab()
      }
    }.width('100%').padding({ left: 4, right: 4 })
  }
}
