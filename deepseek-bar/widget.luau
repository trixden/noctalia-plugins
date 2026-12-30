--!nonstrict
-- DeepSeek Usage Bar Widget — render only.
--
-- All balance fetching, state and presentation logic lives in deepseek_usage.luau
-- and state.luau; this entry only turns its snapshot into a bar widget tree.

local deepseek = require("./deepseek_usage.luau")
local stateStore = require("./state.luau")
local peaks = require("./deepseek_peaks.luau")

local function renderWidget()
  local view = deepseek.widgetView()
  local peaksView = peaks.widgetView(stateStore.peaks())
  local container = barWidget.isVertical() and ui.column or ui.row

  barWidget.render(container({ gap = 6, align = "center" }, {
    ui.image({
      path = `{noctalia.pluginDir()}/{peaksView.iconPath}`,
      width = 20,
      height = 20,
      colorize = peaksView.colorize,
    }),
    noctalia.getConfig("show_widget_balance") and ui.label({
      text = view.balanceText,
      color = view.textColor,
    }) or nil,
  }))

  barWidget.setTooltip(view.tooltipRows)
end

-- Tick every minute; deepseek.fetchUsage decides whether a request is due yet.
local UPDATE_INTERVAL_MS = 60 * 1000

-- Recompute the peak snapshot (current state, time until change, 24h timeline).
local function syncPeaks()
  stateStore.updatePeaks(peaks.computePeakInfo())
end

function update()
  noctalia.setUpdateInterval(UPDATE_INTERVAL_MS)
  deepseek.fetchUsage()
  syncPeaks()
end

function onClick()
  deepseek.togglePanel()
end

deepseek.onRefresh(renderWidget)

-- Keep the module's snapshot in sync with other runtimes (e.g. the panel).
noctalia.state.watch(stateStore.stateKey, function(newState)
  if stateStore.setState(newState) then
    renderWidget()
  end
end)

noctalia.state.watch("deepseek.refresh_requested", function(req)
  if req then
    noctalia.state.set("deepseek.refresh_requested", false)
    deepseek.fetchUsage(true)
  end
end)

-- Render immediately with whatever state the module currently holds.
syncPeaks()
renderWidget()
