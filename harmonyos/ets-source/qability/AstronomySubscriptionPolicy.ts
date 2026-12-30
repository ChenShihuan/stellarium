import { AstronomyCalendarEvent } from '../state/AstronomyCalendarEvent'
import { NotificationPreferenceSnapshot, isQuietMinute } from './AstronomyNotificationPolicy'
import { ContentNotice, validContentNotice } from '../state/OnlineContentContract'
import {
  SubscriptionTopicFlags,
  eventMatchesTopicFlags,
  normalizeTimingMode,
  resolveReminderTimingPlan
} from './AstronomyNotificationTiming'
import { applySatelliteAlertPriority } from '../common/derive/satelliteTransitAlert'
import { isSatelliteTransitKind } from '../common/derive/satelliteTransitCalendar'

export type AstronomySubscriptionCategory = 'astronomy' | 'satellite'

export const ASTRONOMY_SUBSCRIPTION_CANDIDATE_LIMIT: number = 6
export const SATELLITE_SUBSCRIPTION_CANDIDATE_LIMIT: number = 12

export interface AstronomySubscriptionFeed {
  events: AstronomyCalendarEvent[]
  generatedAt: number
  observerKey?: string
}

function isSatelliteSubscriptionEvent(event: AstronomyCalendarEvent): boolean {
  return event.kind === 'satellite-pass' || isSatelliteTransitKind(event.kind)
}

function satelliteAlertEventKey(event: AstronomyCalendarEvent): string {
  const direct = (event.satCatalogId ?? '').trim()
  if (direct.length > 0) return direct
  const meta = event.satelliteTransit
  return meta !== undefined ? (meta.satelliteId ?? '').trim() : ''
}

export function topicFlagsFromPreferences(preferences: NotificationPreferenceSnapshot): SubscriptionTopicFlags {
  const astroOn = preferences.astronomyEventsEnabled
  return {
    meteor: preferences.topicMeteor !== undefined ? preferences.topicMeteor : astroOn,
    planet: preferences.topicPlanet !== undefined ? preferences.topicPlanet : astroOn,
    moon: preferences.topicMoon !== undefined ? preferences.topicMoon : astroOn,
    solarTerm: preferences.topicSolarTerm !== undefined ? preferences.topicSolarTerm : astroOn,
    satellite: preferences.satellitePassEnabled === true,
    highlightOnly: preferences.highlightOnly === true
  }
}

export function acceptsRemoteAstronomyMessage(message: ContentNotice, preferences: NotificationPreferenceSnapshot,
  consent: boolean, notificationsEnabled: boolean, now: number): boolean {
  if (!consent || !notificationsEnabled || preferences.subscriptionsVersion !== 1 || !validContentNotice(message, now)) return false
  const date = new Date(now)
  if (preferences.dndEnabled && preferences.dndSatelliteOnly !== true && isQuietMinute(date.getHours() * 60 + date.getMinutes(),
    preferences.dndStartMinutes, preferences.dndEndMinutes)) return false
  return message.category === 'astronomy' ? preferences.astronomyEventsEnabled :
    message.category === 'digest' && preferences.digestEnabled === true
}

