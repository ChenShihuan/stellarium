import { LengthMetrics, Theme } from '@kit.ArkUI'
import { DEFAULT_SLOTS, ThemeSlots, slotsFromTheme } from '../../state/StellariumTheme'
import { panelFontSize } from '../../common/ui/UiTypography'
import { UI_RADIUS_CARD, UI_RADIUS_CONTROL, UI_RADIUS_PILL } from '../../common/ui/UiTokens'
import { InfoTipButton } from '../../common/ui/InfoTipButton'
import { NotificationStore } from '../../state/NotificationStore'
import { SATELLITE_PASS_WATCHLIST_DEFAULT_IDS, SATELLITE_PASS_WATCHLIST_MAX_CUSTOM, SatellitePassWatchlistCandidate, SatellitePassWatchlistEntry, defaultSatellitePassWatchlistLabel } from '../../common/derive/satellitePassWatchlist'

// 卫星面板「过境提醒卫星名单」区块：默认固定 ISS/天宫/哈勃，用户可从本地卫星目录搜索添加最多 6 颗自定义卫星。
// 状态全部来自 NotificationStore（@ObjectLink），搜索/添加/移除动作经回调交给 SatellitePassWatchlistController。
@Component
export struct SatellitePassWatchlistSection {
  @StorageProp('i18nLang') language: string = 'zh'
  @StorageProp('stellariumReadableUi') readableUi: boolean = false
  @ObjectLink notificationStore: NotificationStore
  onSearchQueryChange: (query: string) => void = () => {}
  onAddSatellite: (id: string) => void = () => {}
  onRemoveSatellite: (id: string) => void = () => {}
  @State private c: ThemeSlots = DEFAULT_SLOTS

  onWillApplyTheme(theme: Theme): void { this.c = slotsFromTheme(theme) }

  private isZh(): boolean { return this.language.toLowerCase().startsWith('zh') }
  private tr(zh: string, en: string): string { return this.isZh() ? zh : en }

  private customCount(): number { return this.notificationStore.satellitePassCustom.length }

  private limitReached(): boolean { return this.customCount() >= SATELLITE_PASS_WATCHLIST_MAX_CUSTOM }

  private resultSubtitle(item: SatellitePassWatchlistCandidate): string {
    const parts: Array<string> = []
    if (item.englishName.length > 0 && item.englishName !== item.name) parts.push(item.englishName)
    parts.push('NORAD ' + item.id)
    if (item.ownerShort !== undefined && item.ownerShort.length > 0) parts.push(item.ownerShort)
    if (item.craftType !== undefined && item.craftType.length > 0) parts.push(item.craftType)
    return parts.join(' · ')
  }

  @Builder
  defaultChip(id: string) {
    Row({ space: 4 }) {
      Text(defaultSatellitePassWatchlistLabel(id, this.isZh()))
        .fontSize(panelFontSize(11, this.readableUi))
        .fontColor(this.c.text)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text('#' + id)
        .fontSize(panelFontSize(9, this.readableUi))
        .fontColor(this.c.sub)
    }
      .padding({ left: 8, right: 8, top: 4, bottom: 4 })
      .backgroundColor(this.c.soft)
      .borderRadius(UI_RADIUS_PILL)
      .alignItems(VerticalAlign.Center)
  }

