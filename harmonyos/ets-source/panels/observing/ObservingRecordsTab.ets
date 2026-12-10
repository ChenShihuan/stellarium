import { Theme } from '@kit.ArkUI'
import { I18n } from '../../pages/I18n'
import { panelFontSize } from '../../common/ui/UiTypography'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import { ObservationLogStore } from '../../state/ObservationLogStore'
import { ObservationLogEntry, ObservationLogList } from '../../common/types/StellariumTypes'
import {
  observationPlanDisplayName,
  observationPlanJdText,
  observationPlanLocationName
} from '../../common/derive/observingPlan'
import { UI_RADIUS_CONTROL } from '../../common/ui/UiTokens'
import {
  MODAL_BUTTON_HEIGHT, MODAL_CARD_PADDING, MODAL_HEIGHT_FORM, MODAL_MAX_WIDTH, MODAL_WIDTH_COMPACT,
  MODAL_WIDTH_FORM, ModalCardModifier, ModalDialogHeader, ModalScrim,
  modalButtonBackground, modalButtonTextColor
} from '../../common/ui/ModalDialog'

// 观测记录页：多列表切换/管理、按时间倒序的记录卡片、记录当前目标、
// 编辑备注/星等、删除条目，以及 .sol/.ol 导入导出入口。
// 条目由 C++ 插件持久化；本组件只消费 ObservationLogStore 快照。
@Component
export struct ObservingRecordsTab {
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @ObjectLink logStore: ObservationLogStore
  @State private c: ThemeSlots = DEFAULT_SLOTS
  @State private selectedListId: string = ''
  @State private listMenuOpen: boolean = false
  @State private exportMenuOpen: boolean = false
  @State private importMenuOpen: boolean = false
  @State private shareOpen: boolean = false
  @State private shareEmbedFull: boolean = true
  @State private listDialogOpen: boolean = false
  @State private listDialogMode: string = 'create'
  @State private listNameDraft: string = ''
  @State private listDescriptionDraft: string = ''
  @State private listError: string = ''
  @State private entryMenuId: string = ''
  @State private editEntryId: string = ''
  @State private editMagnitude: string = ''
  @State private editNotes: string = ''
  @State private editError: string = ''
  @State private recordOpen: boolean = false
  @State private recordMagnitude: string = ''
  @State private recordNotes: string = ''
  @State private recordError: string = ''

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

  aboutToAppear(): void {
    const id = this.currentListId()
    if (id.length > 0) this.selectedListId = id
    // 空 id 让 C++ 返回默认列表；applyEntries 会把列表摘要一并补进 store。
    this.onLoadEntries(id)
  }

  private currentListId(): string {
    if (this.selectedListId.length > 0 && this.logStore.listById(this.selectedListId) !== null) {
      return this.selectedListId
    }
    if (this.logStore.defaultListId.length > 0) return this.logStore.defaultListId
    return this.logStore.lists.length > 0 ? this.logStore.lists[0].id : ''
  }

  private currentList(): ObservationLogList | null {
    return this.logStore.listById(this.currentListId())
  }

  private entryName(entry: ObservationLogEntry): string {
    return observationPlanDisplayName(entry.nameI18n, entry.name, entry.designation)
  }

  private entryMeta(entry: ObservationLogEntry): string {
    const parts: string[] = []
    const type = entry.objtype.length > 0 ? entry.objtype : entry.type
    if (type.length > 0) parts.push(type)
    if (entry.magnitude.length > 0) parts.push(entry.magnitude + ' ' + I18n.t('obs_plan_magnitude_unit'))
    if (entry.constellation.length > 0) parts.push(entry.constellation)
    return parts.join(' · ')
  }

  private entryLocation(entry: ObservationLogEntry): string {
    if (entry.locationName.length > 0) return entry.locationName
    return observationPlanLocationName(entry.location)
  }

  private selectList(id: string): void {
    this.selectedListId = id
    this.listMenuOpen = false
    this.exportMenuOpen = false
    this.importMenuOpen = false
    this.onLoadEntries(id)
  }

  private openListDialog(mode: string): void {
    const list = this.currentList()
    this.listDialogMode = mode
    this.listNameDraft = mode === 'rename' && list !== null ? list.name : ''
    this.listDescriptionDraft = mode === 'rename' && list !== null ? list.description : ''
    this.listError = ''
    this.listMenuOpen = false
    this.listDialogOpen = true
  }

