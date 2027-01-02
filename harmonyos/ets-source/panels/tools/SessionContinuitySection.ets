import { I18n } from '../../capability/I18n'
import { Theme } from '@kit.ArkUI'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_RADIUS_CONTROL } from '../../common/ui/UiTokens'
import { ToolsStore } from '../../state/ToolsStore'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'

// 会话接续：导出、分享、导入并应用当前视图状态。文本与提示沿用 ToolsStore。
@Component
export struct SessionContinuitySection {
  @ObjectLink store: ToolsStore
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @Prop sessionImportText: string = ''
  @State private c: ThemeSlots = DEFAULT_SLOTS

  onSessionExport: () => void = () => {}
  onSessionShare: () => void = () => {}
  onSessionApply: () => void = () => {}
  onSessionImportText: (value: string) => void = () => {}

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  build() {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Text(I18n.t('tools_session')).fontSize(panelFontSize(13, this.readableUi)).fontColor(this.c.text).layoutWeight(1)
        Button(I18n.t('session_export')).fontSize(11).fontColor(this.c.text).backgroundColor(this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 }).onClick(() => { this.onSessionExport() })
        Button(I18n.t('session_share')).fontSize(11).fontColor(this.c.text).backgroundColor(this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 }).onClick(() => { this.onSessionShare() })
        Button(I18n.t('session_import')).fontSize(11).fontColor(this.c.text).backgroundColor(this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 }).onClick(() => { this.onSessionApply() })
      }.width('100%')
      Text(I18n.t('session_hint')).fontSize(10).fontColor(this.c.sub).width('100%')
      if (this.store.sessionExportText.length > 0) {
        Scroll() {
          Text(this.store.sessionExportText).fontSize(10).fontColor(this.c.sub).width('100%').fontFamily('monospace')
        }.width('100%').height(100).backgroundColor(this.c.input).borderRadius(UI_RADIUS_CONTROL).padding(8)
      }
      TextArea({ placeholder: I18n.t('session_import_hint'), text: this.sessionImportText })
        .fontSize(10).fontColor(this.c.text).placeholderColor(this.c.sub)
        .backgroundColor(this.c.input).borderRadius(UI_RADIUS_CONTROL).width('100%').height(72)
        .onChange((value: string) => { this.onSessionImportText(value) })
      if (this.store.sessionImportMsg.length > 0) {
        Text(this.store.sessionImportMsg).fontSize(10).fontColor(this.c.warning).width('100%')
      }
    }.width('100%').padding(10).backgroundColor(this.c.bg).borderRadius(UI_RADIUS_CONTROL)
  }
}
