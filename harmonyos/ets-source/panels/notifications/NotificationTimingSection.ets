import { I18n } from '../../capability/I18n'
import { Theme } from '@kit.ArkUI'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_OPTION_ANIMATION_MS, UI_RADIUS_CARD, UI_RADIUS_CONTROL, UI_RADIUS_PILL } from '../../common/ui/UiTokens'
import { uiFadeUpTransition } from '../../common/ui/UiMotion'
import { InfoTipButton } from '../../common/ui/InfoTipButton'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import {
  NotificationTimingMode,
  normalizeTimingMode
} from '../../qability/AstronomyNotificationTiming'

interface TimingChoiceItem {
  id: NotificationTimingMode
  labelZh: string
  labelEn: string
  descZh: string
  descEn: string
}

const TIMING_MODE_CHOICES: TimingChoiceItem[] = [
  {
    id: 'smart',
    labelZh: '智能最佳窗口',
    labelEn: 'Smart Window',
    descZh: '流星雨/西大距前一晚提醒，满月傍晚月升前，日食提前 1 天',
    descEn: 'Evening before peaks/pre-dawn events, before moonrise, 1d before eclipses'
  },
  {
    id: 'day_before',
    labelZh: '提前一天傍晚',
    labelEn: '1 Day Ahead',
    descZh: '所有天象均在前一日 19:00 提前预告，方便规划天气与器材',
    descEn: 'Preview all events at 19:00 the evening before'
  },
  {
    id: 'just_in_time',
    labelZh: '临场前 1 小时',
    labelEn: '1 Hour Before',
    descZh: '统一在天象精确发生前 1 小时发送临场提醒',
    descEn: 'Alert 1 hour before each event instant'
  }
]

const LEAD_QUICK_OPTIONS: number[] = [5, 10, 15, 30]

// 通知页的时机与静默区。保留折叠默认值和所有算法输入，只调整版式归属。
@Component
export struct NotificationTimingSection {
  @StorageProp('i18nLang') language: string = I18n.getLanguage()
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @Prop timingMode: string = 'smart'
  @Prop passLeadMinutes: number = 15
  @Prop @Watch('syncDnd') dndEnabled: boolean = true
  @Prop @Watch('syncDnd') dndSatelliteOnly: boolean = true
  @Prop dndStartMinutes: number = 1320
  @Prop dndEndMinutes: number = 360
  @Prop busy: boolean = false
  @State private dndOn: boolean = true
  @State private dndSatelliteOnlyOn: boolean = true
  @State private advancedOpen: boolean = false
  @State private c: ThemeSlots = DEFAULT_SLOTS

  onTimingModeChange: (mode: string) => void = () => {}
  onSetLeadMinutes: (minutes: number) => void = () => {}
  onLeadChange: (delta: number) => void = () => {}
  onToggleDnd: (enabled: boolean) => void = () => {}
  onToggleDndSatelliteOnly: (enabled: boolean) => void = () => {}
  onDndStartChange: (minutes: number) => void = () => {}
  onDndEndChange: (minutes: number) => void = () => {}

  aboutToAppear(): void { this.syncDnd() }

  private syncDnd(): void {
    this.dndOn = this.dndEnabled
    this.dndSatelliteOnlyOn = this.dndSatelliteOnly
  }

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  private isZh(): boolean { return this.language.toLowerCase().startsWith('zh') }
  private tr(zh: string, en: string): string { return this.isZh() ? zh : en }
  private busyNow(): boolean { return this.busy }

  private hhmm(minutes: number): string {
    return String(Math.floor(minutes / 60)).padStart(2, '0') + ':' + String(minutes % 60).padStart(2, '0')
  }

  private timingModeLabel(): string {
    const mode = normalizeTimingMode(this.timingMode)
    if (mode === 'day_before') return this.tr('提前一天傍晚', '1 Day Ahead')
    if (mode === 'just_in_time') return this.tr('临场前 1 小时', '1h Before')
    return this.tr('智能最佳窗口', 'Smart Window')
  }

  private chooseQuietTime(start: boolean): void {
    const minutes = start ? this.dndStartMinutes : this.dndEndMinutes
    this.getUIContext().showTimePickerDialog({
      selected: new Date(2026, 0, 1, Math.floor(minutes / 60), minutes % 60),
      useMilitaryTime: true,
      onAccept: (value: TimePickerResult) => {
        if (value.hour === undefined || value.minute === undefined) return
        if (start) this.onDndStartChange(value.hour * 60 + value.minute)
        else this.onDndEndChange(value.hour * 60 + value.minute)
      }
    })
  }

