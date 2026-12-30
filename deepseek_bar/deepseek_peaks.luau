-- Пиковые часы: время в PEAK_PERIODS указано в UTC (минуты от полуночи UTC).
local PEAK_PERIODS: {{from: number, to: number}} = {
  {from = 1 * 60, to = 4 * 60},
  {from = 6 * 60, to = 10 * 60},
}
-- Дни недели, в которые бывают пики (ISO: 1 = понедельник, ..., 7 = воскресенье).
local PEAK_WEEKS = {1, 2, 3, 4, 5}
local HOLYDAYS: {{m: number, d: number}} = {
  {m = 1, d = 1}, -- Новый год
  {m = 5, d = 1}, {m = 5, d = 1}, -- День труда
  {m = 10, d = 1}, {m = 10, d = 2}, {m = 10, d = 3}, -- Национальный день
}

-- ── Китайские праздники ──────────────────────────────────────────────────────
-- Цинмин, Дуаньу и Чжунцю приходятся на разные дни каждого года, поэтому их
-- даты берутся не из формулы, а из таблиц ниже (проверены по астрономическому
-- календарю с часовым поясом UTC+8, как их отмечают в Китае).

-- Цинмин (清明节) — 15° солнечной долготы, 4 или 5 апреля.
local QINGMING: {[number]: number} = {
  [2020] = 4, [2021] = 4, [2022] = 5, [2023] = 5, [2024] = 4, [2025] = 4,
  [2026] = 5, [2027] = 5, [2028] = 4, [2029] = 4, [2030] = 5, [2031] = 5,
  [2032] = 4, [2033] = 4, [2034] = 5, [2035] = 5, [2036] = 4, [2037] = 4,
  [2038] = 5, [2039] = 5, [2040] = 4, [2041] = 4, [2042] = 4, [2043] = 5,
  [2044] = 4, [2045] = 4, [2046] = 4, [2047] = 5, [2048] = 4, [2049] = 4,
  [2050] = 4,
}

-- Дуаньу (端午节) — 5-й день 5-го лунного месяца.
local DUANWU: {[number]: {number}} = {
  [2020] = {6, 25}, [2021] = {6, 14}, [2022] = {6, 3}, [2023] = {6, 22},
  [2024] = {6, 10}, [2025] = {5, 31}, [2026] = {6, 19}, [2027] = {6, 9},
  [2028] = {5, 28}, [2029] = {6, 16}, [2030] = {6, 5}, [2031] = {6, 24},
  [2032] = {6, 12}, [2033] = {6, 1}, [2034] = {7, 20}, [2035] = {6, 10},
  [2036] = {5, 30}, [2037] = {6, 18}, [2038] = {6, 7}, [2039] = {5, 27},
  [2040] = {6, 14}, [2041] = {6, 3}, [2042] = {6, 22}, [2043] = {6, 11},
  [2044] = {5, 31}, [2045] = {6, 19}, [2046] = {6, 8}, [2047] = {5, 29},
  [2048] = {6, 15}, [2049] = {6, 4}, [2050] = {6, 23},
}

-- Чжунцю (中秋节) — 15-й день 8-го лунного месяца.
local ZHONGQIU: {[number]: {number}} = {
  [2020] = {10, 1}, [2021] = {9, 21}, [2022] = {9, 10}, [2023] = {9, 29},
  [2024] = {9, 17}, [2025] = {10, 6}, [2026] = {9, 25}, [2027] = {9, 15},
  [2028] = {10, 3}, [2029] = {9, 22}, [2030] = {9, 12}, [2031] = {10, 1},
  [2032] = {9, 19}, [2033] = {10, 7}, [2034] = {10, 26}, [2035] = {9, 16},
  [2036] = {10, 4}, [2037] = {9, 24}, [2038] = {9, 13}, [2039] = {10, 2},
  [2040] = {9, 20}, [2041] = {9, 10}, [2042] = {9, 28}, [2043] = {9, 17},
  [2044] = {10, 5}, [2045] = {9, 25}, [2046] = {9, 15}, [2047] = {10, 4},
  [2048] = {9, 22}, [2049] = {9, 11}, [2050] = {9, 30},
}

