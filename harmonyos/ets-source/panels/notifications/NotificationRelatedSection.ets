import { I18n } from '../../capability/I18n'
import { Theme } from '@kit.ArkUI'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_RADIUS_CARD, UI_RADIUS_CONTROL } from '../../common/ui/UiTokens'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import { WIDGETS_FEATURE_ENABLED } from '../../common/config/OhosFeatureFlags'

// 通知页底部的关联入口：桌面小组件工作台与过境提醒卫星名单。
@Component
export struct NotificationRelatedSection {
  @StorageProp('i18nLang') language: string = I18n.getLanguage()
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @Prop satellitePassCustomCount: number = 0
  @State private c: ThemeSlots = DEFAULT_SLOTS

  onOpenWidgetStudio: () => void = () => {}
  onOpenSatellitePassWatchlist: () => void = () => {}

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }
  private isZh(): boolean { return this.language.toLowerCase().startsWith('zh') }
  private tr(zh: string, en: string): string { return this.isZh() ? zh : en }

  @Builder
  action(label: string, callback: () => void) {
    Button(label, { type: ButtonType.Normal })
      .fontSize(panelFontSize(12, this.readableUi))
      .fontColor(this.c.text)
      .backgroundColor(this.c.input)
      .borderRadius(UI_RADIUS_CONTROL)
      .constraintSize({ minHeight: 34 })
      .padding({ left: 11, right: 11 })
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => { callback() })
  }

  build() {
    Column({ space: 8 }) {
      if (WIDGETS_FEATURE_ENABLED) {
        Row({ space: 8 }) {
          Column({ space: 2 }) {
            Text(this.tr('桌面小组件工作台', 'Desktop Widget Studio'))
              .fontSize(panelFontSize(13, this.readableUi))
              .fontWeight(FontWeight.Medium)
              .fontColor(this.c.text)
            Text(this.tr('逐张精细调整 8 款桌面卡片样式、地理区域与提醒同步', 'Fine-tune all 8 desktop widgets, regions & synced reminders'))
              .fontSize(panelFontSize(10, this.readableUi))
              .fontColor(this.c.sub)
          }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          this.action(this.tr('打开 ↗', 'Open ↗'), () => { this.onOpenWidgetStudio() })
        }
          .width('100%')
          .padding({ left: 12, right: 10, top: 9, bottom: 9 })
          .backgroundColor(this.c.soft)
          .border({ width: 1, color: this.c.border })
          .borderRadius(UI_RADIUS_CARD)
          .alignItems(VerticalAlign.Center)
      }

      Column({ space: 2 }) {
        Row({ space: 8 }) {
          Column({ space: 2 }) {
            Text(this.tr('过境提醒卫星名单', 'Pass Watchlist'))
              .fontSize(panelFontSize(13, this.readableUi))
              .fontWeight(FontWeight.Medium)
              .fontColor(this.c.text)
            Text(this.tr(
              `默认 ISS / 天宫 / 哈勃 · 已自定义 ${this.satellitePassCustomCount}/6 颗`,
              `ISS / Tiangong / Hubble · ${this.satellitePassCustomCount}/6 custom`))
              .fontSize(panelFontSize(10, this.readableUi))
              .fontColor(this.c.sub)
          }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          Text(this.tr('去设置 ›', 'Manage ›'))
            .fontSize(panelFontSize(11, this.readableUi))
            .fontColor(this.c.accent)
        }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        Text(this.tr(
          '仅 48 小时内可见过境且提醒时刻不在静默时段时才会生成提醒；详细名单在卫星面板设置。',
          'Reminders are created only for visible passes within 48h outside quiet hours; edit the list in the Satellites panel.'))
          .fontSize(panelFontSize(10, this.readableUi))
          .fontColor(this.c.sub)
          .width('100%')
      }
        .width('100%')
        .padding({ left: 12, right: 10, top: 8, bottom: 8 })
        .backgroundColor(this.c.soft)
        .border({ width: 1, color: this.c.border })
        .borderRadius(UI_RADIUS_CARD)
        .id('settingsOpenSatPassWatchlist')
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => { this.onOpenSatellitePassWatchlist() })
    }.width('100%')
  }
}
