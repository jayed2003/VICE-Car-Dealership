--!strict
-- The sales talk of car_showroom.luau. No game calls in here, so it can be tested offline.
--
-- Each customer secretly cares about one thing (speed, comfort or looks; what they say first is
-- the clue) and has a most they would pay, which rises with their interest. Praising the right
-- thing raises interest a lot, the wrong thing costs patience. At 0 patience they walk out.

local Deal = {}

export type Talk = {
    price: number, -- what you are asking now
    market: number,
    loves: number, -- 1 speed, 2 comfort, 3 looks
    keen: number,
    interest: number, -- 0..100
    patience: number,
    offer: number?, -- what they offered last, while it stands
    said: { [number]: boolean },
    pitching: boolean,
    random: () -> number,
}
export type Option = { id: string, text: string }

local CLUES = {
    "I get bored in slow cars. Does this one move?",
    "It has to get the whole family around safely.",
    "I want heads to turn when I pull up in it.",
}
local PITCHES = { "It's seriously fast", "It's safe and comfy", "Everyone will stare" }
local YES = {
    "Oh, now you're talking!",
    "That's exactly what I need to hear.",
    "Ha, I can picture it already.",
}

function Deal.money(n: number): string
    local s = string.format("%d", math.floor(math.abs(n) + 0.5))
    s = string.gsub(string.reverse(s), "(%d%d%d)", "%1,")
    s = string.gsub(string.reverse(s), "^,", "")
    return (if n < 0 then "-$" else "$") .. s
end

local function hundreds(n: number): number
    return math.floor(n / 100 + 0.5) * 100
end
Deal.hundreds = hundreds

-- Damage: health is 0 to 1 as the game counts it, and from 0.95 up a car is as good as new to its own shops.
Deal.GOOD = 0.95

-- What a car in this condition is worth, as a wreck still 40% of its market value.
function Deal.worth(market: number, health: number): number
    return if health >= Deal.GOOD then market else hundreds(market * (0.4 + 0.6 * math.max(0, health)))
end

-- What the repair costs: half of what the damage takes off the car's value.
function Deal.repair(market: number, health: number): number
    return if health >= Deal.GOOD then 0 else math.max(100, hundreds((market - Deal.worth(market, health)) / 2))
end

-- rating: your stars, 1 to 5. A well-liked showroom gets people who pay more.
function Deal.new(price: number, market: number, random: () -> number, rating: number?): Talk
    return {
        price = price,
        market = market,
        loves = math.min(3, math.floor(random() * 3) + 1),
        keen = 0.9 + random() * 0.25 + ((rating or 3) - 3) * 0.04,
        interest = 35 + random() * 25,
        patience = 4,
        offer = nil,
        said = {},
        pitching = false,
        random = random,
    }
end

function Deal.clue(t: Talk): string
    return CLUES[t.loves]
end

-- The most this customer would pay right now.
function Deal.limit(t: Talk): number
    return t.market * t.keen * (0.9 + 0.35 * t.interest / 100)
end

-- What you can say now: at most 4, one per button.
function Deal.options(t: Talk): { Option }
    local out: { Option } = {}
    if t.pitching then
        for i, text in ipairs(PITCHES) do
            if not t.said[i] then
                table.insert(out, { id = "pitch" .. i, text = text })
            end
        end
        table.insert(out, { id = "back", text = "Back" })
        return out
    end
    if t.offer ~= nil then
        table.insert(out, { id = "take", text = "Take " .. Deal.money(t.offer) })
    end
    table.insert(out, { id = "ask", text = (if t.offer ~= nil then "Stay at " else "Ask for ") .. Deal.money(t.price) })
    if not (t.said[1] and t.said[2] and t.said[3]) then
        table.insert(out, { id = "talk", text = "Talk it up" })
    end
    table.insert(out, { id = "cut", text = "Drop to " .. Deal.money(hundreds(t.price * 0.95)) })
    return out
