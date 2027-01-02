// “已订阅的通知”列表的纯展示判断。只读取入参，不依赖 store、ArkUI 或平台接口。

export interface ReminderClockParts {
  year: number
  month: number
  day: number
  hour: number
  minute: number
}

export type SubscribedNotificationEmptyKind = 'ready' | 'loading' | 'error' | 'permission' | 'empty'

// 列表为空时先解释为什么为空；已有缓存条目时仍显示列表，由页面另行展示错误。
export function subscribedNotificationEmptyKind(
  loaded: boolean,
  errorText: string,
  count: number,
  notificationEnabled: boolean
): SubscribedNotificationEmptyKind {
  if (count > 0) return 'ready'
  if (errorText.length > 0) return 'error'
  if (!loaded) return 'loading'
  if (!notificationEnabled) return 'permission'
  return 'empty'
}

export function subscribedNotificationSourceLabel(subscription: string | undefined, isZh: boolean): string {
  if (subscription === 'widget') return isZh ? '小组件' : 'Widget'
  if (subscription === 'astronomy' || subscription === 'satellite') return isZh ? '自动订阅' : 'Auto'
  return isZh ? '日历预约' : 'Booked'
}

export function subscribedNotificationTimeText(clock: ReminderClockParts | null | undefined, isZh: boolean): string {
  if (clock === null || clock === undefined) {
    return isZh ? '倒计时或周期提醒 · 由系统管理' : 'Countdown or repeating reminder · system managed'
  }
  const pad = (value: number): string => String(value).padStart(2, '0')
  return `${clock.year}-${pad(clock.month)}-${pad(clock.day)} ${pad(clock.hour)}:${pad(clock.minute)}`
}
