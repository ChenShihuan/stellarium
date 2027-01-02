import { I18n } from '../../capability/I18n'
import { Theme } from '@kit.ArkUI'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_RADIUS_CONTROL } from '../../common/ui/UiTokens'
import { ToolsStore } from '../../state/ToolsStore'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import { SessionContinuitySection } from '../tools/SessionContinuitySection'

// 「工具与自动化」的子面板“星空接力”：截图、配置备份与会话接续。
// 诊断日志不在这里，仍由帮助页底部和关于页底部进入。
@Component
export struct SkyRelayPanel {
  @ObjectLink store: ToolsStore
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @Prop configImportText: string = ''
  @Prop sessionImportText: string = ''
  @State private c: ThemeSlots = DEFAULT_SLOTS

  onScreenshot: () => void = () => {}
  onExportConfig: () => void = () => {}
  onShareConfig: () => void = () => {}
  onImportConfig: () => void = () => {}
  onConfigImportText: (value: string) => void = () => {}
  onSessionExport: () => void = () => {}
  onSessionShare: () => void = () => {}
  onSessionApply: () => void = () => {}
  onSessionImportText: (value: string) => void = () => {}

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  private isZh(): boolean { return I18n.getLanguage().startsWith('zh') }

  build() {
    Column({ space: 10 }) {
      Text(this.isZh()
        ? '用屏幕截图、配置备份和会话接续，把这一刻的星空带去下一台设备。'
        : 'Carry this moment of the sky to your next device with a screenshot, a configuration backup or a session handoff.')
        .fontSize(panelFontSize(11, this.readableUi))
        .lineHeight(16)
        .fontColor(this.c.sub)
        .width('100%')
        .padding({ left: 2, right: 2 })

      Row({ space: 8 }) {
        Text(I18n.t('tools_screenshot')).fontSize(panelFontSize(13, this.readableUi)).fontColor(this.c.text).layoutWeight(1)
        Button(this.store.screenshotSaving ? I18n.t('screenshot_preparing') : I18n.t('i0251')).fontSize(11).fontColor(this.c.text).backgroundColor(this.c.bg)
          .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 })
          .enabled(!this.store.screenshotSaving)
          .onClick(() => { this.onScreenshot() })
      }.width('100%').padding({ left: 10, right: 10, top: 8, bottom: 8 }).backgroundColor(this.c.bg).borderRadius(UI_RADIUS_CONTROL)

      Column({ space: 6 }) {
        Row({ space: 8 }) {
          Text(I18n.t('tools_config_backup')).fontSize(panelFontSize(13, this.readableUi)).fontColor(this.c.text).layoutWeight(1)
          Button(I18n.t('btn_export_view')).fontSize(11).fontColor(this.c.text).backgroundColor(this.c.bg)
            .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 }).onClick(() => { this.onExportConfig() })
          Button(I18n.t('config_share')).fontSize(11).fontColor(this.c.text).backgroundColor(this.c.bg)
            .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 }).onClick(() => { this.onShareConfig() })
          Button(I18n.t('btn_import_config')).fontSize(11).fontColor(this.c.text).backgroundColor(this.c.bg)
            .borderRadius(UI_RADIUS_CONTROL).height(30).padding({ left: 10, right: 10 }).onClick(() => { this.onImportConfig() })
        }.width('100%')
        if (this.store.configExportVisible) {
          Scroll() {
            Text(this.store.configExportText.length > 0 ? this.store.configExportText : '（配置为空）').fontSize(10).fontColor(this.c.sub).width('100%').fontFamily('monospace')
          }.width('100%').height(120).backgroundColor(this.c.input).borderRadius(UI_RADIUS_CONTROL).padding(8)
        }
        TextArea({ placeholder: I18n.t('c_config_import_hint'), text: this.configImportText })
          .fontSize(10).fontColor(this.c.text).placeholderFont({ size: 10 }).placeholderColor(this.c.sub)
          .backgroundColor(this.c.input).borderRadius(UI_RADIUS_CONTROL).width('100%').height(76)
          .onChange((value: string) => { this.onConfigImportText(value) })
        Text(this.store.configImportMsg.length > 0 ? this.store.configImportMsg : ' ').fontSize(10).fontColor(this.c.warning).width('100%').height(16)
      }.width('100%').padding(10).backgroundColor(this.c.bg).borderRadius(UI_RADIUS_CONTROL)

      SessionContinuitySection({
        store: this.store,
        sessionImportText: this.sessionImportText,
        onSessionExport: () => { this.onSessionExport() },
        onSessionShare: () => { this.onSessionShare() },
        onSessionApply: () => { this.onSessionApply() },
        onSessionImportText: (value: string) => { this.onSessionImportText(value) }
      })
    }
      .width('100%')
      .id('sky-relay-panel')
  }
}