  @Builder
  action(label: string, enabled: boolean, callback: () => void) {
    Button(label, { type: ButtonType.Normal }).fontSize(panelFontSize(12, this.readableUi))
      .fontColor(this.c.text).backgroundColor(this.c.input).borderRadius(UI_RADIUS_CONTROL)
      .constraintSize({ minHeight: 34 }).padding({ left: 11, right: 11 })
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .enabled(enabled).onClick(() => { callback() })
  }

  build() {
    Column({ space: 8 }) {
      Column({ space: 8 }) {
        Row({ space: 6 }) {
          Column({ space: 2 }) {
            Text(this.tr('通知时机与静默设置', 'Timing & Quiet Hours'))
              .fontSize(panelFontSize(13, this.readableUi))
              .fontWeight(FontWeight.Medium)
              .fontColor(this.c.text)
            Text(this.tr(
              `${this.timingModeLabel()} · 卫星提前 ${this.passLeadMinutes} 分 · ${this.dndOn ? ('静默 ' + this.hhmm(this.dndStartMinutes) + '–' + this.hhmm(this.dndEndMinutes)) : '未开静默'}`,
              `${this.timingModeLabel()} · Sat ${this.passLeadMinutes}m · ${this.dndOn ? ('Quiet ' + this.hhmm(this.dndStartMinutes) + '–' + this.hhmm(this.dndEndMinutes)) : 'No quiet hours'}`))
              .fontSize(panelFontSize(10, this.readableUi))
              .fontColor(this.c.sub)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

          Text(this.advancedOpen ? this.tr('收起 ▴', 'Hide') : this.tr('展开 ▾', 'Adjust'))
            .fontSize(panelFontSize(11, this.readableUi))
            .fontColor(this.advancedOpen ? this.c.onAccent : this.c.text)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .backgroundColor(this.advancedOpen ? this.c.accent : this.c.softStrong)
            .borderRadius(UI_RADIUS_PILL)
            .onClick(() => {
              this.getUIContext().animateTo({ duration: UI_OPTION_ANIMATION_MS, curve: Curve.EaseOut }, () => {
                this.advancedOpen = !this.advancedOpen
              })
            })
        }.width('100%').alignItems(VerticalAlign.Center)

        if (this.advancedOpen) {
          Column({ space: 10 }) {
            Column({ space: 6 }) {
              Text(this.tr('天文事件提醒时机', 'Astronomy Event Timing'))
                .fontSize(panelFontSize(11, this.readableUi))
                .fontColor(this.c.sub).width('100%')
              Row({ space: 6 }) {
                ForEach(TIMING_MODE_CHOICES, (opt: TimingChoiceItem) => {
                  Text(this.isZh() ? opt.labelZh : opt.labelEn)
                    .fontSize(panelFontSize(11, this.readableUi))
                    .fontWeight(normalizeTimingMode(this.timingMode) === opt.id ? FontWeight.Medium : FontWeight.Normal)
                    .fontColor(normalizeTimingMode(this.timingMode) === opt.id ? this.c.onAccent : this.c.text)
                    .textAlign(TextAlign.Center)
                    .layoutWeight(1)
                    .height(34)
                    .backgroundColor(normalizeTimingMode(this.timingMode) === opt.id ? this.c.accent : this.c.softStrong)
                    .borderRadius(UI_RADIUS_CONTROL)
                    .onClick(() => {
                      if (!this.busyNow()) this.onTimingModeChange(opt.id)
                    })
                }, (opt: TimingChoiceItem) => opt.id + ':' + (normalizeTimingMode(this.timingMode) === opt.id ? '1' : '0'))
              }.width('100%')
              Text(this.isZh()
                ? (TIMING_MODE_CHOICES.find((x: TimingChoiceItem): boolean => x.id === normalizeTimingMode(this.timingMode))?.descZh ?? '')
                : (TIMING_MODE_CHOICES.find((x: TimingChoiceItem): boolean => x.id === normalizeTimingMode(this.timingMode))?.descEn ?? ''))
                .fontSize(panelFontSize(10, this.readableUi))
                .fontColor(this.c.sub).width('100%')
            }.width('100%')

            Column({ space: 6 }) {
              Row({ space: 6 }) {
                Text(this.tr('卫星过境提前提醒', 'Satellite Pass Lead Time'))
                  .fontSize(panelFontSize(11, this.readableUi))
                  .fontColor(this.c.sub).layoutWeight(1)
                this.action('−', !this.busyNow() && this.passLeadMinutes > 0, () => { this.onLeadChange(-1) })
                Text(this.passLeadMinutes + this.tr(' 分钟', 'm'))
                  .fontSize(panelFontSize(12, this.readableUi)).fontColor(this.c.text)
                this.action('＋', !this.busyNow() && this.passLeadMinutes < 60, () => { this.onLeadChange(1) })
              }.width('100%').alignItems(VerticalAlign.Center)

              Row({ space: 6 }) {
                ForEach(LEAD_QUICK_OPTIONS, (mins: number) => {
                  Text(String(mins) + this.tr(' 分钟', 'm'))
                    .fontSize(panelFontSize(11, this.readableUi))
                    .fontColor(this.passLeadMinutes === mins ? this.c.onAccent : this.c.text)
                    .textAlign(TextAlign.Center)
                    .layoutWeight(1)
                    .height(30)
                    .backgroundColor(this.passLeadMinutes === mins ? this.c.accent : this.c.softStrong)
                    .borderRadius(UI_RADIUS_CONTROL)
                    .onClick(() => {
                      if (!this.busyNow()) this.onSetLeadMinutes(mins)
                    })
                }, (mins: number) => String(mins) + ':' + (this.passLeadMinutes === mins ? '1' : '0'))
              }.width('100%')
            }.width('100%')

            Column({ space: 6 }) {
              Row() {
                Row({ space: 2 }) {
                  Text(this.tr('静默时段', 'Quiet Hours')).fontSize(panelFontSize(13, this.readableUi)).fontColor(this.c.text)
                  InfoTipButton({
                    title: this.tr('静默时段', 'Quiet Hours'),
                    tip: this.dndSatelliteOnlyOn
                      ? this.tr('默认仅跳过夜间自动订阅的卫星过境；重要天文事件已通过智能窗口提前通知。你在日历中手动预约的单场提醒不受静默时段限制。',
                        'Skips overnight auto-subscribed satellite passes; major sky events alert in the evening. Manual single-event calendar bookings always fire on time.')
                      : this.tr('全类别静默开启时，夜间自动天文预告将自动提前至静默前的安全窗口（默认 19:30），不打扰睡眠；你在日历中手动预约的单场提醒不受静默时段限制。',
                        'Overnight auto astronomy previews shift to a safe pre-quiet window (default 19:30) without waking you. Manual single-event calendar bookings always fire on time.')
                  })
                }.layoutWeight(1).alignItems(VerticalAlign.Center)
                Toggle({ type: ToggleType.Switch, isOn: this.dndOn }).width(44).height(24)
                  .selectedColor(this.c.accent).enabled(!this.busyNow())
                  .onChange((enabled: boolean) => {
                    if (enabled === this.dndOn) return
                    this.dndOn = enabled
                    this.onToggleDnd(enabled)
                  })
              }.width('100%')

              if (this.dndOn) {
                Row({ space: 8 }) {
                  this.action(this.hhmm(this.dndStartMinutes), !this.busyNow(), () => { this.chooseQuietTime(true) })
                  Text(this.tr('至', 'to')).fontSize(panelFontSize(12, this.readableUi)).fontColor(this.c.sub)
                  this.action(this.hhmm(this.dndEndMinutes), !this.busyNow(), () => { this.chooseQuietTime(false) })
                  Blank()
                  Text(this.tr('仅限卫星', 'Satellites only')).fontSize(panelFontSize(11, this.readableUi)).fontColor(this.c.sub)
                  Toggle({ type: ToggleType.Switch, isOn: this.dndSatelliteOnlyOn }).width(40).height(22)
                    .selectedColor(this.c.accent).enabled(!this.busyNow())
                    .onChange((enabled: boolean) => {
                      if (enabled === this.dndSatelliteOnlyOn) return
                      this.dndSatelliteOnlyOn = enabled
                      this.onToggleDndSatelliteOnly(enabled)
                    })
                }.width('100%').alignItems(VerticalAlign.Center)
              }
            }.width('100%')
          }
            .width('100%')
            .padding({ top: 4 })
            .transition(uiFadeUpTransition())
        }
      }
        .width('100%')
        .padding(10)
        .backgroundColor(this.c.bg)
        .border({ width: 1, color: this.c.dividerSoft })
        .borderRadius(UI_RADIUS_CARD)
    }.width('100%')
  }
}
