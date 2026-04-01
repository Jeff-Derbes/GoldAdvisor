-- Market.lua
-- Auctionator (primary) and TSM (optional) price integration.
-- Calculates per-method market modifiers and human-readable labels.

local GA = GoldAdvisor

-- Item link cache: itemID → itemLink (resolved once, reused)
local itemLinkCache = {}

local function GetItemLink(itemID)
    if itemLinkCache[itemID] then return itemLinkCache[itemID] end
    local link = select(2, GetItemInfo(itemID))
    if link then
        itemLinkCache[itemID] = link
    end
    return link
end

-- ── Auctionator ───────────────────────────────────────────────────────────────

local function GetAuctionatorPrice(itemLink)
    if not GA.hasAuctionator then return nil end
    return Auctionator.API.v1.GetAuctionPriceByItemLink("GoldAdvisor", itemLink)
end

local function GetAuctionatorHistoryAvg(itemLink, days)
    if not GA.hasAuctionator then return nil end
    if not Auctionator.API.v1.GetPriceHistoryByItemLink then return nil end

    local history = Auctionator.API.v1.GetPriceHistoryByItemLink("GoldAdvisor", itemLink)
    if not history or #history == 0 then return nil end

    local cutoff = time() - (days * 86400)
    local sum, count = 0, 0
    for _, entry in ipairs(history) do
        if entry.time >= cutoff then
            sum   = sum + entry.price
            count = count + 1
        end
    end
    return count > 0 and math.floor(sum / count) or nil
end

-- ── TSM (optional) ────────────────────────────────────────────────────────────

local function GetTSMRegionAvg(itemID)
    if not GA.hasTSM then return nil end
    local itemString = "i:" .. itemID
    return TSM_API.GetCustomPriceValue("dbregionmarketavg", itemString)
end

-- ── Per-item modifier ─────────────────────────────────────────────────────────

-- Returns a raw ratio: (current / 14d avg). nil if no data.
local function GetItemMarketRatio(itemID)
    local link = GetItemLink(itemID)
    if not link then return nil end

    local current = GetAuctionatorPrice(link)
    if not current then
        -- Try TSM current price as fallback
        if GA.hasTSM then
            current = TSM_API.GetCustomPriceValue("dbmarket", "i:" .. itemID)
        end
    end

    local avg = GetAuctionatorHistoryAvg(link, GA.MARKET_HISTORY_DAYS)
    if not avg and GA.hasTSM then
        avg = GetTSMRegionAvg(itemID)
    end

    if not current or not avg or avg == 0 then return nil end
    return current / avg
end

-- ── Aggregate method modifier ─────────────────────────────────────────────────

-- Returns the average market ratio across a method's signal items.
-- Falls back to 1.0 (normal) if no data is available.
function GA:GetAggregateMarketMod(method)
    local items = GA.SignalItems[method]
    if not items or #items == 0 then return 1.0 end

    local sum, count = 0, 0
    for _, itemID in ipairs(items) do
        local ratio = GetItemMarketRatio(itemID)
        if ratio then
            sum   = sum + ratio
            count = count + 1
        end
    end

    if count == 0 then return 1.0 end
    local avgRatio = sum / count

    local hot  = GA.MARKET_HOT_THRESHOLD
    local slow = GA.MARKET_SLOW_THRESHOLD   -- negative value, e.g. -0.15

    if (avgRatio - 1) >= hot then
        return GA.MarketMods.hot
    elseif (avgRatio - 1) <= slow then
        return GA.MarketMods.slow
    else
        return GA.MarketMods.normal
    end
end

-- ── Market label ──────────────────────────────────────────────────────────────

-- Returns a display string: "Hot", "Normal", or "Slow".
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

-- ── Market badge text (with color codes) ─────────────────────────────────────

function GA:GetMarketBadge(method)
    local label = GA:GetMarketLabel(method)
    if label == "Hot" then
        return "|cffFF4500Hot|r"      -- orange-red
    elseif label == "Slow" then
        return "|cff6699CCSlow|r"     -- muted blue
    else
        return "|cff66CC66Normal|r"   -- green
    end
end