  @Builder
  customChip(entry: SatellitePassWatchlistEntry) {
    Row({ space: 4 }) {
      Text(entry.name)
        .fontSize(panelFontSize(11, this.readableUi))
        .fontColor(this.c.text)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: 120 })
      Text(entry.id)
        .fontSize(panelFontSize(9, this.readableUi))
        .fontColor(this.c.sub)
      Text('×')
        .fontSize(13)
        .fontColor(this.c.sub)
        .padding({ left: 3, right: 3 })
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => { this.onRemoveSatellite(entry.id) })
    }
      .padding({ left: 8, right: 5, top: 4, bottom: 4 })
      .backgroundColor(this.c.softStrong)
      .borderRadius(UI_RADIUS_PILL)
      .alignItems(VerticalAlign.Center)
  }

  @Builder
  resultRow(item: SatellitePassWatchlistCandidate) {
    Row({ space: 8 }) {
      Column({ space: 1 }) {
        Text(item.name)
          .fontSize(panelFontSize(12, this.readableUi))
          .fontColor(this.c.text)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.resultSubtitle(item))
          .fontSize(panelFontSize(9.5, this.readableUi))
          .fontColor(this.c.sub)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      Text(this.tr('添加', 'Add'))
        .fontSize(panelFontSize(11, this.readableUi))
        .fontColor(this.c.onAccent)
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .backgroundColor(this.c.accent)
        .borderRadius(UI_RADIUS_PILL)
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => { this.onAddSatellite(item.id) })
    }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: 8, right: 8, top: 5, bottom: 5 })
      .backgroundColor(this.c.bg)
      .border({ width: 1, color: this.c.dividerSoft })
      .borderRadius(UI_RADIUS_CONTROL)
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 4 }) {
        Text(this.tr('过境提醒卫星名单', 'Pass Watchlist'))
          .fontSize(panelFontSize(13, this.readableUi))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.c.text)
        InfoTipButton({
          title: this.tr('过境提醒卫星名单', 'Pass Watchlist'),
          tip: this.tr('默认固定提醒国际空间站（ISS）、中国空间站（天宫）与哈勃空间望远镜；还可从本地卫星目录搜索添加最多 6 颗自定义卫星。应用内过境浮窗、系统本地提醒与天象日历/桌面卡片统一使用这份名单；云端续接推送仍仅覆盖国际空间站与中国空间站。注意：只有未来 48 小时内阳光照亮且夜空较暗、仰角 ≥10° 的可见过境，且提醒时刻不在静默时段（默认 22:30–06:30）时，才会排入系统提醒；添加名单不会立即生成提醒，可在天象日历近 48 小时过境预报查看是否有可见过境。',
            'ISS, China Space Station and Hubble are always included. Add up to 6 more satellites from the local catalog. The in-app banner, local reminders, calendar and desktop cards all follow this list; cloud continuation still covers ISS and CSS only. Reminders are scheduled only for sunlit visible passes within the next 48h (elevation >= 10 deg) whose alert time falls outside quiet hours (default 22:30-06:30); adding a satellite does not create a reminder immediately. Check the Astronomy Calendar 48h pass forecast for visible passes.'),
          iconSize: 13
        })
      }
        .width('100%')
        .alignItems(VerticalAlign.Center)

      Text(this.tr(
        '仅 48 小时内可见过境（阳光照亮、仰角 ≥10°）且不在静默时段会生成提醒；添加名单后可在天象日历查看近 48 小时过境预报。',
        'Reminders are created only for visible passes within 48h (sunlit, elevation >= 10 deg) outside quiet hours; check the calendar 48h forecast after adding.'))
        .fontSize(panelFontSize(10, this.readableUi))
        .fontColor(this.c.sub)
        .width('100%')

      Text(this.tr('默认（固定）', 'Default (fixed)'))
        .fontSize(panelFontSize(10.5, this.readableUi))
        .fontColor(this.c.sub)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
        ForEach(SATELLITE_PASS_WATCHLIST_DEFAULT_IDS, (id: string) => {
          this.defaultChip(id)
        }, (id: string) => 'default-' + id)
      }
        .width('100%')

      Text(this.tr(
        `自定义（${this.customCount()}/${SATELLITE_PASS_WATCHLIST_MAX_CUSTOM}）`,
        `Custom (${this.customCount()}/${SATELLITE_PASS_WATCHLIST_MAX_CUSTOM})`))
        .fontSize(panelFontSize(10.5, this.readableUi))
        .fontColor(this.c.sub)
        .width('100%')

      if (this.customCount() > 0) {
        Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
          ForEach(this.notificationStore.satellitePassCustom, (entry: SatellitePassWatchlistEntry) => {
            this.customChip(entry)
          }, (entry: SatellitePassWatchlistEntry) => 'custom-' + entry.id)
        }
          .width('100%')
      }

      if (this.limitReached()) {
        Text(this.tr('已达上限（6 颗），移除一颗后可继续添加。', 'Limit reached (6). Remove one to add another.'))
          .fontSize(panelFontSize(10.5, this.readableUi))
          .fontColor(this.c.sub)
          .width('100%')
      } else {
        TextInput({
          text: this.notificationStore.satelliteWatchlistQuery,
          placeholder: this.tr('搜索卫星名称或 NORAD 编号', 'Search satellite name or NORAD ID')
        })
          .height(36)
          .fontSize(panelFontSize(12, this.readableUi))
          .fontColor(this.c.text)
          .placeholderColor(this.c.sub)
          .backgroundColor(this.c.input)
          .border({ width: 1, color: this.c.inputBorder })
          .borderRadius(UI_RADIUS_CONTROL)
          .width('100%')
          .id('notifSatPassWatchlistSearch')
          .onChange((value: string) => { this.onSearchQueryChange(value) })

        if (this.notificationStore.satelliteWatchlistSearching) {
          Text(this.tr('正在查询卫星目录…', 'Searching catalog...'))
            .fontSize(panelFontSize(10.5, this.readableUi))
            .fontColor(this.c.sub)
            .width('100%')
        } else if (this.notificationStore.satelliteWatchlistResults.length > 0) {
          Column({ space: 4 }) {
            ForEach(this.notificationStore.satelliteWatchlistResults, (item: SatellitePassWatchlistCandidate) => {
              this.resultRow(item)
            }, (item: SatellitePassWatchlistCandidate) => 'result-' + item.id)
          }
            .width('100%')
        }
      }

      if (this.notificationStore.satelliteWatchlistMessage.length > 0) {
        Text(this.notificationStore.satelliteWatchlistMessage)
          .fontSize(panelFontSize(10.5, this.readableUi))
          .fontColor(this.c.accent)
          .width('100%')
      }
    }
      .width('100%')
      .padding(10)
      .backgroundColor(this.c.bg)
      .border({ width: 1, color: this.c.dividerSoft })
      .borderRadius(UI_RADIUS_CARD)
      .id('notifSatPassWatchlist')
  }
}
