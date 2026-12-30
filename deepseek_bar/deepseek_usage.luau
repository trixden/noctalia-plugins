--!nonstrict
-- DeepSeek Usage — shared logic for the bar widget and the panel.
--
-- Both entries `require` this module and stay render-only. Everything that is
-- not rendering lives here: balance fetching, wallet selection and
-- tooltip/status presentation. The cross-entry state that synchronizes the
-- widget and the panel lives in state.luau.

export type TooltipRow = { key: string?, value: string? }

export type HttpResponse = {
  ok: boolean,
  status: number,
  body: string,
}

local stateStore = require("./state.luau")

export type Wallet = stateStore.Wallet
export type State = stateStore.State
export type Usage = stateStore.Usage

export type WidgetView = {
  balanceText: string,
  tooltipRows: { TooltipRow },
  textColor: string?,
}

local DEFAULT_REFRESH_MINUTES = 15
local DEFAULT_LOW_BALANCE_THRESHOLD = 2.0
local DEFAULT_KEY_TYPE = "noctalia"
local DEFAULT_KEYRING_SERVICE = "deepseek-bar"
local DEFAULT_KEYRING_PROVIDER = "deepseek"
local KEYRING_RETRY_SECONDS = 60


local CURRENCY_SYMBOLS = {
  USD = "$",
  CNY = "¥",
  EUR = "€",
  GBP = "£",
  JPY = "¥",
}

-- Shared state lives in state.luau. This module only ever patches
-- `state.usages` via `stateStore.updateUsage`, never replacing the whole state.
local function currentState(): State
  return stateStore.state()
end

-- ── Refresh listeners ────────────────────────────────────────────────────────

local refreshListeners: { () -> () } = {}

-- Run a callback on this runtime after every successful state change.
local function onRefresh(callback: () -> ())
  table.insert(refreshListeners, callback)
end

local function notifyRefresh()
  for _, listener in ipairs(refreshListeners) do
    listener()
  end
end

-- Forward declaration: a keyring lookup resolves asynchronously and then
-- triggers a fresh fetch.
local fetchUsage: (force: boolean?) -> ()

-- ── Configuration helpers ────────────────────────────────────────────────────

local keyringKey: string? = nil
local keyringSignature: string? = nil
local keyringLookupPending = false
local keyringLookupFailedAt: number? = nil

local function apiKey(): string
  local keyType = noctalia.getConfig("key_type") or DEFAULT_KEY_TYPE
  if keyType ~= "keyring" then
    keyringKey = nil
    keyringSignature = nil
    keyringLookupFailedAt = nil
    return noctalia.getConfig("api_key") or ""
  end

  local service = noctalia.getConfig("keyring_service") or DEFAULT_KEYRING_SERVICE
  local provider = noctalia.getConfig("keyring_provider") or DEFAULT_KEYRING_PROVIDER
  local signature = service .. "\0" .. provider

  if keyringSignature ~= signature then
    keyringSignature = signature
    keyringKey = nil
    keyringLookupFailedAt = nil
  end

  if keyringKey ~= nil then
    return keyringKey
  end

  local failedAt = keyringLookupFailedAt
  local canRetry = failedAt == nil or os.time() - failedAt >= KEYRING_RETRY_SECONDS
  if not keyringLookupPending and canRetry then
    keyringLookupPending = true
    local accepted = noctalia.runAsync(
      { "secret-tool", "lookup", "service", service, "provider", provider },
      function(result)
        keyringLookupPending = false
        if keyringSignature ~= signature then
          return
        end
        local value = ""
        if result.exitCode == 0 and not result.timedOut then
          value = noctalia.string.trim(result.stdout or "")
        end
        if value ~= "" then
          keyringKey = value
          keyringLookupFailedAt = nil
          notifyRefresh()
          fetchUsage(true)
        else
          keyringLookupFailedAt = os.time()
          noctalia.log("deepseek_usage: failed to read API key from the system keyring")
        end
      end,
      5000
    )
    if not accepted then
      keyringLookupPending = false
      keyringLookupFailedAt = os.time()
    end
  end

  return ""
