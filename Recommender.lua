-- Recommender.lua
-- Scoring algorithm: BaseGPH × MarketMod × RecencyMod × MoodMatch
-- Produces a ranked top-3 list of method recommendations.

local GA = GoldAdvisor

-- ── Recency modifier ──────────────────────────────────────────────────────────

-- Returns 1.0 normally, or RECENCY_MOD_BOOST if method hasn't been run
-- in RECENCY_DAYS_THRESHOLD days. Encourages variety.
function GA:GetRecencyMod(method)
    local stats = GoldAdvisorDB.methodStats[method]
    if not stats or stats.lastRun == 0 then
        return GA.RECENCY_MOD_BOOST   -- no history = treat as "fresh"
    end

    local daysSince = (time() - stats.lastRun) / 86400
    if daysSince >= GA.RECENCY_DAYS_THRESHOLD then
        return GA.RECENCY_MOD_BOOST
    end
    return 1.0
end

-- ── Score a single method ─────────────────────────────────────────────────────

function GA:ScoreMethod(method, mood)
    local stats   = GoldAdvisorDB.methodStats[method]
    local baseGPH = (stats and stats.avgGPH and stats.avgGPH > 0)
                    and stats.avgGPH
                    or (GoldAdvisorDB.settings.communityGPHDefaults[method]
                        or GA.CommunityGPHDefaults[method]
                        or 50000)

    local marketMod  = GA:GetAggregateMarketMod(method)
    local recencyMod = GA:GetRecencyMod(method)
    local moodMap    = GA.MOOD_METHOD_MAP[mood] or GA.MOOD_METHOD_MAP["mindless"]
    local moodMatch  = moodMap[method] or 0.5

    return baseGPH * marketMod * recencyMod * moodMatch
end

-- ── Score breakdown (for "Why this?" tooltip) ─────────────────────────────────

function GA:GetScoreBreakdown(method, mood)
    local stats   = GoldAdvisorDB.methodStats[method]
    local hasData = stats and stats.sessions and stats.sessions > 0

    local baseGPH = hasData
                    and stats.avgGPH
                    or (GoldAdvisorDB.settings.communityGPHDefaults[method]
                        or GA.CommunityGPHDefaults[method]
                        or 50000)

    local marketMod  = GA:GetAggregateMarketMod(method)
    local recencyMod = GA:GetRecencyMod(method)
    local moodMap    = GA.MOOD_METHOD_MAP[mood] or GA.MOOD_METHOD_MAP["mindless"]
    local moodMatch  = moodMap[method] or 0.5
    local score      = baseGPH * marketMod * recencyMod * moodMatch

    return {
        score       = score,
        baseGPH     = baseGPH,
        hasPersonal = hasData,
        marketMod   = marketMod,
        marketLabel = GA:GetMarketLabel(method),
        recencyMod  = recencyMod,
        moodMatch   = moodMatch,
    }
end

-- ── "Why this?" text ─────────────────────────────────────────────────────────

function GA:GetWhyText(method, mood)
    local b = GA:GetScoreBreakdown(method, mood)
    local lines = {}

    -- Base GPH source
    if b.hasPersonal then
        table.insert(lines, string.format("Your avg GPH: %s", GA:FormatCopper(b.baseGPH)))
    else
        table.insert(lines, string.format("Community estimate: %s/hr", GA:FormatCopper(b.baseGPH)))
    end

    -- Market signal
    local mktStr
    if b.marketLabel == "Hot" then
        mktStr = "Market is Hot (+25% bonus)"
    elseif b.marketLabel == "Slow" then
        mktStr = "Market is Slow (-20% penalty)"
    else
        mktStr = "Market is Normal (no adjustment)"
    end
    table.insert(lines, mktStr)

    -- Recency
    if b.recencyMod > 1.0 then
        table.insert(lines, "Freshness bonus: you haven't run this in 3+ days")
    end

    -- Mood match
    if b.moodMatch >= 1.0 then
        table.insert(lines, "Great fit for your current mood")
    elseif b.moodMatch >= 0.7 then
        table.insert(lines, "Decent fit for your current mood")
    else
        table.insert(lines, "Off-mood — score penalized")
    end

    return table.concat(lines, "\n")
end

-- ── Get top-3 recommendations ─────────────────────────────────────────────────

function GA:GetRecommendations(mood)
    mood = mood or GA:GetSetting("defaultMood") or "mindless"

    local scored = {}
    for _, method in ipairs(GA.Methods) do
        local breakdown = GA:GetScoreBreakdown(method, mood)
        table.insert(scored, {
            method      = method,
            label       = GA.MethodLabels[method],
            score       = breakdown.score,
            estimatedGPH = breakdown.baseGPH * breakdown.marketMod * breakdown.recencyMod,
            marketLabel = breakdown.marketLabel,
            breakdown   = breakdown,
        })
    end

    table.sort(scored, function(a, b) return a.score > b.score end)

    -- Return top 3
    return { scored[1], scored[2], scored[3] }
end
