--!nonstrict
-- DeepSeek Usage — shared state.
--
-- Single source of truth for every entry that requires this module. The state is
-- also published to `deepseek.state` so the panel and the widget converge even if
-- they live in different script runtimes (e.g. the panel is opened while the
-- widget's runtime is reloading).

export type Wallet = { currency: string, total_balance: number }

export type Usage = {
  balance: number?,
  currency: string,
  wallets: { Wallet },
  lastUpdated: string?,
  errorMsg: string?,
  isFetching: boolean,
}

export type Peaks = {
  is_peak_now: boolean,
  until_change: number,
  peak_timeline: { boolean },
}

export type State = {
  usages: Usage,
  peaks: Peaks,
}

local STATE_KEY = "deepseek.state"

local function newUsage(): Usage
  return {
    balance = nil,
    currency = "USD",
    wallets = {},
    lastUpdated = nil,
    errorMsg = nil,
    isFetching = false,
  }
end

local function newPeaks(): Peaks
  return {
    is_peak_now = false,
    until_change = 0,
    peak_timeline = {},
  }
end

local function newState(): State
  return {
    usages = newUsage(),
    peaks = newPeaks(),
  }
end

local function isStateShape(value: any): boolean
  return type(value) == "table" and type(value.usages) == "table"
end

-- Accepts both the current shape (`{ usages = ... }`) and the legacy flat shape
-- (a bare usage table) that may still be published by an older runtime.
local function normalize(value: any): State?
  if not isStateShape(value) then
    if type(value) == "table" and (value.balance ~= nil or value.wallets ~= nil or value.currency ~= nil) then
      return { usages = value, peaks = newPeaks() }
    end
    return nil
  end
  if type(value.peaks) ~= "table" then
    return { usages = value.usages, peaks = newPeaks() }
  end
  return value
end

local function loadPublished(): State?
  return normalize(noctalia.state.get(STATE_KEY))
end

local state: State = loadPublished() or newState()

local function copyUsage(target: Usage, source: Usage)
  target.balance = source.balance
  target.currency = source.currency or "USD"
  target.wallets = source.wallets or {}
  target.lastUpdated = source.lastUpdated
  target.errorMsg = source.errorMsg
  target.isFetching = source.isFetching == true
end

local function copyPeaks(target: Peaks, source: any)
  if type(source) ~= "table" then
    return
  end
  target.is_peak_now = source.is_peak_now == true
  target.until_change = tonumber(source.until_change) or 0
  local timeline: { boolean } = {}
  if type(source.peak_timeline) == "table" then
    for index, value in ipairs(source.peak_timeline) do
      timeline[index] = value == true
    end
  end
  target.peak_timeline = timeline
end

local function publish()
  -- Publish the latest snapshot without touching other keys of the shared state.
  noctalia.state.set(STATE_KEY, {
    usages = {
      balance = state.usages.balance,
      currency = state.usages.currency,
      wallets = state.usages.wallets,
      lastUpdated = state.usages.lastUpdated,
      errorMsg = state.usages.errorMsg,
      isFetching = state.usages.isFetching,
    },
    peaks = {
      is_peak_now = state.peaks.is_peak_now,
      until_change = state.peaks.until_change,
      peak_timeline = state.peaks.peak_timeline,
    },
  })
end

-- Patch the `usages` field in place and broadcast the result. A patch is a
-- partial `Usage`: only the keys it carries are overwritten. Table literals
-- drop `nil` entries, so optional fields are cleared via `clear`.
local function updateUsage(patch: { [string]: any }, clear: { string }?): Usage
  for key, value in pairs(patch) do
    (state.usages :: any)[key] = value
  end
  if clear then
    for _, key in ipairs(clear) do
      (state.usages :: any)[key] = nil
    end
  end
  publish()
  return state.usages
end

-- Patch the `peaks` field in place and broadcast the result.
local function updatePeaks(patch: { [string]: any }): Peaks
  for key, value in pairs(patch) do
    (state.peaks :: any)[key] = value
  end
  publish()
  return state.peaks
end

-- Adopt a snapshot published by another runtime.
local function setState(value: any): boolean
  local normalized = normalize(value)
  if not normalized then
    return false
  end
  copyUsage(state.usages, normalized.usages)
  copyPeaks(state.peaks, normalized.peaks)
  return true
end

local function currentState(): State
  return state
end

local function usage(): Usage
  return state.usages
end

local function peaks(): Peaks
  return state.peaks
end

return {
  -- shared state
  state = currentState,
  usage = usage,
  peaks = peaks,
  updateUsage = updateUsage,
  updatePeaks = updatePeaks,
  setState = setState,
  publish = publish,

  -- cross-runtime synchronization
  stateKey = STATE_KEY,
}