end

local function mainCurrency(): string
  return noctalia.getConfig("main_currency") or "USD"
end

local function lowBalanceThreshold(): number
  return tonumber(noctalia.getConfig("low_balance_threshold")) or DEFAULT_LOW_BALANCE_THRESHOLD
end

local function refreshMinutes(): number
  return tonumber(noctalia.getConfig("refresh_minutes")) or DEFAULT_REFRESH_MINUTES
end

-- ── Wallet + balance helpers ─────────────────────────────────────────────────

-- Sort wallets by total_balance descending; entries without a numeric
-- total_balance are dropped. Returns { { currency, total_balance } }.
local function sortWalletsByBalance(balanceInfos: any): { Wallet }
  local wallets: { Wallet } = {}
  if type(balanceInfos) ~= "table" then
    return wallets
  end
  for _, info in ipairs(balanceInfos) do
    if type(info) == "table" then
      local total = tonumber(info.total_balance)
      if total ~= nil then
        table.insert(wallets, {
          currency = info.currency or "USD",
          total_balance = total,
        })
      end
    end
  end
  table.sort(wallets, function(a, b)
    return a.total_balance > b.total_balance
  end)
  return wallets
end

local function formatBalance(balance: number?, currency: string?): string
  if balance == nil then
    return "--.--"
  end
  local curr = currency or "USD"
  local symbol = CURRENCY_SYMBOLS[curr]
  if symbol then
    return string.format("%s%.2f", symbol, balance)
  else
    return string.format("%.2f %s", balance, curr)
  end
end

-- ── Widget presentation (text + tooltip rows) ─────────────────────────────────

-- Everything the bar widget needs to render in one snapshot, so the widget entry
-- holds no branching of its own.
local function widgetView(): WidgetView
  local state = stateStore.usage()
  local view: WidgetView = {
    balanceText = "",
    tooltipRows = {},
    textColor = nil,
  }

  if apiKey() == "" then
    view.balanceText = noctalia.tr("widget.no_key")
    view.tooltipRows = {
      { key = noctalia.tr("tooltip.status"), value = noctalia.tr("status.unconfigured") },
      { key = noctalia.tr("tooltip.action"), value = noctalia.tr("tooltip.click_to_configure") },
    }
    return view
  end

  if state.isFetching and state.balance == nil then
    view.balanceText = noctalia.tr("widget.loading")
    return view
  end

  if state.errorMsg and state.balance == nil then
    view.balanceText = noctalia.tr("widget.error")
    view.textColor = noctalia.getColor("error")
    view.tooltipRows = {
      { key = noctalia.tr("tooltip.status"), value = state.errorMsg },
    }
    return view
  end

  view.balanceText = formatBalance(state.balance, state.currency)

  if state.balance ~= nil and state.balance < lowBalanceThreshold() then
    view.textColor = noctalia.getColor("error")
  end

  table.insert(view.tooltipRows, { key = noctalia.tr("tooltip.balance"), value = `{view.balanceText} {state.currency}` })

  for _, wallet in ipairs(state.wallets or {}) do
    table.insert(view.tooltipRows, {
      key = noctalia.tr("tooltip.other_balance"),
      value = `{formatBalance(wallet.total_balance, wallet.currency)} {wallet.currency}`,
    })
  end

  table.insert(view.tooltipRows, { key = noctalia.tr("tooltip.last_updated"), value = state.lastUpdated or noctalia.tr("status.never") })
  table.insert(view.tooltipRows, { key = noctalia.tr("tooltip.status"), value = state.errorMsg or noctalia.tr("status.ok") })

  return view
end

-- ── Fetching ──────────────────────────────────────────────────────────────────

