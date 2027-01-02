import { common, Want } from '@kit.AbilityKit'
import { notificationManager } from '@kit.NotificationKit'
import { Theme } from '@kit.ArkUI'
import hilog from '@ohos.hilog'
import { I18n } from '../../capability/I18n'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_RADIUS_CARD, UI_RADIUS_CONTROL } from '../../common/ui/UiTokens'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import { AstronomyNotificationService } from '../../qability/AstronomyNotificationService'
import { hasCurrentPrivacyConsent } from '../../qability/PrivacyConsent'

// 通知页顶部的系统通知许可卡。开关状态以系统查询为准；按钮只在用户点击时拉起授权或系统通知设置。
@Component
export struct NotificationAccessCard {
  @StorageProp('i18nLang') language: string = I18n.getLanguage()
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @StorageProp('stellariumStartupForeground') @Watch('onForegroundChanged') appForeground: boolean = true
  @Prop @Watch('onExternalNotificationChanged') notificationEnabled: boolean = false
  @Prop busy: boolean = false
  @Prop statusText: string = ''
  @State private c: ThemeSlots = DEFAULT_SLOTS
  @State private granted: boolean = false
  @State private actionBusy: boolean = false

  onNotificationChanged: () => void = () => {}
  onFeedbackHint: (text: string) => void = () => {}

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  aboutToAppear(): void {
    this.granted = this.notificationEnabled
    void this.refreshGranted()
  }

  private isZh(): boolean { return this.language.toLowerCase().startsWith('zh') }
  private tr(zh: string, en: string): string { return this.isZh() ? zh : en }

  private onExternalNotificationChanged(): void {
    this.granted = this.notificationEnabled
  }

  private onForegroundChanged(): void {
    if (this.appForeground) void this.refreshGranted()
  }

  private async refreshGranted(): Promise<void> {
    try {
      this.granted = await AstronomyNotificationService.isEnabled()
    } catch (_) {
      this.granted = this.notificationEnabled
    }
  }

  private hostContext(): common.UIAbilityContext | undefined {
    try {
      return this.getUIContext().getHostContext() as common.UIAbilityContext
    } catch (_) {
      return undefined
    }
  }

  private fallbackToAppPermissions(context: common.UIAbilityContext): void {
    try {
      const bundleName = context.abilityInfo?.bundleName ?? 'com.joinother.skyinstrument'
      const want: Want = {
        bundleName: 'com.huawei.hmos.settings',
        abilityName: 'com.huawei.hmos.settings.MainAbility',
        uri: 'application_info_entry',
        parameters: { pushParams: bundleName }
      }
      context.startAbility(want).catch((): void => {
        this.onFeedbackHint(this.tr('未能打开系统设置，请前往：设置 → 应用和元服务 → 星象仪 → 通知',
          'Could not open Settings. Go to Settings → Apps → Sky Instrument → Notifications.'))
      })
    } catch (_) {
      this.onFeedbackHint(this.tr('未能打开系统设置，请前往：设置 → 应用和元服务 → 星象仪 → 通知',
        'Could not open Settings. Go to Settings → Apps → Sky Instrument → Notifications.'))
    }
  }

  private async manage(): Promise<void> {
    if (this.actionBusy || this.busy) return
    if (!hasCurrentPrivacyConsent()) {
      this.onFeedbackHint(this.tr('请先同意当前隐私协议。', 'Please accept the current privacy policy first.'))
      return
    }
    const context = this.hostContext()
    if (context === undefined) return
    this.actionBusy = true
    try {
      if (!this.granted) {
        await AstronomyNotificationService.requestAuthorization(context)
      } else if (typeof notificationManager.openNotificationSettings === 'function') {
        await notificationManager.openNotificationSettings(context)
      } else {
        this.fallbackToAppPermissions(context)
      }
    } catch (error) {
      hilog.warn(0x0000, 'StellariumArkUI', '[notification-access] system settings failed: %{public}s', String(error))
      this.fallbackToAppPermissions(context)
    } finally {
      this.actionBusy = false
      await this.refreshGranted()
      this.onNotificationChanged()
    }
  }

  build() {
    Row({ space: 10 }) {
      Column({ space: 3 }) {
        Row({ space: 6 }) {
          Text(this.tr('系统通知', 'System notifications'))
            .fontSize(panelFontSize(13, this.readableUi))
            .fontWeight(FontWeight.Medium)
            .fontColor(this.c.text)
          Text(this.granted ? this.tr('已开启', 'On') : this.tr('未开启', 'Off'))
            .fontSize(panelFontSize(10, this.readableUi))
            .fontColor(this.granted ? this.c.accent : this.c.sub)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .backgroundColor(this.granted ? this.c.softStrong : this.c.input)
            .borderRadius(6)
        }.alignItems(VerticalAlign.Center)
        Text(this.granted
          ? this.tr('以下订阅与提醒可以按设置送达。', 'Your subscribed and scheduled alerts can be delivered.')
          : this.tr('通知已关闭；已开启的订阅暂不会弹出，打开后可继续接收。', 'Notifications are off. Enabled subscriptions are paused until you turn them back on.'))
          .fontSize(panelFontSize(10, this.readableUi))
          .fontColor(this.c.sub)
          .width('100%')
        if (this.statusText.length > 0) {
          Text(this.statusText)
            .fontSize(panelFontSize(10, this.readableUi))
            .fontColor(this.c.sub)
            .width('100%')
        }
      }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

      Button(this.actionBusy || this.busy ? this.tr('处理中…', 'Working…') : (this.granted ? this.tr('管理', 'Manage') : this.tr('去开启', 'Enable')),
        { type: ButtonType.Normal })
        .fontSize(panelFontSize(11, this.readableUi))
        .fontColor(this.granted ? this.c.text : this.c.onAccent)
        .backgroundColor(this.granted ? this.c.input : this.c.accent)
        .borderRadius(UI_RADIUS_CONTROL)
        .height(32)
        .padding({ left: 12, right: 12 })
        .enabled(!this.actionBusy && !this.busy)
        .onClick(() => { void this.manage() })
    }
      .width('100%')
      .padding({ left: 12, right: 10, top: 10, bottom: 10 })
      .backgroundColor(this.granted ? this.c.soft : this.c.bg)
      .border({ width: 1, color: this.granted ? this.c.border : this.c.dividerSoft })
      .borderRadius(UI_RADIUS_CARD)
  }
}