-- Год, месяц и день: принимает дату в виде timestamp (в UTC), os.date-таблицы
-- или объекта с полями year/month/day.
local function partsOf(date: any): (number?, number?, number?)
  if type(date) == "number" then
    local t = os.date("!*t", date)
    return t.year, t.month, t.day
  end
  if type(date) == "table" then
    return date.year or date.y, date.month or date.m, date.day or date.d
  end
  return nil, nil, nil
end

local function dateEquals(year: number, month: number, day: number, entry: {number}): boolean
  return entry[1] == month and entry[2] == day
end

local function isQingming(date: any): boolean
  local year, month, day = partsOf(date)
  if type(year) ~= "number" or type(month) ~= "number" or type(day) ~= "number" then
    return false
  end
  return month == 4 and day == QINGMING[year]
end

local function isDuanwu(date: any): boolean
  local year, month, day = partsOf(date)
  if type(year) ~= "number" or type(month) ~= "number" or type(day) ~= "number" then
    return false
  end
  local entry = DUANWU[year]
  return entry ~= nil and dateEquals(year, month, day, entry)
end

local function isZhongqiu(date: any): boolean
  local year, month, day = partsOf(date)
  if type(year) ~= "number" or type(month) ~= "number" or type(day) ~= "number" then
    return false
  end
  local entry = ZHONGQIU[year]
  return entry ~= nil and dateEquals(year, month, day, entry)
end

-- ── Пиковые часы ────────────────────────────────────────────────────────────

export type PeakInfo = {
  is_peak_now: boolean,
  until_change: number,
  peak_timeline: { boolean },
}

-- День недели по ISO: 1 = понедельник, ..., 7 = воскресенье.
-- Считается по календарным полям даты (без часового пояса), чтобы одинаково
-- работать с локальными и UTC-таблицами дат.
local function isoWeekday(date: any): number?
  local year, month, day = partsOf(date)
  if type(year) ~= "number" or type(month) ~= "number" or type(day) ~= "number" then
    return nil
  end
  local y = month <= 2 and year - 1 or year
  local era = math.floor(y / 400)
  local yoe = y - era * 400
  local mp = (month + 9) % 12
  local doy = math.floor((153 * mp + 2) / 5) + day - 1
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  local days = era * 146097 + doe - 719468 -- дней с 1970-01-01 (четверг)
  return (days + 3) % 7 + 1
end

local PEAK_WEEK_SET: { [number]: boolean } = {}
for _, day in ipairs(PEAK_WEEKS) do
  PEAK_WEEK_SET[day] = true
end

-- Праздничный / выходной день: пика в такой день быть не может.
local function isNoPeakDay(date: any): boolean
  local year, month, day = partsOf(date)
  if type(year) ~= "number" or type(month) ~= "number" or type(day) ~= "number" then
    return true
  end
  for _, holiday in ipairs(HOLYDAYS) do
    if holiday.m == month and holiday.d == day then
      return true
    end
  end
  return isQingming(date) or isDuanwu(date) or isZhongqiu(date)
end

-- Может ли в этот день вообще быть пик.
local function isPeakDay(date: any): boolean
  if isNoPeakDay(date) then
    return false
  end
  local weekday = isoWeekday(date)
  if weekday == nil then
    return false
  end
  return PEAK_WEEK_SET[weekday] == true
end

-- Пиковый ли час `hour` (0..23) в этот день.
local function isPeakHour(hour: number, date: any): boolean
  if not isPeakDay(date) then
    return false
  end
  local minutes = hour * 60
  for _, period in ipairs(PEAK_PERIODS) do
    if minutes >= period.from and minutes < period.to then
      return true
    end
  end
  return false