  private submitListDialog(): void {
    const name = this.listNameDraft.trim()
    if (name.length === 0) {
      this.listError = I18n.t('obs_plan_name_required')
      return
    }
    const list = this.currentList()
    const ok = this.listDialogMode === 'rename' && list !== null
      ? this.onRenameList(list.id, name, this.listDescriptionDraft.trim())
      : this.onCreateList(name, this.listDescriptionDraft.trim())
    if (!ok) {
      this.listError = I18n.t('obs_plan_name_required')
      return
    }
    this.listDialogOpen = false
  }

  private confirmDeleteList(): void {
    const list = this.currentList()
    if (list === null) return
    this.listMenuOpen = false
    AlertDialog.show({
      title: I18n.t('obs_records_delete_list'),
      message: I18n.format('obs_records_list_delete_confirm', [list.name]),
      primaryButton: { value: I18n.t('cancel'), action: () => {} },
      secondaryButton: {
        value: I18n.t('obs_records_delete_list'),
        fontColor: this.c.errorText,
        action: () => { this.onDeleteList(list.id) }
      }
    })
  }

  private openRecord(): void {
    this.recordMagnitude = ''
    this.recordNotes = ''
    this.recordError = ''
    this.recordOpen = true
  }

  private submitRecord(): void {
    const listId = this.currentListId()
    if (listId.length === 0) {
      this.recordError = I18n.t('obs_record_no_list')
      return
    }
    if (!this.onRecordCurrent(listId, this.recordMagnitude.trim(), this.recordNotes.trim())) {
      this.recordError = I18n.t('obs_record_save_failed')
      return
    }
    this.recordOpen = false
  }

  private openEntryEdit(entry: ObservationLogEntry): void {
    this.entryMenuId = ''
    this.editEntryId = entry.entryId
    this.editMagnitude = entry.magnitude
    this.editNotes = entry.notes
    this.editError = ''
  }

  private submitEntryEdit(): void {
    if (this.editEntryId.length === 0) return
    if (!this.onUpdateEntry(this.currentListId(), this.editEntryId,
      this.editNotes.trim(), this.editMagnitude.trim())) {
      this.editError = I18n.t('obs_record_save_failed')
      return
    }
    this.editEntryId = ''
  }

  private confirmDeleteEntry(entry: ObservationLogEntry): void {
    this.entryMenuId = ''
    AlertDialog.show({
      title: I18n.t('obs_records_delete_confirm'),
      message: this.entryName(entry),
      primaryButton: { value: I18n.t('cancel'), action: () => {} },
      secondaryButton: {
        value: I18n.t('observing_remove'),
        fontColor: this.c.errorText,
        action: () => { this.onDeleteEntry(this.currentListId(), entry.entryId) }
      }
    })
  }

