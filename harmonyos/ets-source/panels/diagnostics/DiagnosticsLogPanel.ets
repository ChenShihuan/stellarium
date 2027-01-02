import { I18n } from '../../capability/I18n'
import { Theme } from '@kit.ArkUI'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_RADIUS_CARD, UI_RADIUS_CONTROL } from '../../common/ui/UiTokens'
import { ToolsStore } from '../../state/ToolsStore'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'

// 诊断日志查看器。只从帮助页底部与关于页底部打开，始终读取最近日志，不再出现在通用工具入口。
@Component
export struct DiagnosticsLogPanel {
  @ObjectLink store: ToolsStore
  @StorageProp('i18nLang') language: string = I18n.getLanguage()
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @State private c: ThemeSlots = DEFAULT_SLOTS

  onLoadLog: () => void = () => {}
  onCopyLog: (text: string) => void = () => {}

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  aboutToAppear(): void {
    this.onLoadLog()
  }

  private isZh(): boolean { return this.language.toLowerCase().startsWith('zh') }
  private tr(zh: string, en: string): string { return this.isZh() ? zh : en }

  build() {
    Column({ space: 10 }) {
      Text(this.tr('最近运行日志用于排查启动、桥接、权限和提醒问题。这里只显示本机日志，不会上传。',
        'Recent runtime logs help diagnose startup, bridge, permission and reminder issues. Logs stay on this device and are never uploaded.'))
        .fontSize(panelFontSize(11, this.readableUi))
        .lineHeight(16)
        .fontColor(this.c.sub)
        .width('100%')
        .padding({ left: 2, right: 2 })

      Row({ space: 8 }) {
        Button(this.tr('刷新日志', 'Refresh log'), { type: ButtonType.Normal })
          .fontSize(panelFontSize(12, this.readableUi))
          .fontColor(this.c.text)
          .backgroundColor(this.c.input)
          .borderRadius(UI_RADIUS_CONTROL)
          .height(34)
          .padding({ left: 12, right: 12 })
          .onClick(() => { this.onLoadLog() })
        Button(this.tr('复制日志', 'Copy log'), { type: ButtonType.Normal })
          .fontSize(panelFontSize(12, this.readableUi))
          .fontColor(this.store.logText.length > 0 ? this.c.text : this.c.sub)
          .backgroundColor(this.c.input)
          .borderRadius(UI_RADIUS_CONTROL)
          .height(34)
          .padding({ left: 12, right: 12 })
          .enabled(this.store.logText.length > 0)
          .onClick(() => { this.onCopyLog(this.store.logText) })
        Blank()
        if (this.store.aboutLogFile.length > 0) {
          Text(this.tr('日志文件', 'Log file'))
            .fontSize(panelFontSize(10, this.readableUi))
            .fontColor(this.c.sub)
        }
      }.width('100%').alignItems(VerticalAlign.Center)

      Column({ space: 6 }) {
        if (!this.store.logVisible) {
          Text(this.tr('正在读取最近日志…', 'Loading the latest log…'))
            .fontSize(panelFontSize(12, this.readableUi))
            .fontColor(this.c.sub)
            .width('100%')
            .padding(10)
        } else {
          Scroll() {
            Text(this.store.logText.length > 0 ? this.store.logText : this.tr('（日志为空）', '(log is empty)'))
              .fontSize(10)
              .fontColor(this.c.sub)
              .width('100%')
              .fontFamily('monospace')
              .copyOption(CopyOptions.LocalDevice)
          }
            .width('100%')
            .height(380)
            .backgroundColor(this.c.input)
            .borderRadius(UI_RADIUS_CONTROL)
            .padding(10)
            .scrollBar(BarState.Auto)
            .scrollBarWidth(4)
            .scrollBarColor(this.c.scrollbar)
        }
        if (this.store.aboutLogFile.length > 0) {
          Text(this.store.aboutLogFile)
            .fontSize(panelFontSize(10, this.readableUi))
            .fontColor(this.c.sub)
            .width('100%')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .copyOption(CopyOptions.LocalDevice)
        }
      }
        .width('100%')
        .padding(10)
        .backgroundColor(this.c.bg)
        .border({ width: 1, color: this.c.dividerSoft })
        .borderRadius(UI_RADIUS_CARD)
    }
      .width('100%')
      .id('diagnostics-log-panel')
  }
}