export function subscriptionCandidates(feed: AstronomySubscriptionFeed, category: AstronomySubscriptionCategory,
  preferences: NotificationPreferenceSnapshot, now: number, until: number): AstronomyCalendarEvent[] {
  if (!feed || !Array.isArray(feed.events) || !Number.isFinite(feed.generatedAt) ||
    Math.abs(feed.generatedAt - now) > 300000 ||
    (category === 'satellite' && (typeof feed.observerKey !== 'string' || !feed.observerKey.trim()))) {
    throw new Error('订阅数据不可用，请检查观测地点与本地数据。')
  }
  for (let i = 0; i < feed.events.length; i++) {
    const event = feed.events[i]
    if (!event || typeof event.id !== 'string' || !event.id.trim() || typeof event.title !== 'string' || !event.title.trim() ||
      !Number.isFinite(event.at) || !Number.isFinite(event.jd) || Math.abs((event.jd - 2440587.5) * 86400000 - event.at) > 1000 ||
      typeof event.target !== 'string' || typeof event.kind !== 'string' ||
      (category === 'satellite' ? !isSatelliteSubscriptionEvent(event) :
        isSatelliteSubscriptionEvent(event) || event.kind === 'digest')) {
      throw new Error('订阅数据不可用，请检查观测地点与本地数据。')
    }
  }
  const flags = topicFlagsFromPreferences(preferences)
  const timingMode = normalizeTimingMode(preferences.timingMode)
  // Phase 1 satellite priority: a locally visible transit replaces any same-satellite
  // pass whose window overlaps it, before reminders are selected or re-registered.
  const sourceEvents = category === 'satellite'
    ? applySatelliteAlertPriority(feed.events, undefined, now)
    : feed.events
  const seen = new Set<string>()
  const selected: AstronomyCalendarEvent[] = []
  for (let i = 0; i < sourceEvents.length; i++) {
    const event = sourceEvents[i]
    if (category === 'astronomy' && !eventMatchesTopicFlags(event, flags)) continue
    const plan = resolveReminderTimingPlan(event, {
      nowMs: now,
      timingMode: timingMode,
      passLeadMinutes: preferences.passLeadMinutes,
      regionId: preferences.regionId,
      dndEnabled: preferences.dndEnabled,
      dndSatelliteOnly: preferences.dndSatelliteOnly,
      dndStartMinutes: preferences.dndStartMinutes,
      dndEndMinutes: preferences.dndEndMinutes
    })
    if (plan.skippedByQuietHours) continue
    if (plan.fireAt <= now + 30000 || event.at >= until) continue
    const key = event.kind + ':' + event.id + ':' + Math.floor(event.at / 1000)
    if (seen.has(key)) continue
    seen.add(key)
    selected.push(event)
  }
  if (category === 'satellite') {
    // 卫星过境/凌掩：先保证 watchlist 内每颗卫星至少保留最近一场，再按时间补足上限，
    // 避免默认 3 颗 + 最多 6 颗自定义（共 9 颗）时早段过境挤掉其它卫星的提醒。
    const sorted: AstronomyCalendarEvent[] = selected.slice().sort((left: AstronomyCalendarEvent, right: AstronomyCalendarEvent) =>
      left.at - right.at)
    const chosen: AstronomyCalendarEvent[] = []
    const chosenKeys: Set<string> = new Set<string>()
    const coveredSatellites: Set<string> = new Set<string>()
    for (let i = 0; i < sorted.length && chosen.length < SATELLITE_SUBSCRIPTION_CANDIDATE_LIMIT; i++) {
      const event = sorted[i]
      const satKey = satelliteAlertEventKey(event)
      if (satKey.length === 0 || coveredSatellites.has(satKey)) continue
      coveredSatellites.add(satKey)
      chosenKeys.add(event.kind + ':' + event.id + ':' + Math.floor(event.at / 1000))
      chosen.push(event)
    }
    for (let i = 0; i < sorted.length && chosen.length < SATELLITE_SUBSCRIPTION_CANDIDATE_LIMIT; i++) {
      const event = sorted[i]
      const key = event.kind + ':' + event.id + ':' + Math.floor(event.at / 1000)
      if (chosenKeys.has(key)) continue
      chosenKeys.add(key)
      chosen.push(event)
    }
    return chosen.sort((left: AstronomyCalendarEvent, right: AstronomyCalendarEvent) => left.at - right.at)
  }
  return selected.sort((left: AstronomyCalendarEvent, right: AstronomyCalendarEvent) =>
    Number(left.kind === 'solar-term') - Number(right.kind === 'solar-term') || left.at - right.at)
    .slice(0, ASTRONOMY_SUBSCRIPTION_CANDIDATE_LIMIT)
    .sort((left: AstronomyCalendarEvent, right: AstronomyCalendarEvent) => left.at - right.at)
}
