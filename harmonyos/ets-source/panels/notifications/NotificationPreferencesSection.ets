import { I18n } from '../../capability/I18n'
import { Theme } from '@kit.ArkUI'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_OPTION_ANIMATION_MS, UI_RADIUS_CARD, UI_RADIUS_CONTROL, UI_RADIUS_PILL } from '../../common/ui/UiTokens'
import { InfoTipButton } from '../../common/ui/InfoTipButton'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import { ROCKET_LAUNCH_FEATURE_ENABLED } from '../../common/config/OhosFeatureFlags'
import {
  NotificationTopicId,
  SUBSCRIPTION_PRESETS,
  SubscriptionPresetDefinition,
  SubscriptionPresetId,
  SubscriptionTopicFlags,
  activePresetIdForFlags,
  normalizeTimingMode
} from '../../qability/AstronomyNotificationTiming'

interface TopicSwitchParam {
  title: string
  timingHint: string
  detailTip: string
  isOn: boolean
  onFlip: (v: boolean) => void
}

// 通知页的订阅选择区：一键方案、主题开关和应用内过境浮窗。
@Component
export struct NotificationPreferencesSection {
  @StorageProp('i18nLang') language: string = I18n.getLanguage()
  @StorageProp('stellariumReadableUi') readableUi: boolean = false

  private isZh(): boolean { return this.language.toLowerCase().startsWith('zh') }
  private tr(zh: string, en: string): string { return this.isZh() ? zh : en }

  @Prop @Watch('syncToggles') satellitePassEnabled: boolean = false
  @Prop @Watch('syncToggles') topicMeteor: boolean = false
  @Prop @Watch('syncToggles') topicPlanet: boolean = false
  @Prop @Watch('syncToggles') topicMoon: boolean = false
  @Prop @Watch('syncToggles') topicSolarTerm: boolean = false
  @Prop @Watch('syncToggles') topicRocket: boolean = false
  @Prop @Watch('syncToggles') topicTransient: boolean = false
  @Prop @Watch('syncToggles') inAppSatellitePassAlertEnabled: boolean = true
  @Prop satellitePassCustomCount: number = 0
  @Prop @Watch('syncToggles') subscriptionHighlightOnly: boolean = false
  @Prop timingMode: string = 'smart'
  @Prop passLeadMinutes: number = 15
  @Prop preferencesBusy: boolean = false
  @Prop preferencesError: string = ''
  @Prop astronomySubscriptionStatus: string = ''
  @Prop satelliteSubscriptionStatus: string = ''
  @Prop cloudPushStatus: string = ''
  @State private meteorOn: boolean = false
  @State private planetOn: boolean = false
  @State private moonOn: boolean = false
  @State private solarTermOn: boolean = false
  @State private satelliteOn: boolean = false
  @State private rocketOn: boolean = false
  @State private transientOn: boolean = false
  @State private inAppSatPassOn: boolean = true
  @State private highlightOnlyOn: boolean = false
  @State private c: ThemeSlots = DEFAULT_SLOTS

  onOpenCalendar: () => void = () => {}
  onToggleTopic: (topic: NotificationTopicId, enabled: boolean) => void = () => {}
  onToggleInAppSatellitePassAlert: (enabled: boolean) => void = () => {}
  onOpenSatellitePassWatchlist: () => void = () => {}
  onToggleHighlightOnly: (enabled: boolean) => void = () => {}
  onApplyPreset: (presetId: SubscriptionPresetId) => void = () => {}

  aboutToAppear(): void { this.syncToggles() }

  private syncToggles(): void {
    this.meteorOn = this.topicMeteor
    this.planetOn = this.topicPlanet
    this.moonOn = this.topicMoon
    this.solarTermOn = this.topicSolarTerm
    this.satelliteOn = this.satellitePassEnabled
    this.rocketOn = this.topicRocket
    this.transientOn = this.topicTransient
    this.inAppSatPassOn = this.inAppSatellitePassAlertEnabled
    this.highlightOnlyOn = this.subscriptionHighlightOnly
  }

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  private busy(): boolean { return this.preferencesBusy }