end

-- Пиковые часы считаются в UTC: и время суток, и дата берутся из UTC-календаря,
-- потому что PEAK_PERIODS заданы в UTC.
local function utcParts(timestamp: number): any
  return os.date("!*t", timestamp)
end

local function isPeakAt(timestamp: number): boolean
  local date = utcParts(timestamp)
  return isPeakHour(date.hour, date)
end

-- Снимок пиковых часов на момент `now` (unix-секунды, по умолчанию сейчас).
--
-- peak_timeline — 24 часа: с (текущий час - 11) по (текущий час + 12),
-- то есть индекс 12 соответствует текущему часу.
-- until_change — секунды до ближайшей смены состояния (конец пика или начало
-- следующего пика).
local function computePeakInfo(now: number?): PeakInfo
  local nowTs = now or os.time()
  local nowDate = utcParts(nowTs)
  -- Начало текущего UTC-часа: от него отсчитывается окно таймлайна.
  local hourStart = nowTs - nowDate.min * 60 - nowDate.sec

  local timeline: { boolean } = {}
  local isPeakNow = false
  local untilChange: number? = nil

  for offset = -11, 12 do
    local isPeak = isPeakAt(hourStart + offset * 3600)
    table.insert(timeline, isPeak)
    if offset == 0 then
      isPeakNow = isPeak
    end
    if offset > 0 and untilChange == nil and isPeak ~= isPeakNow then
      untilChange = hourStart + offset * 3600 - nowTs
    end
  end

  -- Смена состояния может быть и дальше 12 часов вперёд (например, после
  -- окончания пика в 10:00 следующий пик только на следующий день в 01:00).
  if untilChange == nil then
    for offset = 13, 24 * 14 do
      if isPeakAt(hourStart + offset * 3600) ~= isPeakNow then
        untilChange = hourStart + offset * 3600 - nowTs
        break
      end
    end
  end

  return {
    is_peak_now = isPeakNow,
    until_change = untilChange or 0,
    peak_timeline = timeline,
  }
end

-- ── Иконка виджета ──────────────────────────────────────────────────────────

export type WidgetView = {
  iconPath: string,
  colorize: boolean,
}

local ICON_PEAK = "assets/deepseek-peak-logo.svg"
local ICON_WARN = "assets/deepseek-warn-logo.svg"
local ICON_DEFAULT = "assets/deepseek-logo.svg"
-- За сколько секунд до смены состояния включать «предупреждающую» иконку.
local WARN_THRESHOLD_SECONDS = 60 * 60

-- Иконка виджета по снимку пиков (state.peaks):
-- сейчас пик -> peak-logo, до смены меньше часа -> warn-logo, иначе обычный логотип.
local function widgetView(peaks: any): WidgetView
  if type(peaks) ~= "table" then
    return { iconPath = ICON_DEFAULT, colorize = true }
  end
  if peaks.is_peak_now == true then
    return { iconPath = ICON_PEAK, colorize = false }
  end
  local untilChange = peaks.until_change
  if type(untilChange) == "number" and untilChange > 0 and untilChange < WARN_THRESHOLD_SECONDS then
    return { iconPath = ICON_WARN, colorize = false }
  end
  return { iconPath = ICON_DEFAULT, colorize = true }
end

return {
  isQingming = isQingming,
  isDuanwu = isDuanwu,
  isZhongqiu = isZhongqiu,

  -- Пиковые часы.
  isPeakDay = isPeakDay,
  isPeakHour = isPeakHour,
  computePeakInfo = computePeakInfo,

  -- Представление для виджета.
  widgetView = widgetView,

  -- Внутренние данные (для проверки/расширения).
  PEAK_PERIODS = PEAK_PERIODS,
  PEAK_WEEKS = PEAK_WEEKS,
  HOLYDAYS = HOLYDAYS,
}