end

-- Says one of the options. Returns "sold", "left", "talk" or "quiet" (nothing to answer), and
-- what the customer says.
function Deal.say(t: Talk, id: string): (string, string)
    if id == "talk" or id == "back" then
        t.pitching = id == "talk"
        return "quiet", ""
    end
    if id == "take" and t.offer ~= nil then
        t.price = t.offer
        return "sold", "Deal! Where do I sign?"
    end
    if id == "cut" then
        t.price = hundreds(t.price * 0.95)
        t.interest = math.min(100, t.interest + 8)
        if t.offer ~= nil and t.price <= t.offer then
            t.offer = nil -- you now ask less than they offered
        end
        return "talk", Deal.money(t.price) .. "? OK, that's a bit better."
    end
    local pitch = tonumber(string.match(id, "^pitch(%d)$"))
    if pitch ~= nil then
        t.pitching = false
        t.said[pitch] = true
        if pitch == t.loves then
            t.interest = math.min(100, t.interest + 35)
            return "talk", YES[pitch]
        end
        t.interest = math.min(100, t.interest + 4)
        t.patience -= 1
    elseif id == "ask" then
        local limit = Deal.limit(t)
        if t.price <= limit then
            return "sold", "You know what? " .. Deal.money(t.price) .. " it is. I'll take it!"
        end
        t.patience -= if t.price > limit * 1.25 then 2 else 1
        if t.patience > 0 then
            t.offer = math.min(t.price, hundreds(limit * (0.92 + t.random() * 0.06)))
            return "talk", "That's too much for me. I could do " .. Deal.money(t.offer :: number) .. "."
        end
    end
    if t.patience <= 0 then
        return "left", "You know what, forget it. I'll look somewhere else."
    end
    return "talk", "Hmm, that's not really what I care about."
end

-- The part of the customers who want a car at this price at all, 0.05 to 1: 70% at the market value,
-- everyone at a fifth below it, and hardly anyone at half as much again. A car seems worth 4% more for
-- each star of your rating above three, and 4% less for each below.
function Deal.interest(price: number, market: number, rating: number?): number
    return math.clamp(0.7 + 1.5 * (1 - price / (market * (1 + 0.04 * ((rating or 3) - 3)))), 0.05, 1)
end

-- What your partner gets this customer to pay, or nil: they usually find out what the customer cares about,
-- and go down by a tenth at most.
function Deal.partner(t: Talk): number?
    if t.random() < 0.75 then
        t.interest = math.min(100, t.interest + 35)
    end
    local limit = Deal.limit(t)
    if t.price <= limit then
        return t.price
    end
    return if limit >= t.price * 0.9 then math.floor(limit / 100) * 100 else nil
end

-- Ratings ------------------------------------------------------------------------------------------

-- The stars a customer gives you, 1 to 5. how: "sold", "left" (you talked them out of it),
-- "ignored" (nobody came) or "gone" (their car was no longer there).
function Deal.stars(how: string, price: number, market: number, waited: number): number
    if how == "ignored" then
        return 1
    elseif how == "gone" then
        return 2
    end
    local n = if how == "sold" then 5 else 2
    if price > market * 1.1 then
        n -= 1
    end
    if price > market * 1.3 then
        n -= 1
    end
    if waited > 45 then
        n -= 1
    end
    return math.clamp(n, 1, 5)
end

-- Your rating: the average of the stars kept. A new showroom counts as 3 until five people have rated it.
function Deal.rating(stars: { number }): number
    local sum, n = 0, #stars
    for _, s in ipairs(stars) do
        sum += s
    end
    local missing = math.max(0, 5 - n)
    return (sum + missing * 3) / (n + missing)
end

-- How long until the next customer, as a part of the usual time: 1.4 at one star, 0.6 at five.
function Deal.pace(rating: number): number
    return 1.6 - 0.2 * rating
end

return Deal
