-- Market.lua
-- Auctionator (primary) and TSM (optional) price integration.
-- Calculates per-method market modifiers and human-readable labels.
--
-- Price history note: Auctionator's public API (v1) exposes only three functions:
--   GetAuctionPriceByItemID, GetAuctionPriceByItemLink, MultiSearch.
-- There is NO history endpoint. We build our own rolling history via DB.RecordItemPrice
-- and DB.GetStoredPriceAvg, recording a snapshot every time we read a price.

local GA = GoldAdvisor

-- ── Auctionator ───────────────────────────────────────────────────────────────

local function GetAuctionatorPrice(itemID)
    if not GA.hasAuctionator then return nil end
    return Auctionator.API.v1.GetAuctionPriceByItemID("GoldAdvisor", itemID)
end

-- ── TSM (optional, TSMAPI global) ────────────────────────────────────────────

local function GetTSMRegionAvg(itemID)
    if not GA.hasTSM then return nil end
    local itemString = "i:" .. itemID
    return TSMAPI.GetCustomPriceValue("dbregionmarketavg", itemString)
end

-- ── Per-item market ratio ─────────────────────────────────────────────────────
-- Returns (current / 14d avg). Records a price snapshot each call.
-- Returns nil if no price data available (caller defaults to 1.0).

local function GetItemMarketRatio(itemID)
    -- Read current price
    local current = GetAuctionatorPrice(itemID)
    if not current or current <= 0 then
        -- TSM fallback for current price
        if GA.hasTSM then
            current = TSMAPI.GetCustomPriceValue("dbmarket", "i:" .. itemID)
        end
    end

    if not current or current <= 0 then return nil end

    -- Record snapshot for our rolling history
    GA:RecordItemPrice(itemID, current)

    -- Get our stored 14-day average (may be nil on first day of use)
    local avg = GA:GetStoredPriceAvg(itemID, GA.MARKET_HISTORY_DAYS)
    if not avg then
        -- TSM region avg as a one-time baseline if we have no history yet
        if GA.hasTSM then
            avg = TSMAPI.GetCustomPriceValue("dbregionmarketavg", "i:" .. itemID)
        end
    end

    if not avg or avg <= 0 then return nil end
    return current / avg
end

-- ── Aggregate method modifier ─────────────────────────────────────────────────
-- Returns the average market ratio across a method's signal items.
-- Falls back to 1.0 (Normal) if no signal items or no price data.

function GA:GetAggregateMarketMod(method)
    local items = GA.SignalItems[method]
    if not items or #items == 0 then return GA.MarketMods.normal end

    local sum, count = 0, 0
    for _, itemID in ipairs(items) do
        local ratio = GetItemMarketRatio(itemID)
        if ratio then
            sum   = sum + ratio
            count = count + 1
        end
    end

    if count == 0 then return GA.MarketMods.normal end
    local avgRatio = sum / count

    -- avgRatio is current/avg; deviation from 1.0 determines the label
    if (avgRatio - 1) >= GA.MARKET_HOT_THRESHOLD then
        return GA.MarketMods.hot
    elseif (avgRatio - 1) <= GA.MARKET_SLOW_THRESHOLD then
        return GA.MarketMods.slow
    else
        return GA.MarketMods.normal
    end
end

-- ── Market label ──────────────────────────────────────────────────────────────

function GA:GetMarketLabel(method)
    local mod = GA:GetAggregateMarketMod(method)
    if mod >= GA.MarketMods.hot then
        return "Hot"
    elseif mod <= GA.MarketMods.slow then
        return "Slow"
    else
        return "Normal"
    end
end

-- ── Market badge (with color codes) ──────────────────────────────────────────

function GA:GetMarketBadge(method)
    local label = GA:GetMarketLabel(method)
    if label == "Hot" then
        return "|cffFF4500Hot|r"
    elseif label == "Slow" then
        return "|cff6699CCSlow|r"
    else
        return "|cff66CC66Normal|r"
    end
end
