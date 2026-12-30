--!nonstrict
-- DeepSeek Usage Panel — render only.
--
-- All balance fetching, state and presentation logic lives in deepseek_usage.luau
-- and state.luau; this entry only turns its snapshot into a panel tree.

local deepseek = require("./deepseek_usage.luau")
local stateStore = require("./state.luau")

type Wallet = stateStore.Wallet

-- Зелёный для не-пиковых сегментов таймлайна (в палитре нет отдельной роли).
local PEAK_OFF_COLOR = "#4caf50"

local function formatDuration(seconds: number?): string
  local total = math.max(0, math.floor(tonumber(seconds) or 0))
  local hours = math.floor(total / 3600)
  local minutes = math.floor((total % 3600) / 60)
  return string.format("%02d:%02d", hours, minutes)
end

local function renderWalletsSection(wallets: { Wallet })
  if #wallets <= 0 then
    return nil
  end
  local rows = {}
  for _, wallet in ipairs(wallets) do
    table.insert(rows, ui.row({ justify = "space_between", align = "center" }, {
      ui.label({ text = wallet.currency, fontSize = 12, color = "on_surface" }),
      ui.label({ text = deepseek.formatBalance(wallet.total_balance, wallet.currency), fontSize = 12, fontWeight = "medium", color = "primary" }),
    }))
  end
  return ui.column({
    fill = "surface_container/0.2",
    radius = 8,
    padding = 10,
    gap = 6,
  }, rows)
end

local function renderPeaksSection(peaks: stateStore.Peaks)
  if type(peaks) ~= "table" or type(peaks.peak_timeline) ~= "table" or #peaks.peak_timeline == 0 then
    return nil
  end

  local isPeak = peaks.is_peak_now == true
  local statusText = isPeak and noctalia.tr("peaks.peak") or noctalia.tr("peaks.off_peak")
  local changeText = (isPeak and noctalia.tr("peaks.ends_in") or noctalia.tr("peaks.starts_in"))
    .. " "
    .. formatDuration(peaks.until_change)

  -- Строка 1: статус слева, время до смены справа.
  local statusRow = ui.row({ justify = "space_between", align = "center" }, {
    ui.row({ gap = 6, align = "center" }, {
      ui.glyph({
        name = "circle-dot-filled",
        size = 12,
        color = isPeak and "error" or "on_surface",
      }),
      ui.label({ text = statusText, fontSize = 12, fontWeight = "medium", color = "on_surface" }),
    }),
    ui.label({ text = changeText, fontSize = 12, color = "on_surface_variant" }),
  })

  -- Строка 2: таймлайн из 24 сегментов (11 часов до, текущий час, 12 после).
  -- Индекс 12 — текущий час, над ним рисуется маркер.
  local CURRENT_INDEX = 12
  local segments = {}
  for index, peak in ipairs(peaks.peak_timeline) do
    table.insert(segments, ui.column({ flexGrow = 1, gap = 2 }, {
      -- Место под маркер: заполнено только у текущего часа.
      ui.row({ height = 6, justify = "center", align = "center" }, index == CURRENT_INDEX and {
        ui.box({ width = 4, height = 4, radius = 2, fill = "on_surface" }),
      } or {}),
      ui.box({ height = 4, radius = 2, fill = peak and "error" or PEAK_OFF_COLOR }),
    }))
  end

  return ui.column({
    fill = "surface_container/0.2",
    radius = 8,
    padding = 10,
    gap = 8,
  }, {
    statusRow,
    ui.row({ gap = 2 }, segments),
  })
end

