import { Theme } from '@kit.ArkUI'
import { I18n } from '../../capability/I18n'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_RADIUS_CARD, UI_RADIUS_CONTROL, UI_RADIUS_PILL } from '../../common/ui/UiTokens'
import {
  subscribedNotificationEmptyKind,
  subscribedNotificationSourceLabel,
  subscribedNotificationTimeText
} from '../../common/derive/subscribedNotifications'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import { AstronomyReminderItem } from '../../qability/AstronomyReminderService'

// “已订阅的通知”：展示系统已登记的提醒，含自动订阅、日历预约与小组件。
// 取消的是这一条提醒，不是订阅主题；文案里保留这个区分。
@Component
export struct SubscribedNotificationsSection {
  @StorageProp('i18nLang') language: string = I18n.getLanguage()
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @Prop reminders: AstronomyReminderItem[] = []
  @Prop reminderCount: number = 0
  @Prop loaded: boolean = false
  @Prop errorText: string = ''
  @Prop notificationEnabled: boolean = false
  @Prop busy: boolean = false
  @State private c: ThemeSlots = DEFAULT_SLOTS

  onRefresh: () => void = () => {}
  onPreview: (item: AstronomyReminderItem) => void = () => {}
  onCancel: (id: number) => void = () => {}
  onClearAll: () => void = () => {}

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  private isZh(): boolean { return this.language.toLowerCase().startsWith('zh') }
  private tr(zh: string, en: string): string { return this.isZh() ? zh : en }
  private sourceLabel(item: AstronomyReminderItem): string {
    return subscribedNotificationSourceLabel(item.subscription, this.isZh())
  }

  private timeLabel(item: AstronomyReminderItem): string {
    return subscribedNotificationTimeText(item.dateTime, this.isZh())
  }

  private emptyKind(): string {
    return subscribedNotificationEmptyKind(this.loaded, this.errorText, this.reminderCount, this.notificationEnabled)
  }

  private confirmClearAll(): void {
    if (this.busy || this.reminders.length === 0) return
    this.getUIContext().showAlertDialog({
      title: this.tr('移除全部已登记提醒？', 'Remove all scheduled alerts?'),
      message: this.tr('会取消自动订阅、日历预约和桌面小组件登记到系统里的提醒；不会关闭订阅主题或云端推送。',
        'This cancels system alerts scheduled by subscriptions, calendar bookings and widgets. Subscription topics and cloud push stay on.'),
      primaryButton: {
        value: this.tr('取消', 'Cancel'),
        action: () => {}
      },
      secondaryButton: {
        value: this.tr('全部移除', 'Remove all'),
        action: () => { this.onClearAll() }
      }
    })
  }

  @Builder
  action(label: string, enabled: boolean, callback: () => void) {
    Button(label, { type: ButtonType.Normal })
      .fontSize(panelFontSize(11, this.readableUi))
      .fontColor(this.c.text)
      .backgroundColor(this.c.input)
      .borderRadius(UI_RADIUS_CONTROL)
      .constraintSize({ minHeight: 30 })
      .padding({ left: 10, right: 10 })
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .enabled(enabled)
      .onClick(() => { callback() })
  }

  build() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        Text(this.tr(`已订阅的通知（${this.reminderCount}）`, `Subscribed notifications (${this.reminderCount})`))
          .fontSize(panelFontSize(13, this.readableUi))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.c.text)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        this.action(this.tr('刷新', 'Refresh'), !this.busy, () => { this.onRefresh() })
        if (this.reminders.length > 0) {
          this.action(this.tr('全部移除', 'Remove all'), !this.busy, () => { this.confirmClearAll() })
        }
      }.width('100%').alignItems(VerticalAlign.Center)

      Text(this.tr(
        '这些是已登记到系统的提醒，包含自动订阅、日历预约与桌面小组件；火箭、极光等纯云端推送不在此列表。取消单条不会关闭订阅主题，后续对账仍可能重新生成提醒。',
        'These alerts are registered with the system by subscriptions, calendar bookings and widgets. Cloud-only alerts such as launches and aurora are not listed here. Removing one does not turn off its subscription topic, so later reconciliation may schedule it again.'
      ))
        .fontSize(panelFontSize(10, this.readableUi))
        .lineHeight(15)
        .fontColor(this.c.sub)
        .width('100%')

      if (this.errorText.length > 0) {
        Text(this.errorText)
          .fontSize(panelFontSize(10, this.readableUi))
          .fontColor(this.c.warning)
          .width('100%')
          .padding({ left: 2, right: 2 })
      }

      if (this.reminders.length === 0) {
        Text(this.emptyText())
          .fontSize(panelFontSize(12, this.readableUi))
          .fontColor(this.c.sub)
          .width('100%')
          .padding({ left: 10, right: 10, top: 12, bottom: 12 })
          .backgroundColor(this.c.soft)
          .borderRadius(UI_RADIUS_CONTROL)
      } else {
        ForEach(this.reminders, (item: AstronomyReminderItem) => {
          Row({ space: 6 }) {
            Column({ space: 2 }) {
              Row({ space: 4 }) {
                Text(this.sourceLabel(item))
                  .fontSize(panelFontSize(9, this.readableUi))
                  .fontColor(this.c.accent)
                  .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                  .backgroundColor(this.c.soft)
                  .borderRadius(UI_RADIUS_PILL)
                Text(item.title)
                  .fontSize(panelFontSize(12, this.readableUi))
                  .fontColor(this.c.text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
              }.width('100%').alignItems(VerticalAlign.Center)
              Text(this.timeLabel(item))
                .fontSize(panelFontSize(10, this.readableUi))
                .fontColor(this.c.sub)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            this.action(this.tr('查看', 'View'), !this.busy, () => { this.onPreview(item) })
            this.action(this.tr('取消', 'Cancel'), !this.busy, () => { this.onCancel(item.reminderId) })
          }
            .width('100%')
            .padding({ left: 10, right: 8, top: 5, bottom: 5 })
            .backgroundColor(this.c.soft)
            .borderRadius(UI_RADIUS_CONTROL)
        }, (item: AstronomyReminderItem) => `${item.reminderId}:${item.title}:${item.subscription ?? ''}`)
      }
    }
      .width('100%')
      .padding(10)
      .backgroundColor(this.c.bg)
      .border({ width: 1, color: this.c.dividerSoft })
      .borderRadius(UI_RADIUS_CARD)
      .id('subscribed-notifications')
  }

  private emptyText(): string {
    const kind = this.emptyKind()
    if (kind === 'loading') return this.tr('正在读取系统提醒…', 'Reading scheduled alerts…')
    if (kind === 'error') return this.errorText
    if (kind === 'permission') return this.tr('系统通知尚未开启。开启后会在这里显示已登记的提醒。',
      'System notifications are off. Scheduled alerts will appear here after you enable them.')
    if (kind === 'empty') return this.tr('还没有已登记的提醒。可在下方开启订阅，或从天象日历预约。',
      'No alerts are scheduled yet. Enable a subscription below or book an event from the astronomy calendar.')
    return ''
  }
}
