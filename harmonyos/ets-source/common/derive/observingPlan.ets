// 观测计划纯函数：目标身份、摘要文案与历史时间格式化。
// 不 import store/UI，不持有可变状态。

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

export function observationPlanJdText(jd: number): string {
  if (!Number.isFinite(jd) || jd <= 0) return ''
  const date = new Date((jd - 2440587.5) * 86400000)
  return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1) + '-' + pad2(date.getDate()) +
    ' ' + pad2(date.getHours()) + ':' + pad2(date.getMinutes())
}