local function render()
  local state = stateStore.usage()
  local peaks = stateStore.peaks()
  local isUnconfigured = deepseek.apiKey() == ""

  local balanceDisplay = deepseek.formatBalance(state.balance, state.currency)

  -- Header Row
  local headerRow = ui.row({ align = "center", justify = "space_between", gap = 8 }, {
    ui.row({ gap = 8, align = "center" }, {
      ui.image({ path = "assets/deepseek-logo.svg", width = 20, height = 20, colorize = true }),
      ui.label({ text = noctalia.tr("panel.title"), fontSize = 16, fontWeight = "bold", color = "on_surface" }),
    }),
    ui.row({ gap = 4, align = "center" }, {
      ui.button({ glyph = "refresh", variant = "ghost", onClick = "triggerRefresh", tooltip = noctalia.tr("panel.refresh_tooltip") }),
      ui.button({ glyph = "close", variant = "ghost", onClick = "onClosePanel" }),
    }),
  })

  -- Scrollable Body Items
  local bodyItems = {}

  -- Unconfigured State Banner
  if isUnconfigured then
    table.insert(bodyItems, ui.column({
      fill = "surface_container/0.5",
      radius = 8,
      padding = 12,
      gap = 8,
      align = "stretch",
    }, {
      ui.label({ text = noctalia.tr("panel.unconfigured_title"), fontWeight = "bold", color = "error" }),
      ui.label({ text = noctalia.tr("panel.unconfigured_desc"), fontSize = 12, color = "on_surface_variant" }),
      ui.button({
        text = noctalia.tr("panel.open_settings"),
        variant = "primary",
        onClick = "onOpenSettings",
      }),
    }))
  end

  -- Error Banner
  if not isUnconfigured and state.errorMsg ~= nil then
    table.insert(bodyItems, ui.row({
      fill = "error/0.15",
      radius = 8,
      padding = 10,
      gap = 8,
      align = "center",
    }, {
      ui.glyph({ name = "alert-circle", color = "error", size = 16 }),
      ui.label({ text = state.errorMsg, color = "error", fontSize = 12, flexGrow = 1 }),
    }))
  end

  -- Hero Balance Card
  if not isUnconfigured then
    table.insert(bodyItems, ui.column({
      fill = "surface_container/0.35",
      radius = 12,
      padding = 16,
      align = "center",
      gap = 6,
    }, {
      ui.label({ text = noctalia.tr("panel.current_balance"), fontSize = 12, color = "on_surface_variant" }),
      ui.label({ text = balanceDisplay .. " " .. state.currency, fontSize = 28, fontWeight = "bold", color = "primary" }),
      ui.label({ text = noctalia.tr("panel.wallet_info"), fontSize = 11, color = "on_surface_variant" }),
    }))

    -- All Wallets Section
    local walletsSection = renderWalletsSection(state.wallets or {})
    if walletsSection then
      table.insert(bodyItems, walletsSection)
    end

    -- Peak Hours Section
    local peaksSection = renderPeaksSection(peaks)
    if peaksSection then
      table.insert(bodyItems, peaksSection)
    end
  end

  -- Footer Status Info
  local footerRow = ui.row({ justify = "space_between", align = "center" }, {
    ui.label({
      text = state.lastUpdated and (noctalia.tr("panel.updated_at") .. ": " .. state.lastUpdated) or "",
      fontSize = 10,
      color = "on_surface_variant",
    }),
    ui.button({
      text = noctalia.tr("panel.settings_btn"),
      variant = "ghost",
      onClick = "onOpenSettings",
    }),
  })

  panel.render(ui.column({ flexGrow = 1, gap = 10, padding = 12 }, {
    headerRow,
    ui.separator({}),
    ui.scroll({ flexGrow = 1, gap = 10 }, bodyItems),
    footerRow,
  }))
end

-- Panel action handlers referenced by name from the UI tree.
function triggerRefresh()
  deepseek.requestRefresh()
end

function onClosePanel()
  deepseek.closePanel()
end

function onOpenSettings()
  deepseek.openSettings()
end


function onOpen(_context)
  stateStore.setState(noctalia.state.get(stateStore.stateKey))
  render()
end

noctalia.state.watch(stateStore.stateKey, function(newState)
  if stateStore.setState(newState) then
    render()
  end
end)