  @Builder
  private listHeader() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(this.logStore.lists, (list: ObservationLogList) => {
              Text(list.name + ' (' + list.entryCount.toString() + ')')
                .fontSize(panelFontSize(12, this.readableUi))
                .fontColor(list.id === this.currentListId() ? this.c.onAccent : this.c.sub)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .backgroundColor(list.id === this.currentListId() ? this.c.accent : this.c.bg)
                .borderRadius(UI_RADIUS_CONTROL)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                .id('obs-records-list-' + list.id)
                .onClick(() => { this.selectList(list.id) })
            }, (list: ObservationLogList) => list.id)
          }.padding({ left: 4, right: 4 })
        }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).layoutWeight(1)
        Button('+')
          .fontSize(16).fontColor(this.c.onAccent).backgroundColor(this.c.accent)
          .borderRadius(UI_RADIUS_CONTROL).height(32).width(34)
          .id('obs-records-list-new')
          .onClick(() => { this.openListDialog('create') })
        Button('···')
          .fontSize(14).fontColor(this.c.sub).backgroundColor(this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL).height(32).width(34)
          .id('obs-records-list-menu')
          .onClick(() => { this.listMenuOpen = !this.listMenuOpen })
      }.width('100%')
      if (this.listMenuOpen) {
        Row({ space: 6 }) {
          Text(I18n.t('obs_records_rename_list'))
            .fontSize(12).fontColor(this.c.text).backgroundColor(this.c.softStrong)
            .borderRadius(UI_RADIUS_CONTROL).height(32).padding({ left: 12, right: 12 })
            .id('obs-records-list-rename')
            .onClick(() => { this.openListDialog('rename') })
          if (this.logStore.lists.length > 1) {
            Text(I18n.t('obs_records_delete_list'))
              .fontSize(12).fontColor(this.c.errorText).backgroundColor(this.c.softStrong)
              .borderRadius(UI_RADIUS_CONTROL).height(32).padding({ left: 12, right: 12 })
              .id('obs-records-list-delete')
              .onClick(() => { this.confirmDeleteList() })
          }
          Text('').layoutWeight(1)
        }.width('100%').padding({ left: 4, right: 4 })
      }
      Row({ space: 6 }) {
        Button(I18n.t('obs_records_record_current'))
          .fontSize(11).fontColor(this.c.onAccent).backgroundColor(this.c.accent)
          .borderRadius(UI_RADIUS_CONTROL).height(32).padding({ left: 12, right: 12 })
          .id('obs-records-record-current')
          .onClick(() => { this.openRecord() })
        Text('').layoutWeight(1)
        Button(I18n.t('obs_records_import'))
          .fontSize(11).fontColor(this.c.accent).backgroundColor(this.c.softStrong)
          .borderRadius(UI_RADIUS_CONTROL).height(32).padding({ left: 10, right: 10 })
          .id('obs-records-import')
          .onClick(() => {
            this.exportMenuOpen = false
            this.importMenuOpen = !this.importMenuOpen
          })
        Button(I18n.t('obs_records_export'))
          .fontSize(11).fontColor(this.c.accent).backgroundColor(this.c.softStrong)
          .borderRadius(UI_RADIUS_CONTROL).height(32).padding({ left: 10, right: 10 })
          .id('obs-records-export')
          .onClick(() => {
            this.importMenuOpen = false
            this.exportMenuOpen = !this.exportMenuOpen
          })
      }.width('100%').padding({ left: 4, right: 4 })
      if (this.importMenuOpen) {
        Column({ space: 2 }) {
          Row() {
            Text(I18n.t('obs_records_import_file')).fontSize(13).fontColor(this.c.text).layoutWeight(1)
          }.width('100%').height(40).padding({ left: 10, right: 10 })
            .backgroundColor(this.c.bg).borderRadius(UI_RADIUS_CONTROL)
            .id('obs-records-import-file')
            .onClick(() => {
              this.importMenuOpen = false
              this.onImportFile()
            })
          Row() {
            Text(I18n.t('obs_records_import_image')).fontSize(13).fontColor(this.c.text).layoutWeight(1)
          }.width('100%').height(40).padding({ left: 10, right: 10 })
            .backgroundColor(this.c.bg).borderRadius(UI_RADIUS_CONTROL)
            .id('obs-records-import-image')
            .onClick(() => {
              this.importMenuOpen = false
              this.onImportImage()
            })
        }.width('100%').padding({ left: 4, right: 4 })
      }
      if (this.exportMenuOpen) {
        Column({ space: 2 }) {
          Row() {
            Text(I18n.t('obs_records_export_sol')).fontSize(13).fontColor(this.c.text).layoutWeight(1)
          }.width('100%').height(40).padding({ left: 10, right: 10 })
            .backgroundColor(this.c.bg).borderRadius(UI_RADIUS_CONTROL)
            .id('obs-records-export-sol')
            .onClick(() => {
              this.exportMenuOpen = false
              this.onExportCurrent(this.currentListId())
            })
          Row() {
            Text(I18n.t('obs_records_export_ol')).fontSize(13).fontColor(this.c.text).layoutWeight(1)
          }.width('100%').height(40).padding({ left: 10, right: 10 })
            .backgroundColor(this.c.bg).borderRadius(UI_RADIUS_CONTROL)
            .id('obs-records-export-ol')
            .onClick(() => {
              this.exportMenuOpen = false
              this.onExportAll()
            })
          Row() {
            Text(I18n.t('obs_records_share')).fontSize(13).fontColor(this.c.text).layoutWeight(1)
          }.width('100%').height(40).padding({ left: 10, right: 10 })
            .backgroundColor(this.c.bg).borderRadius(UI_RADIUS_CONTROL)
            .id('obs-records-share')
            .onClick(() => {
              this.exportMenuOpen = false
              this.shareOpen = true
            })
        }.width('100%').padding({ left: 4, right: 4 })
      }
    }.width('100%')
  }

  @Builder
  private entryCard(entry: ObservationLogEntry, index: number) {
    Column({ space: 4 }) {
      Row({ space: 6 }) {
        Text(this.entryName(entry))
          .fontSize(panelFontSize(14, this.readableUi)).fontColor(this.c.text)
          .fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        Text('···')
          .fontSize(14).fontColor(this.c.sub).width(28).height(28).textAlign(TextAlign.Center)
          .id('obs-records-row-menu-' + index.toString())
          .onClick(() => { this.entryMenuId = this.entryMenuId === entry.entryId ? '' : entry.entryId })
      }.width('100%')
      Text(this.entryMeta(entry))
        .fontSize(panelFontSize(11, this.readableUi)).fontColor(this.c.sub)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      Text((entry.localTime.length > 0 ? entry.localTime : observationPlanJdText(entry.jd)) +
        (entry.localTime.length > 0 && entry.timeZone.length > 0 ? ' · ' + entry.timeZone : '') +
        (entry.timeMode === 'simulated' ? ' · ' + I18n.t('obs_time_simulated_short') : ''))
        .fontSize(10).fontColor(this.c.sub).maxLines(1)
      if (this.entryLocation(entry).length > 0) {
        Text(this.entryLocation(entry)).fontSize(10).fontColor(this.c.sub).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      if (entry.notes.length > 0) {
        Text(entry.notes).fontSize(10).fontColor(this.c.sub).maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      if (this.entryMenuId === entry.entryId) {
        Row({ space: 6 }) {
          Text(I18n.t('obs_records_edit_title'))
            .fontSize(11).fontColor(this.c.text).backgroundColor(this.c.softStrong)
            .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 })
            .id('obs-records-rowmenu-edit-' + index.toString())
            .onClick(() => { this.openEntryEdit(entry) })
          Text(I18n.t('observing_remove'))
            .fontSize(11).fontColor(this.c.errorText).backgroundColor(this.c.softStrong)
            .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 })
            .id('obs-records-rowmenu-delete-' + index.toString())
            .onClick(() => { this.confirmDeleteEntry(entry) })
          Text('').layoutWeight(1)
        }.width('100%')
      }
    }.width('100%').padding(10)
    .backgroundColor(this.c.bg)
    .border({ width: 1, color: this.c.border })
    .borderRadius(UI_RADIUS_CONTROL)
    .id('obs-records-entry-' + index.toString())
  }

  @Builder
  private listDialog() {
    Column({ space: 10 }) {
      ModalDialogHeader({
        title: this.listDialogMode === 'rename' ? I18n.t('obs_records_rename_list') : I18n.t('obs_records_new_list'),
        onClose: () => { this.listDialogOpen = false }
      })
      TextInput({ text: this.listNameDraft, placeholder: I18n.t('obs_records_list_name') })
        .width('100%').height(40).fontSize(13).fontColor(this.c.text)
        .backgroundColor(this.c.softStrong).borderRadius(UI_RADIUS_CONTROL).maxLength(48)
        .onChange((value: string) => { this.listNameDraft = value })
        .id('obs-records-list-name-input')
      TextArea({ text: this.listDescriptionDraft, placeholder: I18n.t('obs_records_list_desc') })
        .width('100%').height(76).fontSize(13).fontColor(this.c.text)
        .backgroundColor(this.c.softStrong).borderRadius(UI_RADIUS_CONTROL).maxLength(200)
        .onChange((value: string) => { this.listDescriptionDraft = value })
        .id('obs-records-list-desc-input')
      if (this.listError.length > 0) {
        Text(this.listError).fontSize(11).fontColor(this.c.errorText).width('100%')
      }
      Row({ space: 10 }) {
        Button(I18n.t('cancel'))
          .fontSize(13).fontColor(modalButtonTextColor(this.c, 'secondary'))
          .backgroundColor(modalButtonBackground(this.c, 'secondary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-list-cancel')
          .onClick(() => { this.listDialogOpen = false })
        Button(I18n.t('obs_plan_save'))
          .fontSize(13).fontColor(modalButtonTextColor(this.c, 'primary'))
          .backgroundColor(modalButtonBackground(this.c, 'primary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-list-save')
          .onClick(() => { this.submitListDialog() })
      }.width('100%')
    }
    .attributeModifier(new ModalCardModifier(this.c.isNight, MODAL_WIDTH_COMPACT, MODAL_CARD_PADDING,
      MODAL_MAX_WIDTH, '', this.c.border))
    .onClick(() => {})
  }

  @Builder
  private recordDialog() {
    Column({ space: 10 }) {
      ModalDialogHeader({
        title: I18n.t('obs_records_record_current'),
        subtitle: this.currentList() !== null ? this.currentList()!.name : '',
        onClose: () => { this.recordOpen = false }
      })
      Text(I18n.t('obs_record_auto_hint')).fontSize(11).fontColor(this.c.sub).width('100%')
      TextInput({ text: this.recordMagnitude, placeholder: I18n.t('obs_record_magnitude') })
        .width('100%').height(40).fontSize(13).fontColor(this.c.text)
        .backgroundColor(this.c.softStrong).borderRadius(UI_RADIUS_CONTROL).maxLength(8)
        .onChange((value: string) => { this.recordMagnitude = value })
        .id('obs-records-record-magnitude')
      TextArea({ text: this.recordNotes, placeholder: I18n.t('obs_record_notes') })
        .width('100%').height(88).fontSize(13).fontColor(this.c.text)
        .backgroundColor(this.c.softStrong).borderRadius(UI_RADIUS_CONTROL).maxLength(500)
        .onChange((value: string) => { this.recordNotes = value })
        .id('obs-records-record-notes')
      if (this.recordError.length > 0) {
        Text(this.recordError).fontSize(11).fontColor(this.c.errorText).width('100%')
      }
      Row({ space: 10 }) {
        Button(I18n.t('cancel'))
          .fontSize(13).fontColor(modalButtonTextColor(this.c, 'secondary'))
          .backgroundColor(modalButtonBackground(this.c, 'secondary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-record-cancel')
          .onClick(() => { this.recordOpen = false })
        Button(I18n.t('obs_plan_save'))
          .fontSize(13).fontColor(modalButtonTextColor(this.c, 'primary'))
          .backgroundColor(modalButtonBackground(this.c, 'primary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-record-save')
          .onClick(() => { this.submitRecord() })
      }.width('100%')
    }
    .attributeModifier(new ModalCardModifier(this.c.isNight, MODAL_WIDTH_FORM, MODAL_CARD_PADDING,
      MODAL_MAX_WIDTH, MODAL_HEIGHT_FORM, this.c.border))
    .onClick(() => {})
  }

  @Builder
  private entryEditDialog() {
    Column({ space: 10 }) {
      ModalDialogHeader({
        title: I18n.t('obs_records_edit_title'),
        onClose: () => { this.editEntryId = '' }
      })
      TextInput({ text: this.editMagnitude, placeholder: I18n.t('obs_record_magnitude') })
        .width('100%').height(40).fontSize(13).fontColor(this.c.text)
        .backgroundColor(this.c.softStrong).borderRadius(UI_RADIUS_CONTROL).maxLength(8)
        .onChange((value: string) => { this.editMagnitude = value })
        .id('obs-records-edit-magnitude')
      TextArea({ text: this.editNotes, placeholder: I18n.t('obs_record_notes') })
        .width('100%').height(96).fontSize(13).fontColor(this.c.text)
        .backgroundColor(this.c.softStrong).borderRadius(UI_RADIUS_CONTROL).maxLength(500)
        .onChange((value: string) => { this.editNotes = value })
        .id('obs-records-edit-notes')
      if (this.editError.length > 0) {
        Text(this.editError).fontSize(11).fontColor(this.c.errorText).width('100%')
      }
      Row({ space: 10 }) {
        Button(I18n.t('cancel'))
          .fontSize(13).fontColor(modalButtonTextColor(this.c, 'secondary'))
          .backgroundColor(modalButtonBackground(this.c, 'secondary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-edit-cancel')
          .onClick(() => { this.editEntryId = '' })
        Button(I18n.t('obs_plan_save'))
          .fontSize(13).fontColor(modalButtonTextColor(this.c, 'primary'))
          .backgroundColor(modalButtonBackground(this.c, 'primary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-edit-save')
          .onClick(() => { this.submitEntryEdit() })
      }.width('100%')
    }
    .attributeModifier(new ModalCardModifier(this.c.isNight, MODAL_WIDTH_FORM, MODAL_CARD_PADDING,
      MODAL_MAX_WIDTH, MODAL_HEIGHT_FORM, this.c.border))
    .onClick(() => {})
  }

  @Builder
  private shareDialog() {
    Column({ space: 10 }) {
      ModalDialogHeader({
        title: I18n.t('obs_records_share_title'),
        subtitle: this.currentList() !== null ? this.currentList()!.name : '',
        onClose: () => { this.shareOpen = false }
      })
      Row({ space: 10 }) {
        Column({ space: 3 }) {
          Text(I18n.t('obs_records_share_embed')).fontSize(13).fontColor(this.c.text).width('100%')
          Text(I18n.t('obs_records_share_embed_hint')).fontSize(10).fontColor(this.c.sub).width('100%')
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: this.shareEmbedFull })
          .id('obs-records-share-embed')
          .onChange((isOn: boolean) => { this.shareEmbedFull = isOn })
      }.width('100%')
      Text(I18n.t('obs_records_share_privacy'))
        .fontSize(10).fontColor(this.c.sub).width('100%')
      Row({ space: 8 }) {
        Button(I18n.t('cancel'))
          .fontSize(12).fontColor(modalButtonTextColor(this.c, 'secondary'))
          .backgroundColor(modalButtonBackground(this.c, 'secondary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-share-cancel')
          .onClick(() => { this.shareOpen = false })
        Button(I18n.t('obs_records_share_save'))
          .fontSize(12).fontColor(modalButtonTextColor(this.c, 'secondary'))
          .backgroundColor(modalButtonBackground(this.c, 'secondary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-share-save')
          .onClick(() => {
            const listId = this.currentListId()
            this.shareOpen = false
            this.onShare(listId, this.shareEmbedFull, true)
          })
        Button(I18n.t('obs_records_share'))
          .fontSize(12).fontColor(modalButtonTextColor(this.c, 'primary'))
          .backgroundColor(modalButtonBackground(this.c, 'primary'))
          .borderRadius(UI_RADIUS_CONTROL).height(MODAL_BUTTON_HEIGHT).layoutWeight(1)
          .id('obs-records-share-confirm')
          .onClick(() => {
            const listId = this.currentListId()
            this.shareOpen = false
            this.onShare(listId, this.shareEmbedFull, false)
          })
      }.width('100%')
    }
    .attributeModifier(new ModalCardModifier(this.c.isNight, MODAL_WIDTH_FORM, MODAL_CARD_PADDING,
      MODAL_MAX_WIDTH, MODAL_HEIGHT_FORM, this.c.border))
    .onClick(() => {})
  }

  @Builder
  private editorCover() {
    Stack({ alignContent: Alignment.Center }) {
      ModalScrim({
        onDismiss: () => {
          this.listDialogOpen = false
          this.recordOpen = false
          this.editEntryId = ''
          this.shareOpen = false
        }
      })
      if (this.listDialogOpen) this.listDialog()
      else if (this.recordOpen) this.recordDialog()
      else if (this.shareOpen) this.shareDialog()
      else if (this.editEntryId.length > 0) this.entryEditDialog()
    }.width('100%').height('100%')
  }

  build() {
    Column({ space: 8 }) {
      this.listHeader()
      if (this.logStore.error.length > 0) {
        Text(this.logStore.error).fontSize(11).fontColor(this.c.errorText).width('100%').padding({ left: 6, right: 6 })
      } else if (this.logStore.newestFirst().length === 0) {
        Column({ space: 8 }) {
          Text(I18n.t('obs_records_empty')).fontSize(panelFontSize(13, this.readableUi))
            .fontColor(this.c.sub).width('100%').textAlign(TextAlign.Center)
          Button(I18n.t('obs_records_record_current'))
            .fontSize(11).fontColor(this.c.text).backgroundColor(this.c.softStrong)
            .borderRadius(UI_RADIUS_CONTROL).height(32).padding({ left: 12, right: 12 })
            .id('obs-records-empty-record')
            .onClick(() => { this.openRecord() })
        }.width('100%').padding({ top: 20, bottom: 20 })
      } else {
        ForEach(this.logStore.newestFirst(), (entry: ObservationLogEntry, index: number) => {
          this.entryCard(entry, index)
        }, (entry: ObservationLogEntry, index: number) => entry.entryId + '/' + index.toString())
      }
    }.width('100%').padding({ left: 4, right: 4 })
    .bindContentCover(this.listDialogOpen || this.recordOpen || this.shareOpen ||
      this.editEntryId.length > 0, this.editorCover, {
      onDisappear: () => {
        this.listDialogOpen = false
        this.recordOpen = false
        this.shareOpen = false
        this.editEntryId = ''
      }
    })
  }
}
