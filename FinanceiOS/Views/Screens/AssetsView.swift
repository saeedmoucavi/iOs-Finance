import SwiftUI

public struct AssetsView: View {
    @EnvironmentObject private var store: AppStore

    public init() {}

    public var body: some View {
        let _ = store.revision
        let skin = store.skin
        let p = skin.palette
        let list = store.assets()
        let live = store.marketPrices()
        let total = store.assetsTotal()
        let series = store.assetValueSeries()

        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                TopBarHeader(
                    title: store.t("nav_assets"),
                    skin: skin,
                    isRTL: store.lang.isRTL
                ) {
                    Button {
                        Haptics.light()
                        store.presentAssetForm()
                    } label: {
                        AppIconView(name: "plus", size: 18, strokeWidth: 1.9)
                    }
                    .financeRingButton(skin: skin, size: 36)
                    .accessibilityLabel(store.t("new_asset"))
                }

                heroCard(total: total, series: series, skin: skin, palette: p)
                    .staggeredAppear(index: 0)

                if list.isEmpty {
                    EmptyStateView(text: store.t("no_assets_long"), skin: skin)
                } else {
                    ForEach(list) { asset in
                        holdingCard(asset: asset, live: live, total: total, skin: skin, palette: p)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
        .onAppear {
            store.setAssetsScreenVisible(true)
        }
        .onDisappear {
            store.setAssetsScreenVisible(false)
        }
    }

    // MARK: - Hero Card

    private func heroCard(
        total: Int64,
        series: AssetValueSeries,
        skin: AppSkin,
        palette p: ThemePalette
    ) -> some View {
        let statusText: String = {
            guard let updated = store.lastMarketUpdate else {
                return store.t("prices_never")
            }
            let clockStr = store.clock(updated)
            return store.isMarketOffline
                ? store.t("prices_offline", clockStr)
                : store.t("prices_from", clockStr)
        }()

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(store.t("my_assets"))
                    .font(.vazirSubheadline)
                    .foregroundColor(p.heroMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let change = series.changePercent {
                    changeBadge(change: change, skin: skin, palette: p)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                AnimatedCounterText(
                    value: total,
                    unit: store.unit,
                    lang: store.lang,
                    faDigits: store.faDigits,
                    font: .vazirHero,
                    color: p.heroInk
                )
                Text(store.unit.label(lang: store.lang))
                    .font(.vazirSubheadline)
                    .foregroundColor(p.heroMuted)
                Spacer(minLength: 0)
            }
            .padding(.top, 2)
            .padding(.bottom, 8)

            AreaLineChartView(
                points: series.points,
                lineColor: AssetColors.chartLine,
                inkColor: p.heroInk,
                unit: store.unit,
                lang: store.lang,
                faDigits: store.faDigits,
                height: 190
            )

            SegmentedBar(
                options: [
                    (0, store.t("period_week")),
                    (1, store.t("period_month")),
                    (2, store.t("period_6m")),
                    (3, store.t("period_year"))
                ],
                selection: $store.assetsPeriodIndex,
                skin: skin,
                onDark: true
            )
            .padding(.top, 10)

            HStack(spacing: 8) {
                Text(statusText)
                    .font(.vazirMicro)
                    .foregroundColor(p.heroMuted)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Haptics.light()
                    Task {
                        await store.refreshMarket(showOfflineToast: true)
                    }
                } label: {
                    SpinningRefreshIcon(isSpinning: store.isRefreshingMarket)
                }
                .financeRingButton(skin: skin, size: 30, onDark: true)
                .disabled(store.isRefreshingMarket)
                .accessibilityLabel("Refresh")
            }
            .padding(.top, 10)
        }
        .padding(.top, 18)
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
        .financeHeroCard(skin: skin, padding: 0)
    }

    private func changeBadge(change: Double, skin: AppSkin, palette p: ThemePalette) -> some View {
        let isUp = change >= 0
        let decimals = (change != 0 && abs(change) < 10) ? 2 : 1
        let pctStr = store.pct(abs(change), fractionDigits: decimals)
        let arrow = isUp ? "▲" : "▼"
        let isLightHero = (!skin.isDark && skin != .light)
        let fg: Color = isLightHero
            ? (isUp ? p.positive : p.negative)
            : (isUp ? Color(hex: "#4FCBA4") : Color(hex: "#F08A7E"))
        let bg: Color = isLightHero
            ? (isUp ? p.positiveBg : p.negativeBg)
            : (isUp ? Color(hex: "#4FCBA4", alpha: 0.16) : Color(hex: "#F08A7E", alpha: 0.16))

        return Text(verbatim: "\(arrow) \(pctStr)")
            .font(.vazir(11.5, weight: .bold))
            .foregroundColor(fg)
            .padding(.vertical, 3)
            .padding(.horizontal, 10)
            .background(Capsule().fill(bg))
            .environment(\.layoutDirection, .leftToRight)
    }

    // MARK: - Holding Card

    private func holdingCard(
        asset: Asset,
        live: [String: MarketPrice],
        total: Int64,
        skin: AppSkin,
        palette p: ThemePalette
    ) -> some View {
        let meta = asset.marketKey.flatMap { MarketService.item(for: $0) }
        let colorKind: AssetKind = meta?.group.assetKind ?? asset.kind
        let color = AssetColors.color(for: colorKind)
        let chipBg = AssetColors.chipBackground(for: colorKind, isDark: skin.isDark)
        let chipInk = AssetColors.chipInk(for: colorKind, isDark: skin.isDark)
        let iconName = meta.map { AppIcons.forMarketGroup($0.group) } ?? AppIcons.forAsset(kind: asset.kind)
        let sharePct = total > 0 ? (Double(asset.amount) * 100.0 / Double(total)) : 0.0

        let title: String = {
            if let meta {
                let unitStr = meta.displayUnit(lang: store.lang)
                let nameStr = meta.displayName(lang: store.lang)
                return meta.group == .gold
                    ? "\(store.qty(asset.quantity)) \(unitStr) \(nameStr)"
                    : "\(store.qty(asset.quantity)) \(nameStr)"
            }
            return asset.name
        }()

        return VStack(spacing: 10) {
            Button {
                Haptics.light()
                store.presentAssetForm(editing: asset)
            } label: {
                HStack(spacing: 10) {
                    TintedIconBadge(
                        icon: iconName,
                        background: chipBg,
                        tint: chipInk,
                        size: 40,
                        iconSize: 18,
                        skin: skin
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.vazir(14, weight: .semibold))
                            .foregroundColor(p.text)
                            .lineLimit(1)

                        holdingSubtitle(asset: asset, meta: meta, live: live, palette: p)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 4) {
                        BiDiNumberText(
                            store.money(asset.amount),
                            font: .vazir(14, weight: .bold),
                            color: p.text
                        )

                        HStack(spacing: 5) {
                            Circle()
                                .fill(color)
                                .frame(width: 7, height: 7)
                            Text(store.pct(sharePct, fractionDigits: 1))
                                .font(.vazirMicro)
                                .foregroundColor(p.textSecondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 2)
                        .padding(.horizontal, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(p.field)
                        )
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 6) {
                Button {
                    Haptics.light()
                    store.presentAdjustAsset(asset, sign: 1)
                } label: {
                    HStack(spacing: 4) {
                        AppIconView(name: "plus", size: 13, strokeWidth: 1.9)
                        Text(store.t(meta != nil ? "buy" : "deposit"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
                .financeMiniButton(skin: skin)

                Button {
                    Haptics.light()
                    store.presentAdjustAsset(asset, sign: -1)
                } label: {
                    HStack(spacing: 4) {
                        AppIconView(name: "minus", size: 13, strokeWidth: 1.9)
                        Text(store.t(meta != nil ? "sell" : "withdraw"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
                .financeMiniButton(skin: skin)

                let canConvert = (meta != nil ? asset.quantity > 0 : asset.amount > 0)
                Button {
                    Haptics.light()
                    store.presentConvertAsset(asset)
                } label: {
                    HStack(spacing: 4) {
                        AppIconView(name: "swap", size: 13, strokeWidth: 1.9)
                        Text(store.t("convert_btn"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                }
                .financeMiniButton(skin: skin)
                .disabled(!canConvert)
                .opacity(canConvert ? 1.0 : 0.45)
            }
        }
        .financeCard(skin: skin, padding: 14)
    }

    @ViewBuilder
    private func holdingSubtitle(
        asset: Asset,
        meta: MarketCatalogItem?,
        live: [String: MarketPrice],
        palette p: ThemePalette
    ) -> some View {
        if let meta, let key = asset.marketKey {
            if let price = live[key] {
                let unitPriceText = "\(store.t("each", meta.displayUnit(lang: store.lang))) \(store.money(price.toman))"
                if price.changePct != 0 {
                    let isUp = price.changePct >= 0
                    let arrow = isUp ? "▲" : "▼"
                    let deltaStr = "\(arrow) \(store.pct(abs(price.changePct)))"
                    (
                        Text(unitPriceText)
                            .foregroundColor(p.muted)
                        + Text(" · ")
                            .foregroundColor(p.muted)
                        + Text(BiDi.isolate(deltaStr))
                            .foregroundColor(isUp ? p.positive : p.negative)
                    )
                    .font(.vazirCaption)
                } else {
                    Text(unitPriceText)
                        .font(.vazirCaption)
                        .foregroundColor(p.muted)
                }
            } else {
                Text(store.t("no_price"))
                    .font(.vazirCaption)
                    .foregroundColor(p.muted)
            }
        } else {
            Text("\(store.t(asset.kind.localizationKey)) · \(store.dateLong(asset.updatedAt))")
                .font(.vazirCaption)
                .foregroundColor(p.muted)
        }
    }
}

private struct SpinningRefreshIcon: View {
    let isSpinning: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle: Double = 0

    var body: some View {
        AppIconView(name: "refresh", size: 15, strokeWidth: 1.9)
            .rotationEffect(.degrees(angle))
            .onAppear {
                updateSpin(isSpinning)
            }
            .onChange(of: isSpinning) { spinning in
                updateSpin(spinning)
            }
    }

    private func updateSpin(_ spinning: Bool) {
        guard !reduceMotion else {
            angle = 0
            return
        }
        if spinning {
            angle = 0
            withAnimation(.linear(duration: 1.0).repeatForever(autoreverses: false)) {
                angle = 360
            }
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                angle = 0
            }
        }
    }
}