  private currentFlags(): SubscriptionTopicFlags {
    return {
      meteor: this.meteorOn,
      planet: this.planetOn,
      moon: this.moonOn,
      solarTerm: this.solarTermOn,
      satellite: this.satelliteOn,
      rocket: ROCKET_LAUNCH_FEATURE_ENABLED ? this.rocketOn : undefined,
      transient: this.transientOn,
      highlightOnly: this.highlightOnlyOn
    }
  }

  private matchedPresetId(): string {
    return activePresetIdForFlags(this.currentFlags(), normalizeTimingMode(this.timingMode))
  }

  private astronomyTopicTimingHint(smartZh: string, smartEn: string): string {
    const mode = normalizeTimingMode(this.timingMode)
    if (mode === 'day_before') return this.tr('前一日 19:00 预告 · 本地提醒', 'Day before 19:00 · Local')
    if (mode === 'just_in_time') return this.tr('发生前 1 小时 · 本地提醒', '1h before event · Local')
    return this.tr(smartZh, smartEn)
  }

  @Builder
  hint(text: string) {
    Text(text).fontSize(panelFontSize(10, this.readableUi)).fontColor(this.c.sub)
      .width('100%').padding({ left: 10, right: 10 }).margin({ bottom: 2 })
  }

  @Builder
  topicSwitchRow(param: TopicSwitchParam) {
    Row({ space: 6 }) {
      Column({ space: 2 }) {
        Row({ space: 2 }) {
          Text(param.title)
            .fontSize(panelFontSize(13, this.readableUi))
            .fontWeight(param.isOn ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(this.c.text)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: '86%' })
          if (param.detailTip.length > 0) {
            InfoTipButton({
              title: param.title,
              tip: param.detailTip,
              iconSize: 13
            })
          }
        }
          .alignItems(VerticalAlign.Center)
          .width('100%')
        Text(param.timingHint)
          .fontSize(panelFontSize(10, this.readableUi))
          .fontColor(this.c.sub)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: param.isOn })
        .width(44).height(24)
        .selectedColor(this.c.accent)
        .enabled(!this.busy())
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onChange((enabled: boolean) => {
          if (enabled === param.isOn) return
          param.onFlip(enabled)
        })
    }
      .width('100%')
      .padding({ left: 12, right: 10, top: 6, bottom: 6 })
      .backgroundColor(param.isOn ? this.c.soft : this.c.bg)
      .borderRadius(UI_RADIUS_CONTROL)
      .animation({ duration: UI_OPTION_ANIMATION_MS, curve: Curve.EaseOut })
  }

  build() {
    Column({ space: 8 }) {
      // 一键订阅方案
      Column({ space: 8 }) {
        Row({ space: 4 }) {
          Text(this.tr('一键订阅方案', 'Quick Presets'))
            .fontSize(panelFontSize(13, this.readableUi))
            .fontWeight(FontWeight.Medium)
            .fontColor(this.c.text)
          InfoTipButton({
            title: this.tr('一键订阅说明', 'Quick Presets'),
            tip: this.tr('不想逐项调整？直接选择一个观星场景，系统会自动打开对应天象开关并按最佳观测窗口安排提醒时机。',
              'Pick one preset to configure all relevant switches and astronomically optimal alert timing automatically.')
          })
          Blank()
          Text(this.tr('去日历筛选 ↗', 'Calendar ↗'))
            .fontSize(panelFontSize(11, this.readableUi))
            .fontColor(this.c.accent)
            .onClick(() => this.onOpenCalendar())
        }.width('100%').alignItems(VerticalAlign.Center)

        Grid() {
          ForEach(SUBSCRIPTION_PRESETS, (preset: SubscriptionPresetDefinition) => {
            GridItem() {
              Column({ space: 2 }) {
                Text(this.isZh() ? preset.labelZh : preset.labelEn)
                  .fontSize(panelFontSize(12, this.readableUi))
                  .fontWeight(this.matchedPresetId() === preset.id ? FontWeight.Medium : FontWeight.Normal)
                  .fontColor(this.matchedPresetId() === preset.id ? this.c.onAccent : this.c.text)
                  .maxLines(1)
              }
                .width('100%')
                .height(34)
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .backgroundColor(this.matchedPresetId() === preset.id ? this.c.accent : this.c.softStrong)
                .borderRadius(UI_RADIUS_CONTROL)
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick(() => {
                  if (this.busy()) return
                  this.onApplyPreset(preset.id)
                })
            }
          }, (preset: SubscriptionPresetDefinition) => preset.id + ':' + (this.matchedPresetId() === preset.id ? '1' : '0'))
        }
          .columnsTemplate('1fr 1fr')
          .columnsGap(6)
          .rowsGap(6)
          .width('100%')
          .height(74)
      }
        .width('100%')
        .padding(10)
        .backgroundColor(this.c.bg)
        .border({ width: 1, color: this.c.dividerSoft })
        .borderRadius(UI_RADIUS_CARD)

      // 主题开关
      Column({ space: 4 }) {
        Row({ space: 4 }) {
          Row({ space: 2 }) {
            Text(this.tr('订阅主题开关', 'Topic Switches'))
              .fontSize(panelFontSize(12, this.readableUi))
              .fontColor(this.c.sub)
            InfoTipButton({
              title: this.tr('本地提醒与云端推送分工', 'Local vs Cloud Alerts'),
              tip: ROCKET_LAUNCH_FEATURE_ENABLED
                ? this.tr('常规天文事件由端侧离线历算并走本地代理提醒（不上传位置）；空间站过境采用「本地优先 + 云端续接」混合模式（近期打开由本地提醒，超过 2 天未开 App 时按约 5 km 模糊网格由华为 Push 自动续接）；火箭发射、亮彗星与极光等突发动态由华为 Push 云端独占推送，全程零重复。',
                  'Predictable sky events run fully offline; station passes use local reminders first and seamlessly hand off to Huawei Push (using a 5 km fuzzed grid) if the app is unopened for >2 days; launches, comets & aurora use Huawei Push exclusively with zero duplicates.')
                : this.tr('常规天文事件由端侧离线历算并走本地代理提醒（不上传位置）；空间站过境采用「本地优先 + 云端续接」混合模式（近期打开由本地提醒，超过 2 天未开 App 时按约 5 km 模糊网格由华为 Push 自动续接）；亮彗星与极光等突发动态由华为 Push 云端独占推送，全程零重复。',
                  'Predictable sky events run fully offline; station passes use local reminders first and seamlessly hand off to Huawei Push (using a 5 km fuzzed grid) if the app is unopened for >2 days; comets & aurora use Huawei Push exclusively with zero duplicates.'),
              iconSize: 13
            })
          }.layoutWeight(1).alignItems(VerticalAlign.Center)
          Row({ space: 4 }) {
            Text(this.tr('仅重磅', 'Major only'))
              .fontSize(panelFontSize(11, this.readableUi))
              .fontColor(this.highlightOnlyOn ? this.c.onAccent : this.c.sub)
          }
            .padding({ left: 9, right: 9, top: 4, bottom: 4 })
            .backgroundColor(this.highlightOnlyOn ? this.c.accent : this.c.softStrong)
            .borderRadius(UI_RADIUS_PILL)
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick(() => {
              if (this.busy()) return
              this.highlightOnlyOn = !this.highlightOnlyOn
              this.onToggleHighlightOnly(this.highlightOnlyOn)
            })
        }.width('100%').padding({ left: 2, right: 2, bottom: 2 }).alignItems(VerticalAlign.Center)

        this.topicSwitchRow({
          title: this.tr('流星雨极大', 'Meteor Showers'),
          timingHint: this.astronomyTopicTimingHint('前一晚 19:00 预告 · 本地提醒', 'Night before 19:00 · Local'),
          detailTip: this.tr('年度重点流星雨（如双子座、英仙座、象限仪座等）智能模式下在极大前一晚 19:00 入夜前预告，也可在下方切换通知时机。开启「仅重磅」时仅保留 ZHR 较高的主要流星雨。',
            'Annual major meteor showers alert at 19:00 the evening before peak in Smart mode, or follow your chosen timing mode below. Major-only keeps high-ZHR showers.'),
          isOn: this.meteorOn,
          onFlip: (v: boolean) => { this.meteorOn = v; this.onToggleTopic('meteor', v) }
        })
        this.topicSwitchRow({
          title: this.tr('行星冲日 / 大距 / 合月', 'Planets & Conjunctions'),
          timingHint: this.astronomyTopicTimingHint('智能最佳窗口 · 本地提醒', 'Smart window · Local'),
          detailTip: this.tr('智能模式下西大距与明晨合相在前一晚 20:00 提醒，昏后行星伴月、冲日在日落前提醒，日食与月食提前一天傍晚预告；也可在下方切换统一通知时机。完全由本机离线历算。',
            'In Smart mode, pre-dawn elongations/conjunctions alert the evening before, evening events before sunset, eclipses 1 day ahead. Computed offline.'),
          isOn: this.planetOn,
          onFlip: (v: boolean) => { this.planetOn = v; this.onToggleTopic('planet', v) }
        })
        this.topicSwitchRow({
          title: this.tr('满月、超级月亮与新月', 'Moon Phases'),
          timingHint: this.astronomyTopicTimingHint('傍晚 17:30 赏月 · 本地提醒', 'Evening 17:30 · Local'),
          detailTip: this.tr('智能模式下满月与超级月亮在傍晚 17:30 月升前提醒，新月在入夜前提醒最佳深空暗夜窗口；也可在下方切换统一通知时机。开启「仅重磅」时仅保留满月/超级月亮与新月。',
            'In Smart mode, full/supermoons alert at 17:30 before moonrise and new moons before dark-sky evening. Major-only keeps full, supermoon & new moon.'),
          isOn: this.moonOn,
          onFlip: (v: boolean) => { this.moonOn = v; this.onToggleTopic('moon', v) }
        })
        this.topicSwitchRow({
          title: this.tr('二十四节气与分至点', 'Solar Terms'),
          timingHint: this.astronomyTopicTimingHint('交节当日 09:00 · 本地提醒', 'Morning 09:00 · Local'),
          detailTip: this.tr('二十四节气及二分二至在智能模式下于交节当日早间 09:00 提醒（也可在下方切换时机），并按当前南北半球自动匹配季节文案。开启「仅重磅」时保留春分、夏至、秋分、冬至。',
            'Alerts at 09:00 on each solar term in Smart mode with hemisphere-aware seasonal wording. Major-only keeps equinoxes and solstices.'),
          isOn: this.solarTermOn,
          onFlip: (v: boolean) => { this.solarTermOn = v; this.onToggleTopic('solar_term', v) }
        })
        this.topicSwitchRow({
          title: this.tr('空间站与亮卫星过境', 'Station Passes'),
          timingHint: this.tr(`峰值前 ${this.passLeadMinutes} 分钟 · 本地+云端续接`, `${this.passLeadMinutes}m before peak · Hybrid`),
          detailTip: this.tr(`按当前观测点计算国际空间站（ISS）、中国空间站（天宫）与哈勃空间望远镜及过境提醒卫星名单中自定义卫星的可见过境，在最亮峰值前 ${this.passLeadMinutes} 分钟提醒并避开静默时段。近期使用时由本机离线提醒；超过 2 天未打开应用时，国际空间站与中国空间站过境通过华为 Push 按约 5 km 模糊网格自动续接推送（仅绑定匿名推送令牌，不上传精确位置）。`,
            `Tracks visible ISS, Tiangong, Hubble and satellites in the custom pass watchlist ${this.passLeadMinutes}m before peak respecting quiet hours. Uses offline local reminders first; ISS & Tiangong passes hand off to Huawei Push via a 5 km fuzzed grid if the app stays closed for >2 days.`),
          isOn: this.satelliteOn,
          onFlip: (v: boolean) => { this.satelliteOn = v; this.onToggleTopic('satellite', v) }
        })
        if (ROCKET_LAUNCH_FEATURE_ENABLED) {
          this.topicSwitchRow({
            title: this.tr('火箭发射与航天任务', 'Rocket Launches'),
            timingHint: this.tr('发射前 30 分钟 · 云端推送', '30m before T-0 · Cloud'),
            detailTip: this.tr('走华为 Push Kit 云端订阅通道：追踪长征、神舟、天舟、力箭、快舟、星舰、猎鹰重型等重点轨道发射（自动过滤日常星链噪音），在发射前 30 分钟推送提醒。',
              'Delivered via Huawei Push Kit cloud subscription 30m before notable orbital launches (Long March, Shenzhou, Starship, etc.).'),
            isOn: this.rocketOn,
            onFlip: (v: boolean) => { this.rocketOn = v; this.onToggleTopic('rocket', v) }
          })
        }
        this.topicSwitchRow({
          title: this.tr('彗星、极光与突发天象', 'Comets & Aurora'),
          timingHint: this.tr('突发即时触达 · 云端推送', 'Live alerts · Cloud'),
          detailTip: this.tr('走华为 Push Kit 云端订阅通道：监测 MPC 亮彗星过近日点、NOAA 地磁暴极光预警（按所在纬度智能过滤）以及突发流星暴雨/新星爆发，云端独占触达，不与本地提醒重复。',
            'Delivered exclusively via Huawei Push Kit for bright MPC comets, latitude-filtered NOAA aurora storms, and sudden meteor outbursts.'),
          isOn: this.transientOn,
          onFlip: (v: boolean) => { this.transientOn = v; this.onToggleTopic('transient', v) }
        })

        if (this.cloudPushStatus.length > 0) this.hint(this.cloudPushStatus)
        if (this.astronomySubscriptionStatus.length > 0) this.hint(this.astronomySubscriptionStatus)
        if (this.satelliteSubscriptionStatus.length > 0) this.hint(this.satelliteSubscriptionStatus)
      }
        .width('100%')
        .padding(8)
        .backgroundColor(this.c.bg)
        .border({ width: 1, color: this.c.dividerSoft })
        .borderRadius(UI_RADIUS_CARD)

      // 应用内卫星过境浮窗
      Column({ space: 4 }) {
        this.topicSwitchRow({
          title: this.tr('应用内卫星过境浮窗', 'In-App Pass Banner'),
          timingHint: this.tr('过境前 30 分钟弹出 3D 卡片 · 应用内', '3D orbit card 30m ahead · In-app'),
          detailTip: this.tr('打开星象仪时，若 30 分钟内有国际空间站（ISS）、中国空间站（天宫）、哈勃空间望远镜或过境提醒卫星名单中的自定义卫星过境，自动在星图上方弹出 3D 轨道过境提醒卡；纯应用内提示，不依赖系统通知权限。',
            'Shows an in-app 3D orbit pass card on the star map when a satellite from the pass watchlist (ISS, Tiangong, Hubble or custom additions) passes within 30 minutes. Works without system notification permission.'),
          isOn: this.inAppSatPassOn,
          onFlip: (v: boolean) => { this.inAppSatPassOn = v; this.onToggleInAppSatellitePassAlert(v) }
        })
        Text(this.tr(`纯应用内提示；过境提醒卫星名单可另行管理（已自定义 ${this.satellitePassCustomCount}/6 颗）。`,
          `In-app only. Manage tracked satellites separately (${this.satellitePassCustomCount}/6 custom).`))
          .fontSize(panelFontSize(10, this.readableUi))
          .fontColor(this.c.sub)
          .width('100%')
          .padding({ left: 10, right: 10 })
          .onClick(() => { this.onOpenSatellitePassWatchlist() })
      }
        .width('100%')
        .padding(4)
        .backgroundColor(this.c.bg)
        .border({ width: 1, color: this.c.dividerSoft })
        .borderRadius(UI_RADIUS_CARD)

      if (this.preferencesError.length > 0) this.hint(this.preferencesError)
    }.width('100%')
  }
}
