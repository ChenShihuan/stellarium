// 观测计划纯函数：目标身份、摘要文案与历史时间格式化。
// 不 import store/UI，不持有可变状态。
import { ObservationLogEntry } from '../types/StellariumTypes'

export function observationPlanTargetKey(type: string, designation: string): string {
  return type.trim().toLowerCase() + '|' + designation.trim().toLowerCase()
}

export function observationPlanDisplayName(nameI18n: string, name: string, designation: string): string {
  if (nameI18n.trim().length > 0) return nameI18n
  if (name.trim().length > 0) return name
  return designation
}

function pad2(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString()
}

// UTC JD → 本机时区显示。观测地时区换算属于时间栏专项，暂按设备时区展示。
export function observationPlanLocationName(locationLine: string): string {
  const tab = locationLine.indexOf('\t')
  return tab > 0 ? locationLine.slice(0, tab) : locationLine
}

// 替换 StelLocation 行首字段（地点名），保留经纬度、时区、星球等其余字段。
// 用于把历史记录里含糊的“当前位置”回填为离线最近地点名。
export function replaceObservationLocationName(locationLine: string, name: string): string {
  const trimmed = name.trim()
  if (trimmed.length === 0 || locationLine.length === 0) return locationLine
  const fields = locationLine.split('\t')
  if (fields.length === 0) return locationLine
  fields[0] = trimmed
  return fields.join('\t')
}

// 导入/分享产生的旧条目可能缺少 locationName 字段；缺字段时回退到 location 行，
// 不能直接读取 `.length`，否则构建记录卡片时会抛异常并退出应用。
export function observationPlanEntryLocationName(entry: ObservationLogEntry): string {
  const name: string | undefined = entry.locationName
  if (typeof name === 'string' && name.length > 0) return name
  const location: string | undefined = entry.location
  return observationPlanLocationName(typeof location === 'string' ? location : '')
}

export function observationPlanJdText(jd: number): string {
  if (!Number.isFinite(jd) || jd <= 0) return ''
  const date = new Date((jd - 2440587.5) * 86400000)
  return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1) + '-' + pad2(date.getDate()) +
    ' ' + pad2(date.getHours()) + ':' + pad2(date.getMinutes())
}