local fetchInProgress = false
-- Timestamp (unix seconds) of the last fetch attempt. The next automatic update
-- of `state.usages` is due at `lastFetchAt + refreshMinutes() * 60`, so a change
-- of `refresh_minutes` in the config takes effect on the very next tick.
-- `nil` means "never fetched yet" and is treated as due immediately.
local lastFetchAt: number? = nil

local function failFetch(message: string)
  fetchInProgress = false
  stateStore.updateUsage({
    isFetching = false,
    errorMsg = message,
  })
  notifyRefresh()
end

local function applySummary(parsed: any)
  local wallets = sortWalletsByBalance(parsed.balance_infos)
  local primaryCurrency = mainCurrency()
  local primaryWallet: Wallet? = nil

  for i, wallet in ipairs(wallets) do
    if wallet.currency == primaryCurrency then
      primaryWallet = wallet
      table.remove(wallets, i)
      break
    end
  end

  local currency = primaryCurrency
  local sampledBalance: number
  if primaryWallet then
    currency = primaryWallet.currency
    sampledBalance = primaryWallet.total_balance
  else
    sampledBalance = 0
  end

  fetchInProgress = false
  stateStore.updateUsage({
    wallets = wallets,
    currency = currency,
    balance = sampledBalance,
    lastUpdated = noctalia.formatTime("%H:%M:%S", os.time()),
    isFetching = false,
  }, { "errorMsg" })
  notifyRefresh()
end

local function handleResponse(res: HttpResponse)
  if not res.ok then
    failFetch(string.format("HTTP Transport Error (%d)", res.status))
    return
  end

  if res.status ~= 200 then
    local message = string.format("API Error (%d)", res.status)
    if res.status == 401 then
      message = noctalia.tr("error.invalid_key")
    end
    failFetch(message)
    return
  end

  local parsed = noctalia.json.decode(res.body)
  if not parsed or type(parsed) ~= "table" then
    failFetch(noctalia.tr("error.parse_failed"))
    return
  end

  applySummary(parsed)
end

-- Fetch the user summary and broadcast the result to every entry.
-- Unless `force` is set, the request is skipped while the next scheduled
-- refresh (`lastFetchAt + refresh_minutes`) is still in the future.
fetchUsage = function(force: boolean?)
  if fetchInProgress then
    return
  end

  if not force and lastFetchAt ~= nil and os.time() < lastFetchAt + refreshMinutes() * 60 then
    return
  end

  local key = apiKey()
  if key == "" then
    failFetch(noctalia.tr("status.unconfigured"))
    return
  end

  lastFetchAt = os.time()
  fetchInProgress = true
  stateStore.updateUsage({ isFetching = true })
  notifyRefresh()

  local accepted = noctalia.http({
    url = "https://api.deepseek.com/user/balance",
    method = "GET",
    headers = {
      "Authorization: Bearer " .. key,
      "Accept: application/json",
    },
  }, handleResponse)

  if not accepted then
    failFetch("HTTP Transport Error (0)")
  end
end

-- ── Entry-point glue ──────────────────────────────────────────────────────────

-- Widget: open the panel for this plugin.
local function togglePanel()
  noctalia.togglePanel("trixden/deepseek_bar:panel")
end

-- Panel: ask the widget to refresh on the next tick.
local function requestRefresh()
  noctalia.state.set("deepseek.refresh_requested", true)
end

-- Panel: close the panel.
local function closePanel()
  panel.close()
end

-- Panel: open the plugin settings.
local function openSettings()
  noctalia.openSettings()
end


return {
  -- shared state (read-only view; mutate only through state.luau)
  state = currentState,
  setState = stateStore.setState,

  -- configuration
  apiKey = apiKey,
  mainCurrency = mainCurrency,

  -- formatting + views
  formatBalance = formatBalance,
  widgetView = widgetView,

  -- fetching + synchronization
  fetchUsage = fetchUsage,
  onRefresh = onRefresh,

  -- entry-point glue
  togglePanel = togglePanel,
  requestRefresh = requestRefresh,
  closePanel = closePanel,
  openSettings = openSettings,
}
