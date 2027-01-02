import { NotificationStore } from '../../state/NotificationStore'
import { NotificationAccessCard } from '../notifications/NotificationAccessCard'
import { SubscribedNotificationsSection } from '../notifications/SubscribedNotificationsSection'
import { NotificationPreferencesSection } from '../notifications/NotificationPreferencesSection'
import { NotificationTimingSection } from '../notifications/NotificationTimingSection'
import { NotificationRelatedSection } from '../notifications/NotificationRelatedSection'
import { NotificationTopicId, SubscriptionPresetId } from '../../qability/AstronomyNotificationTiming'
import { AstronomyReminderItem } from '../../qability/AstronomyReminderService'

// “通知提醒”独立页面：系统许可 → 已订阅的通知 → 订阅选择 → 时机/静默 → 关联入口。
// 业务状态全部来自 NotificationStore；打开、切回前台或权限变化时刷新系统提醒列表。
@Component
export struct NotificationsPanel {
  @ObjectLink store: NotificationStore
  @StorageProp('stellariumStartupForeground') @Watch('onForegroundChanged') appForeground: boolean = true

  onRefreshReminders: () => void = () => {}
  onPreviewReminder: (item: AstronomyReminderItem) => void = () => {}
  onCancelReminder: (id: number) => void = () => {}
  onClearReminders: () => void = () => {}
  onOpenCalendar: () => void = () => {}
  onToggleTopic: (topic: NotificationTopicId, enabled: boolean) => void = () => {}
  onToggleInAppSatellitePassAlert: (enabled: boolean) => void = () => {}
  onOpenSatellitePassWatchlist: () => void = () => {}
  onToggleHighlightOnly: (enabled: boolean) => void = () => {}
  onApplyPreset: (presetId: SubscriptionPresetId) => void = () => {}
  onTimingModeChange: (mode: string) => void = () => {}
  onSetLeadMinutes: (minutes: number) => void = () => {}
  onLeadChange: (delta: number) => void = () => {}
  onToggleDnd: (enabled: boolean) => void = () => {}
  onToggleDndSatelliteOnly: (enabled: boolean) => void = () => {}
  onDndStartChange: (minutes: number) => void = () => {}
  onDndEndChange: (minutes: number) => void = () => {}
  onOpenWidgetStudio: () => void = () => {}
  onFeedbackHint: (text: string) => void = () => {}

  aboutToAppear(): void {
    this.onRefreshReminders()
  }

  private onForegroundChanged(): void {
    if (this.appForeground) this.onRefreshReminders()
  }

  build() {
    Column({ space: 10 }) {
      NotificationAccessCard({
        notificationEnabled: this.store.astronomyNotificationEnabled,
        busy: this.store.astronomyNotificationBusy,
        statusText: this.store.astronomyNotificationStatus,
        onNotificationChanged: () => { this.onRefreshReminders() },
        onFeedbackHint: (text: string) => { this.onFeedbackHint(text) }
      })

      SubscribedNotificationsSection({
        reminders: this.store.astronomyReminders,
        reminderCount: this.store.astronomyReminderCount,
        loaded: this.store.astronomyReminderListLoaded,
        errorText: this.store.astronomyReminderListError,
        notificationEnabled: this.store.astronomyNotificationEnabled,
        busy: this.store.astronomyNotificationBusy,
        onRefresh: () => { this.onRefreshReminders() },
        onPreview: (item: AstronomyReminderItem) => { this.onPreviewReminder(item) },
        onCancel: (id: number) => { this.onCancelReminder(id) },
        onClearAll: () => { this.onClearReminders() }
      })

      NotificationPreferencesSection({
        satellitePassEnabled: this.store.satellitePassEnabled,
        topicMeteor: this.store.topicMeteor,
        topicPlanet: this.store.topicPlanet,
        topicMoon: this.store.topicMoon,
        topicSolarTerm: this.store.topicSolarTerm,
        topicRocket: this.store.topicRocket,
        topicTransient: this.store.topicTransient,
        inAppSatellitePassAlertEnabled: this.store.inAppSatellitePassAlertEnabled,
        satellitePassCustomCount: this.store.satellitePassCustom.length,
        subscriptionHighlightOnly: this.store.subscriptionHighlightOnly,
        timingMode: this.store.timingMode,
        passLeadMinutes: this.store.passLeadMinutes,
        preferencesBusy: this.store.notificationPreferencesBusy,
        preferencesError: this.store.notificationPreferencesError,
        astronomySubscriptionStatus: this.store.astronomySubscriptionStatus,
        satelliteSubscriptionStatus: this.store.satelliteSubscriptionStatus,
        cloudPushStatus: this.store.cloudPushStatus,
        onOpenCalendar: () => { this.onOpenCalendar() },
        onToggleTopic: (topic: NotificationTopicId, enabled: boolean) => { this.onToggleTopic(topic, enabled) },
        onToggleInAppSatellitePassAlert: (enabled: boolean) => { this.onToggleInAppSatellitePassAlert(enabled) },
        onOpenSatellitePassWatchlist: () => { this.onOpenSatellitePassWatchlist() },
        onToggleHighlightOnly: (enabled: boolean) => { this.onToggleHighlightOnly(enabled) },
        onApplyPreset: (presetId: SubscriptionPresetId) => { this.onApplyPreset(presetId) }
      })

      NotificationTimingSection({
        timingMode: this.store.timingMode,
        passLeadMinutes: this.store.passLeadMinutes,
        dndEnabled: this.store.dndEnabled,
        dndSatelliteOnly: this.store.dndSatelliteOnly,
        dndStartMinutes: this.store.dndStartMinutes,
        dndEndMinutes: this.store.dndEndMinutes,
        busy: this.store.notificationPreferencesBusy,
        onTimingModeChange: (mode: string) => { this.onTimingModeChange(mode) },
        onSetLeadMinutes: (minutes: number) => { this.onSetLeadMinutes(minutes) },
        onLeadChange: (delta: number) => { this.onLeadChange(delta) },
        onToggleDnd: (enabled: boolean) => { this.onToggleDnd(enabled) },
        onToggleDndSatelliteOnly: (enabled: boolean) => { this.onToggleDndSatelliteOnly(enabled) },
        onDndStartChange: (minutes: number) => { this.onDndStartChange(minutes) },
        onDndEndChange: (minutes: number) => { this.onDndEndChange(minutes) }
      })

      NotificationRelatedSection({
        satellitePassCustomCount: this.store.satellitePassCustom.length,
        onOpenWidgetStudio: () => { this.onOpenWidgetStudio() },
        onOpenSatellitePassWatchlist: () => { this.onOpenSatellitePassWatchlist() }
      })
    }
      .width('100%')
      .id('notifications-panel')
  }
}
