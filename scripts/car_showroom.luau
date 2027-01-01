-- VICE Car Dealership 1.0.2: buy Status Auto Imports, stock it, dress for work, clock in and sell cars to walk-ins.
-- For VISE 1.2.2 or newer (1.2.5 or newer on Tequila Native) on GTA VI 1.0.2.1. Needs lib/car_showroom_*.luau, car_showroom/*.png and VISE's own scripts/lib.
--
--   Buy it     the "Vice City Commercial" app on your phone, or the For Sale sign at the entrance
--   Office     through the upstairs door: a wardrobe and a computer
--   Computer   Car Market, Floor Manager, Dealer Desk and Shipments (lib/car_showroom_laptop.luau)
--   Shift      your cars stand on the floor and customers walk in; the showroom's own cars are
--              taken away, and are put out again after you clock out. Until then you cannot switch character; when
--              the other one of you comes by, they dress for work and serve the customers you leave waiting
--   Partner    hold right click (LT) near them: 1 puts them in charge, also while you are away; 2 sends them home
--   Shipments  ordered at the computer: up to six cars on a double-deck truck at the docks or the airport. Drive it to
--              the showroom, or hold right click near your partner and press 3 (lib/car_showroom_shipment.luau)
--   Stealing   clocked in, bring a stolen car to the drop-off: it is yours to sell, as it is or repaired
--
-- ponytail: one showroom for every save game (scripts/.data/car_showroom.json). VISE's per-save
-- storage reports itself inactive under LMB; move to vise.gameui.save_set when that works.

local Cars = require("car_showroom_cars")
local Deal = require("car_showroom_deal")
local Game = require("car_showroom_game")
local GameUI = require("game_ui")
local Places = require("car_showroom_places")
local UI = require("ui_kit")
local World = require("world_helpers")

local NAME = "Status Auto"
local AGENCY = "Vice City Commercial"
local SHOWROOM_PRICE = 60000 -- more than BuckMe's first tier ($15,000) can hold
local SELL_BACK = 0.8 -- what the agency pays for the showroom, as a part of that
local WHOLESALE = 0.8 -- what a car costs you, as a part of its market value
local MAX_CARS = 30 -- VISE keeps at most 1,024 values for a script
local ARRIVE_MIN, ARRIVE_MAX = 15, 35 -- seconds between customers at three stars
local WAIT_FOR_YOU = 90 -- seconds a customer waits for you
local OPEN_AT, CLOSE_AT = 120, 250 -- metres from the showroom: cars out, cars in
local SETTLE = 2 -- seconds the building has been there before its cars are touched: the game is still loading them
local OWN_NUMBER = 0x8966D371 - 2 ^ 32 -- the version it remembers for a car it keeps for you, 0 on any other seen so far
local FADE_DOOR, FADE_CAR = 0.35, 0.8 -- seconds: the screen at the office door, and what you came in once it is stored
local PAINT = { 0xFDB508CB, 0x96853611, 0x5A3D8325, 0x32A87BF6 } -- where a car keeps its colours
local SIT_AT_DESK = 0x05F5805C -- sit_officechair_atdesk_laptop; the ..._computer one does not play at this desk
-- INPUT_SHOW_SWITCH_CHARACTER (hold D-pad right), INPUT_SWITCH_CHARACTER (then RB) and INPUT_SWITCH_CHARACTER_ALT
local SWITCHING = { 0xF72F6DE8, 0x970EED9E, 0x4CB3BBDF }
local MAP_ONLY = 0xE0CD6518 -- a blip modifier of the game: pause map, minimap and legend, never in the world
local MARKER_SIZE = 1.3 -- the map marker, 1 is as big as the game's own
local WARDROBE = "prop_am_drawers_unit_02b"
local SIGN = "prop_am_sign_homeforsale_01a"

local CARS = Cars.dealer
local CAR = {}
local BY_HASH = {} -- those taken at the drop-off, by what the game calls the model
for _, list in ipairs({ Cars.dealer, Cars.street }) do
    for _, c in ipairs(list) do
        CAR[c[1]] = { model = c[1], name = c[2], market = c[3], cost = Deal.hundreds(c[3] * WHOLESALE) }
        if c[4] ~= false then
            BY_HASH[vise.mm3_64(c[1])] = CAR[c[1]]
        end
    end
end

local PEOPLE = {
    "a_f_m_aa_corporate_formal_mixed_high_00", "a_m_m_aa_corporate_formal_mixed_high_00",
    "a_f_x_aa_daywear_casual_mixed_mid_00", "a_m_x_aa_daywear_casual_mixed_mid_00",
    "a_f_x_aa_daywearelegant_mixed_mixed_high_00", "a_m_x_aa_daywearelegant_mixed_mixed_high_00",
    "a_f_x_aa_daywearcountryclubcasual_mixed_mixed_high_00", "a_m_x_aa_daywearcountryclubcasual_mixed_mixed_high_00",
    "a_f_x_aa_shopping_mixed_mixed_high_00", "a_m_x_aa_shopping_mixed_mixed_high_00",
    "a_f_x_aa_genpop_casual_mixed_mid_00", "a_m_x_aa_genpop_casual_mixed_mid_00",
    "a_f_x_aa_entrepreneurbohemian_casual_mixed_mid_00", "a_m_x_aa_entrepreneurbohemian_casual_mixed_mid_00",
    "a_f_x_aa_localdaywear_casual_mixed_mid_00", "a_m_x_aa_localdaywear_casual_mixed_mid_00",
    "a_m_x_aa_househusbands_casual_mixed_high_00", "a_f_o_aa_genpopretireecasual_mixed_mixed_mid_00",
    "a_m_o_aa_genpopretireecasual_mixed_mixed_mid_00", "a_m_x_aa_golfer_sport_mixed_mid_00",
}

local NOBODY = string.rep("\0", 16)
local NO_ITEM = "0x0000000000000000"
local money = Deal.money

-- What is kept between sessions. cars: { m = model, c = what you paid, p = your price, spot = where it
-- stands, or nil }, and of a stolen one also hot = true, k = its condition in percent if damaged, paint. owed: money
-- your bank has not taken yet. stars: the last 20 ratings. normal: the clothes each of you had on before the dealership
-- outfit. lent: the ped model of the partner still in it. gone: "model|x|y|z", where a car was taken in. ship: the
-- shipment on its way, see lib/car_showroom_shipment.luau.
local S = vise.storage.get("showroom") or {}
for k, v in pairs({ owned = false, cars = {}, sold = 0, profit = 0, takings = 0, owed = 0, stars = {}, sales = {}, normal = {}, gone = {} }) do
    if S[k] == nil then
        S[k] = v
    end
end

-- While the showroom is run: { on = you are clocked in, manager = the name of your partner in charge, or nil,
-- cars = { [spot] = { e, t, frozen } }, taken = how many of the showroom's own were taken away, open = cars are
-- out, next = seconds to the next customer, model = who you are, sold, profit }, and for the search: home = the building's interior, seen = cars dealt with, at, spot }
local shift = nil
local trip = nil -- going through the office door
local shade = 0 -- how dark the screen is because of that, 0 to 1
local pinned = {} -- interiors kept loaded
local dress = nil -- clothes being put on
local excused = {} -- ped models whose outfit this game would not load
local dressed -- (ped), under Clothes
local customers = {}
local helper = nil -- your partner at work: { e, who, c = the customer they serve }, walking as customers do
local helper_wait, lent_wait = 0, 0
local leaver = nil -- your partner on the way out: { e, who, all }, walking as customers do
local panel = nil -- what you can ask your partner right now: { { key, pad, text, fn } }
local bringing = nil -- what you came in is being stored: { e, all = what goes with it, done(gone), t, out }
local stopped, told, looked = nil, nil, nil -- the car you were already asked about here, the one you were told the way for, the one last looked at
local drop_blip, drop_wait, gone_wait, staff_wait = nil, 0, 0, 0
local talk = nil -- the customer you are talking to
local jobs = {} -- cars, people and things being made, one at a time
local clearing = {} -- cars when the floor closes: they go one a tick
-- The showroom's own cars that were taken away: { m = model, x, y, z, h, e = the one put out again }, and wait = seconds
-- until they are put out, once a visit.
local stock = {}
local me = NOBODY -- your ped, this tick
local prompts = {} -- by name
local things = {} -- the wardrobe and the sign: { e } or "coming"
local sitting = nil -- seconds until the computer opens, or 0 while it is open
local blip = nil
local pay_wait = 0
local laptop, shipment

-- Small helpers ----------------------------------------------------------------------------------

local function log(text)
    vise.log("car_showroom: " .. text)
end

local complained = {}
local function nat(name, sig, ...)
    local r = table.pack(pcall(vise.native.call, name, sig, ...))
    if r[1] then
        return table.unpack(r, 2, r.n)
    end
    if not complained[name] then
        complained[name] = true
        log(name .. " failed: " .. tostring(r[2]))
    end
    return nil
end

-- Never raises: an error in the tick handler would switch the whole mod off.
local function save()
    local ok, done = pcall(vise.storage.set, "showroom", S)
    if not (ok and done) then
        log("could not save the showroom: " .. tostring(done))
    end
end

local function say(title, body)
    if not GameUI.notice("card", title, body) then
        GameUI.hint(title, body)
    end
end

local function line(text)
    if text ~= "" then
        pcall(vise.subtitle.show, text, 5000)
    end
end

local function alive(e)
    return e ~= nil and vise.native.handle_valid(e) and nat("ENTITY::DOES_ENTITY_EXIST", "h->b", e) == true
end

local function where(e)
    return nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
end

local function delete(e)
    if alive(e) then
        nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", e, true, true)
        nat("ENTITY::DELETE_ENTITY", "buf->", buffer.fromstring(e))
    end
end

local function apart(x1, y1, x2, y2)
    return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end

-- How far you are from a place (huge when it cannot be read).
local function from_me(p)
    local x, y, z = where(me)
    return if x == nil then math.huge else math.sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2 + (z - p.z) ^ 2)
end

local function between(a, b)
    return a + math.random() * (b - a)
end

-- What customers find a car of yours worth: less when you stored it damaged.
local function worth(car)
    return Deal.worth(CAR[car.m].market, (car.k or 100) / 100)
end

-- Money ------------------------------------------------------------------------------------------

-- Takes a payment from your bank, whole or not at all.
local function pay(amount)
    local got = nat("VISE::_BANK_DEBIT", "i64->i64", amount)
    if got == amount then
        return true
    end
    say(NAME, if got == 0 then "Your bank account doesn't hold " .. money(amount) .. "."
        else "The bank is busy. Try again in a few seconds.")
    return false
end

-- Money for you is written down first and paid into your bank from here, so none is lost when the
-- bank is busy, or full: BuckMe has a limit for each tier, and what is over it waits for room.
local told_full = false
local function pay_out(dt)
    pay_wait -= dt
    if S.owed <= 0 or pay_wait > 0 then
        return
    end
    pay_wait = 2
    local got = nat("VISE::_BANK_CREDIT", "i64->i64", S.owed)
    if type(got) == "number" and got > 0 then
        S.owed -= got
        told_full = false
        save()
    elseif got == 0 and not told_full then
        told_full = true
        say(NAME, "Your bank is full. " .. money(S.owed) .. " will be paid in when there is room.")
    end
end

-- Making cars, people and things -------------------------------------------------------------------

local OBJECT = "VISE::_CREATE_OBJECT_TRACKED"

-- kind: the tracked create call. done(entity) once it is there, or done(nil).
local function make(kind, model, x, y, z, h, done)
    table.insert(jobs, { kind = kind, model = model, x = x, y = y, z = z, h = h, done = done, t = 0 })
end

-- A model's name, or already what the game calls it.
local function key_of(model)
    return if string.sub(model, 1, 2) == "0x" then model else vise.mm3_64(model)
end

local function step_jobs(dt)
    local j = jobs[1]
    if j == nil then
        return
    end
    j.t += dt
    local entity, over = nil, j.t > 25
    if j.req == nil then
        local hash = key_of(j.model)
        if nat("STREAMING::HAS_MODEL_LOADED", "u64->b", hash) then
            j.req = (if j.kind == OBJECT then nat(j.kind, "u64,v3,b->u32", hash, j.x, j.y, j.z, false)
                else nat(j.kind, "u64,v3,f32->u32", hash, j.x, j.y, j.z, j.h)) or 0
            over = j.req == 0
        elseif not over then
            nat("STREAMING::REQUEST_MODEL", "u64->", hash)
        end
    else
        local state, e = nat("VISE::_CREATE_RESULT", "u32->i32,h", j.req)
        entity = if state == 2 then e else nil
        over = over or state ~= 1
    end
    if not over then
        return
    end
    table.remove(jobs, 1)
    if j.req ~= nil and j.req ~= 0 then
        nat("VISE::_CREATE_RELEASE", "u32->", j.req)
    end
    nat("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", key_of(j.model))
    if entity ~= nil then
        nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", entity, true) -- they can arrive hidden
        nat("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", entity, 255, false)
        nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", entity, true, true)
        if j.kind == OBJECT then
            nat("ENTITY::SET_ENTITY_HEADING", "h,f32->", entity, j.h)
            nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, true)
        end
    else
        log("the game did not make " .. j.model)
    end
    j.done(entity)
end

-- Your cars --------------------------------------------------------------------------------------

local function on_spot(i)
    for _, car in ipairs(S.cars) do
        if i ~= nil and car.spot == i then
            return car
        end
    end
    return nil
end

-- A car's colours as "FDB508CB ...", in the order of PAINT; 0 is none.
local function paint_of(e)
    local out = {}
    for i, slot in ipairs(PAINT) do
        out[i] = string.format("%08X", (nat("VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE", "h,u32->i32", e, slot) or 0) % 2 ^ 32)
    end
    return table.concat(out, " ")
end

local function paint(e, colours)
    local now = string.split(paint_of(e), " ")
    for i, item in ipairs(string.split(colours, " ")) do
        if item ~= now[i] and item ~= "00000000" and item ~= "FFFFFFFF" then
            if now[i] ~= "00000000" and now[i] ~= "FFFFFFFF" then
                nat("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE", "h,u32->", e, tonumber(now[i], 16))
            end
            nat("VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32->", e, tonumber(item, 16))
        end
    end
end

local function put_car(i)
    local mine, spot, car = shift, Places.spots[i], on_spot(i)
    if mine == nil or car == nil then
        return
    end
    make("VISE::_CREATE_VEHICLE_TRACKED", car.m, spot.x, spot.y, spot.z + 0.3, spot.h, function(e)
        if shift ~= mine or not mine.open or on_spot(i) ~= car then
            delete(e)
        elseif e == nil then
            say(NAME, "The " .. CAR[car.m].name .. " could not be put out. It is still yours.")
        else
            nat("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", e, true, 0, false)
            nat("VEHICLE::SET_VEHICLE_DIRT_LEVEL", "h,f32->", e, 0)
            nat("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", e, 2)
            if car.paint ~= nil then
                paint(e, car.paint)
            end
            mine.cars[i] = { e = e, t = 0 }
            mine.seen[e] = true
        end
    end)
end

-- The showroom's own cars ------------------------------------------------------------------------

-- All at once was too much for some runners: a crash on Vodka when leaving (reported 2027-01-01).
local function step_clearing()
    local e = table.remove(clearing, 1)
    if e ~= nil then
        delete(e)
    end
end

local function interior_at(x, y, z)
    return nat("INTERIOR::GET_INTERIOR_AT_COORDS", "v3->i32", x, y, z + 0.5) or 0
end

-- The game puts cars out when the area loads and again whenever it likes, so the search goes on for as
-- long as the floor is open: the nearest car to each point of a grid over the building and its
-- forecourt, and to every display spot. Never list a whole pool instead (World.get_all_*): every
-- entity listed takes a script handle, and the game stops when they run out.
local GRID = { x = -628, y = 1402, step = 2.5, w = 52, h = 40 }

-- They are deleted, never hidden or moved out of sight: cars kept frozen under the ground crash the game itself
-- within minutes (VISE's docs/re-deep/entity-lifecycle-1.0.2.1.md, section 4), which is what 1.0.1 still did. On the
-- lot outside nothing is touched: yours and your partner's stand there. True when it took one away.
local function check_car(e)
    if e == nil or shift.seen[e] then
        return
    end
    local x, y, z = where(e)
    if x == nil or (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", e) or 0) >= 0.5 or interior_at(x, y, z) ~= shift.home then
        return -- passing by, or out on the street
    end
    local on_a_spot = false
    for _, spot in ipairs(Places.spots) do
        on_a_spot = on_a_spot or apart(x, y, spot.x, spot.y) < 2.5
    end
    if not on_a_spot and ((nat("INTERIOR::GET_ROOM_KEY_FROM_ENTITY", "h->u32", e) or 0) == 0 or from_me({ x = x, y = y, z = z }) < 8) then
        return -- on the lot, or you may be breaking into it: taken once you walk away
    end
    shift.seen[e] = true
    if Game.someones(nat, e) then
        return log(string.format("a car of yours or your partner's stays parked at %.1f, %.1f", x, y))
    end
    if not on_a_spot then -- a display spot missing from car_showroom_places.luau
        log(string.format("unlisted spot %.3f, %.3f, %.3f, %.3f", x, y, z, nat("ENTITY::GET_ENTITY_HEADING", "h->f32", e) or 0))
    end
    for i, c in ipairs(stock) do
        if apart(c.x, c.y, x, y) < 2.5 then
            table.remove(stock, i)
            break
        end
    end
    table.insert(stock, { m = nat("ENTITY::GET_ENTITY_MODEL", "h->u64", e) or "", x = x, y = y, z = z, h = nat("ENTITY::GET_ENTITY_HEADING", "h->f32", e) or 0 })
    delete(e)
    shift.taken += 1
    return true
end

-- Those put out again go when you are far away, but not one that was driven off.
local function drop_stock()
    for _, c in ipairs(stock) do
        local e = c.e
        c.e = nil
        if alive(e) then
            local x, y = where(e)
            if x ~= nil and apart(x, y, c.x, c.y) < 3 then
                table.insert(clearing, e)
            else
                nat("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(e))
            end
        end
    end
end

-- The game leaves a place empty for a long time once its car was taken (seen 2027-01-01), so with nobody at work the
-- mod puts them out again, on each visit, where the game has none.
local function tick_stock(dt)
    local away = from_me(Places.inside)
    if shift ~= nil or away > CLOSE_AT then
        drop_stock()
        stock.wait = SETTLE
    elseif stock[1] == nil or away > OPEN_AT then
        return
    elseif stock.wait ~= nil then
        stock.wait = if clearing[1] ~= nil or interior_at(Places.inside.x, Places.inside.y, Places.inside.z) == 0 then SETTLE else stock.wait - dt
        if stock.wait > 0 then
            return
        end
        stock.wait = nil
        local n = 0
        for _, c in ipairs(stock) do
            if World.get_nearest_vehicle(c, 2) == nil then
                n += 1
                make("VISE::_CREATE_VEHICLE_TRACKED", c.m, c.x, c.y, c.z + 0.3, c.h, function(e)
                    if shift ~= nil or from_me(Places.inside) > CLOSE_AT then
                        delete(e)
                    elseif e ~= nil then
                        c.e = e
                        nat("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", e, true, 0, false)
                        nat("VEHICLE::SET_VEHICLE_DIRT_LEVEL", "h,f32->", e, 0)
                    end
                end)
            end
        end
        log(n .. " of the showroom's own cars put out again, " .. #stock - n .. " were there")
    else -- should the game still put its own there, ours goes
        stock.at = (stock.at or 0) % #stock + 1
        local c = stock[stock.at]
        if c.e ~= nil and World.get_nearest_vehicle(c, 1.5, c.e) ~= nil then
            local x, y = where(c.e)
            if x ~= nil and apart(x, y, c.x, c.y) < 1.5 then
                delete(c.e)
                c.e = nil
            end
        end
    end
end

local function step_sweep()
    local s = shift
    -- what you drive or drove is yours, not the showroom's
    for _, e in ipairs({ nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false) or NOBODY,
        nat("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h") or NOBODY }) do
        s.seen[e] = true
    end
    for _ = 1, if s.open then 6 else 25 do
        local took = check_car(World.get_nearest_vehicle({ x = GRID.x + s.at % GRID.w * GRID.step,
            y = GRID.y + s.at // GRID.w * GRID.step, z = 2.7 }, 2))
        s.at += 1
        if s.at == GRID.w * GRID.h then
            s.at = 0
            if not s.open then
                s.open = true
                for i in ipairs(Places.spots) do
                    put_car(i)
                end
                return
            end
        end
        if took then
            break -- one a tick
        end
    end
    if s.open then
        s.spot = s.spot % #Places.spots + 1
        local mine = s.cars[s.spot]
        check_car(World.get_nearest_vehicle(Places.spots[s.spot], 2.5, mine and mine.e))
    end
end

-- Customers --------------------------------------------------------------------------------------

local function face(c, x, y)
    local px, py = where(c.e)
    if px ~= nil then
        nat("TASK::TASK_ACHIEVE_HEADING", "h,f32,i32->", c.e, math.atan2(px - x, y - py), 1500)
        c.settle = 1.8
    end
end

local function no_prompt(c)
    if c.prompt ~= nil then
        c.prompt:remove()
        c.prompt = nil
    end
end

-- Takes the prompt, the choices and the map dot off a customer.
local function unmark(c)
    no_prompt(c)
    if c.ui ~= nil then
        c.ui:remove()
        c.ui = nil
    end
    if c.blip ~= nil then
        GameUI.remove_blip(c.blip)
        c.blip = nil
    end
    if talk == c then
        talk = nil
    end
end

local function forget(c)
    unmark(c)
    delete(c.e)
    if c.bought ~= nil and c.bought ~= nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false) then
        delete(c.bought)
    end
    local i = table.find(customers, c)
    if i ~= nil then
        table.remove(customers, i)
    end
end

local function step(c)
    nat("TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->",
        c.e, c.goal.x, c.goal.y, c.goal.z, 1.0, NOBODY, false, 786603, -1.0)
end

local function go(c, p, arrived)
    c.state, c.t, c.tries, c.settle = "walk", 0, 0, nil
    c.goal, c.arrived = p, arrived
    c.px, c.py = where(c.e)
    step(c)
end

-- how: see Deal.stars. Returns the stars.
local function rate(how, price, market, waited)
    local n = Deal.stars(how, price, market, waited)
    table.insert(S.stars, n)
    if #S.stars > 20 then
        table.remove(S.stars, 1)
    end
    return n
end

-- They go the way they came: there is only one door.
local function leave(c, words, how)
    line(words or "")
    unmark(c)
    if how ~= nil then
        rate(how, if c.deal then c.deal.price else 0, c.market, c.waited or 0)
        save()
    end
    c.want = nil
    go(c, Places.inside, function()
        go(c, Places.outside, forget)
    end)
end

local function call_you(c)
    if shift ~= nil and shift.on then -- clocked out, they are your partner's customers
        line("Excuse me! Can I get some help with this " .. CAR[c.model].name .. "?")
    end
end

local function next_car(c)
    local i = table.remove(c.route, 1)
    if on_spot(i) == nil then
        if #c.route > 0 then
            return next_car(c)
        end
        return leave(c, c.passes and "Nice cars, but not at that price.")
    end
    local spot = Places.spots[i]
    go(c, { x = spot.fx, y = spot.fy, z = Places.inside.z }, function()
        face(c, spot.x, spot.y)
        c.t = 0
        if #c.route > 0 or c.passes then
            c.state, c.look = "look", between(4, 9)
        else
            c.state, c.waited = "wait", 0
            c.blip = GameUI.blip({ entity = c.e, text = "Customer" })
            call_you(c)
        end
    end)
end

local function arrive()
    local mine = shift
    local taken, free = {}, {}
    for _, c in ipairs(customers) do
        if c.want ~= nil then
            taken[c.want] = true
        end
    end
    for i in ipairs(Places.spots) do
        if on_spot(i) ~= nil and mine.cars[i] ~= nil and not taken[i] then
            table.insert(free, math.random(#free + 1), i) -- shuffled
        end
    end
    if #free == 0 then
        return
    end
    -- up to two others first, the one they like last
    local want = table.remove(free)
    local car = on_spot(want)
    local c = { want = want, model = car.m, market = worth(car), route = { free[1], free[2] }, state = "coming", t = 0,
        passes = math.random() >= Deal.interest(car.p, worth(car), Deal.rating(S.stars)) } -- they only look
    table.insert(c.route, want)
    table.insert(customers, c)
    local from, to = Places.outside, Places.inside
    make("VISE::_CREATE_PED_TRACKED", PEOPLE[math.random(#PEOPLE)], from.x, from.y, from.z,
        math.atan2(from.x - to.x, to.y - from.y), function(e)
            c.e = e
            if e == nil or shift ~= mine or not mine.open then
                return forget(c)
            end
            nat("ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
            nat("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e, true)
            go(c, to, next_car)
        end)
end

local function start_talk(c)
    local car = on_spot(c.want)
    c.deal = c.deal or Deal.new(car.p, c.market, math.random, Deal.rating(S.stars))
    c.state, c.pause, c.ui = "talk", 2, nil
    talk = c
    no_prompt(c)
    local x, y = where(me)
    if x ~= nil then
        face(c, x, y)
    end
    line(Deal.clue(c.deal))
end

-- Takes a sold car out of your stock and books the money. who: your partner, when they sold it out of sight.
local function book(car, price, stars, who)
    local profit = price - car.c
    table.remove(S.cars, table.find(S.cars, car))
    S.owed += price
    S.takings += price
    S.sold += 1
    S.profit += profit
    if shift ~= nil then
        shift.sold += 1
        shift.profit += profit
    end
    table.insert(S.sales, 1, CAR[car.m].name .. "|" .. money(price) .. "|" .. (if profit < 0 then "" else "+") .. money(profit)
        .. "|" .. stars)
    S.sales[11] = nil
    save()
    pay_wait = 0
    if who ~= nil and shift ~= nil and shift.away ~= nil then
        shift.away.n += 1
        shift.away.sum += price
    end
    log((if who then who .. ", out of sight" else "at the showroom") .. ": sold " .. car.m .. " for " .. money(price))
    say((if who then who .. " sold a car for " else "Sold for ") .. money(price), CAR[car.m].name .. " - "
        .. (if profit >= 0 then "profit " .. money(profit) else "loss " .. money(-profit)) .. ", " .. stars .. " of 5 stars")
end

local function sold(c, words)
    local i, price = c.want, c.deal.price
    line(words)
    book(on_spot(i), price, rate("sold", price, c.market, c.waited or 0))
    unmark(c)
    c.want, c.state, c.t = nil, "drive", 0
    if shift ~= nil and shift.cars[i] ~= nil then
        c.bought = shift.cars[i].e
        shift.cars[i] = nil
        nat("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", c.bought, 1)
        nat("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", c.e, c.bought, 10000, -1, 1.0, 0)
    end
end

-- One customer of your partner while nobody sees them: you are away, so there are no people to show.
local function sell_unseen()
    local out = {}
    for i in ipairs(Places.spots) do
        table.insert(out, on_spot(i))
    end
    if #out == 0 then
        if not shift.told_empty then
            shift.told_empty = true
            say(shift.manager, "The floor is empty. Put more cars out and I will sell them.")
        end
        return
    end
    shift.told_empty = nil
    local car = out[math.random(#out)]
    local market, rating = worth(car), Deal.rating(S.stars)
    if math.random() >= Deal.interest(car.p, market, rating) then
        return -- they only look
    end
    local price = Deal.partner(Deal.new(car.p, market, math.random, rating))
    if price ~= nil and price >= math.min(car.c, car.p) then
        local standing = shift.cars[car.spot]
        shift.cars[car.spot] = nil
        book(car, price, rate("sold", price, market, 0), shift.manager)
        if standing ~= nil then
            delete(standing.e)
        end
    end
end

local function answer(c, id)
    c.ui = nil
    local result, words = Deal.say(c.deal, id)
    if result == "sold" then
        return sold(c, words)
    elseif result == "left" then
        return leave(c, words, "left")
    end
    line(words)
    c.pause = if result == "quiet" then 0 else 1.5
end

-- The choices: the game's own button prompts, or its list menu if it refuses those.
local function offer_choices(c)
    local rows = Deal.options(c.deal)
    for _, row in ipairs(rows) do
        row.on_select = function()
            answer(c, row.id)
        end
    end
    local ui, why = GameUI.group({ heading = "", options = rows })
    if ui == nil then
        log("no button prompts: " .. tostring(why))
        local words = {}
        for i, row in ipairs(rows) do
            words[i] = row.text
        end
        GameUI.menu(words, { on_select = function(i) answer(c, rows[i].id) end })
        ui = { exists = GameUI.is_menu_open, remove = GameUI.close_menu }
    end
    c.ui, c.pause = ui, 1
end

-- Time, turning and walking, for customers and your partner. Returns where they are.
local function move(c, dt)
    c.t += dt
    if c.settle ~= nil then
        c.settle -= dt
        if c.settle <= 0 then
            c.settle = nil
            nat("TASK::TASK_STAND_STILL", "h,i32->", c.e, -1)
        end
    end
    local x, y, z = where(c.e)
    if x ~= nil and c.state == "walk" then
        if apart(x, y, c.goal.x, c.goal.y) < 1.5 then
            c.arrived(c)
        elseif c.t > 4 then
            -- not getting anywhere: ask again, and after three times just put them there
            c.tries = if apart(x, y, c.px or x, c.py or y) < 0.5 then c.tries + 1 else 0
            c.t, c.px, c.py = 0, x, y
            if c.tries >= 3 then
                log(string.format("%s was stuck at %.1f %.1f, moved on", c.who or "a customer", x, y))
                nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->",
                    c.e, c.goal.x, c.goal.y, c.goal.z, false, false, false, 0)
            elseif c.tries > 0 then
                step(c)
            end
        end
    end
    return x, y, z
end

local function tick_customer(c, dt)
    if c.e == nil then
        return
    end
    if not alive(c.e) or nat("ENTITY::IS_ENTITY_DEAD", "h->b", c.e) then
        return forget(c)
    end
    local walking = c.state == "walk"
    local x, y, z = move(c, dt)
    if x == nil or walking then
        return
    end
    if c.state == "look" then
        if c.t > c.look then
            next_car(c)
        end
    elseif c.state == "drive" then
        -- the new owner gets in; both go when you look away
        if c.t > 25 or (c.t > 8 and not nat("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", c.bought or c.e)) then
            forget(c)
        end
    elseif on_spot(c.want) == nil then
        leave(c, "Oh, it's gone already?", "gone")
    elseif c.state == "wait" then
        c.waited += dt
        if c.waited > WAIT_FOR_YOU then
            return leave(c, "Nobody working here? Forget it.", "ignored")
        end
        if c.t > 25 then
            c.t = 0
            call_you(c)
        end
        local away = from_me({ x = x, y = y, z = z })
        if shift.on and talk == nil and away < 3 then
            if c.prompt == nil or not c.prompt:exists() then
                c.prompt = GameUI.prompt_on(c.e, "Talk to the customer", nil, function()
                    if talk ~= nil or c.state ~= "wait" or shift == nil or not shift.on then
                        return
                    elseif not dressed(me) and not excused[shift.model] then -- changed somewhere else since
                        return say(NAME, "Change into the dealership outfit first. It is in the wardrobe.")
                    end
                    start_talk(c)
                end)
            end
        else
            no_prompt(c)
        end
    elseif c.state == "talk" then
        c.pause -= dt
        if from_me({ x = x, y = y, z = z }) > 7 then
            if c.ui ~= nil then
                c.ui:remove()
            end
            talk, c.ui = nil, nil
            c.state, c.t = "wait", 0
            line("Hey, where are you going?")
        elseif c.pause <= 0 and (c.ui == nil or not c.ui:exists()) then
            offer_choices(c)
        end
    end
end

-- The shift --------------------------------------------------------------------------------------

-- Whether your partner walks after you, and is taken along when you are moved far.
local function follow(e, on)
    nat("PED::_SET_DISABLE_PED_GROUP_FOLLOW", "h,b->", e, not on)
    local group = nat("PED::GET_PED_GROUP_INDEX", "h->h", e)
    if group ~= nil then
        nat("PED::SET_PED_CAN_TELEPORT_TO_GROUP_LEADER", "h,h,b->", e, group, on)
    end
end

-- Gives your partner back to the game's own meet-up.
local function free_helper()
    local h = helper
    helper = nil
    if h ~= nil and h.c ~= nil and h.c.state == "served" then
        h.c.state, h.c.t = "wait", 0
    end
    if h ~= nil and alive(h.e) then
        follow(h.e, true)
        nat("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h.e, false)
        nat("PED::SET_PED_KEEP_TASK", "h,b->", h.e, false)
        nat("TASK::CLEAR_PED_TASKS", "h,b,b->", h.e, true, false)
        if h.held and h.e == me then
            nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", me, false)
        end
    end
end

-- The floor is only set up while you are near it: the game unloads the showroom when you are not.
local function open_floor(dt)
    local home = interior_at(Places.inside.x, Places.inside.y, Places.inside.z)
    shift.settle = if home == 0 then SETTLE else (shift.settle or SETTLE) - dt
    if shift.settle <= 0 then -- not before the building itself is there
        shift.settle = nil
        shift.home, shift.seen, shift.at, shift.spot = home, {}, 0, 0
    end
end

local function close_floor()
    shift.home, shift.open = nil, false
    if shift.manager ~= nil then
        helper = nil -- they stay at work
        shift.away, shift.unseen = shift.away or { n = 0, sum = 0 }, nil
    end
    free_helper()
    for _, c in ipairs(table.clone(customers)) do
        forget(c)
    end
    for _, car in pairs(shift.cars) do
        table.insert(clearing, car.e)
    end
    shift.cars = {}
    log(shift.taken .. " of the showroom's own cars were taken away")
end

-- A picture of our own; without it the marker is the game's plain pin.
local function picture(name, file)
    local sprite, bad = GameUI.map.sprite(name, { image = file, frame = "none" })
    local style = nil
    if sprite ~= nil then
        style, bad = GameUI.map.style(name, { sprite = sprite, size = MARKER_SIZE })
    end
    if style == nil then
        log("no map picture: " .. tostring(bad))
    end
    return style
end

-- A marker with that picture. on_map: it stays on the map and never stands in the world.
local function pin(at, text, name, file, on_map)
    local id, why = GameUI.blip({ coords = at, text = text, style = picture(name, file) })
    if id == nil then
        log("no map marker: " .. tostring(why))
    elseif on_map then
        nat("MAP::BLIP_ADD_MODIFIER", "i32,u32->b", id, MAP_ONLY)
    end
    return id
end

local function mark_map()
    if blip ~= nil and blip ~= 0 then
        GameUI.remove_blip(blip)
    end
    blip = pin(Places.inside, NAME .. " Showroom", "showroom", "car_showroom/blip.png", true) or 0
end

local function guide(id, p, words)
    local ok, why = GameUI.map.destination.set_blip(id or 0)
    if not ok then
        ok, why = GameUI.map.destination.set_coords(p)
    end
    if ok then
        say(NAME, words)
    else
        log("no GPS: " .. tostring(why))
    end
end

local function set_gps()
    guide(blip, Places.inside, "Your GPS is set to the showroom.")
end

local function in_office()
    return from_me(Places.office) < 40
end

local function model_of(ped)
    return nat("ENTITY::GET_ENTITY_MODEL", "h->u64", ped) or ""
end

local function my_model()
    return model_of(me)
end

-- on: you clock in yourself; otherwise your partner runs the showroom without you.
local function begin_shift(on)
    shift = { on = on, cars = {}, taken = 0, open = false, next = 8, model = my_model(), sold = 0, profit = 0 }
    mark_map() -- loading a save takes the map markers away: made again here
    shipment.mark()
end

local function end_shift()
    shift.manager = nil
    if helper == nil and shift.staff ~= nil then
        helper = { e = shift.staff, held = shift.held } -- left at work while you were away: let go of here
    end
    close_floor()
    local did = shift
    shift = nil
    say(if did.on then "Clocked out" else "Showroom closed", if did.sold == 0 then "No sales this shift." else did.sold .. (if did.sold == 1 then " car" else " cars")
        .. " sold this shift, " .. (if did.profit >= 0 then "profit " .. money(did.profit) else "loss " .. money(-did.profit)) .. ".")
end

local function clock_out()
    if shift.manager == nil then
        return end_shift()
    end
    shift.on = false
    say("Clocked out", shift.manager .. " keeps the showroom open and serves the customers.")
end

-- In charge they stay at the showroom, also if the game brought them along to you: it moves your group with you.
local function keep_at_work(dt)
    staff_wait -= dt
    if staff_wait > 0 then
        return
    end
    staff_wait = 1
    local e = shift.staff
    if not alive(e) then
        return
    end
    local x, y, z = where(e)
    if x == nil or apart(x, y, Places.inside.x, Places.inside.y) <= 45 or from_me({ x = x, y = y, z = z }) > 100 then
        return
    end
    log(shift.manager .. " was brought along, sent back to the showroom")
    nat("PED::REMOVE_PED_FROM_GROUP", "h->", e)
    nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", e, false, false)
    nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, Places.helper.x, Places.helper.y, Places.helper.z, false, false, false, 0)
    nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true) -- there is no floor yet; show() lets go when you are back
    shift.held = true
end

local function no_switching()
    for _, control in ipairs(SWITCHING) do
        nat("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
    end
end

local function tick_shift(dt)
    local away = from_me(Places.inside)
    if my_model() ~= shift.model then
        return end_shift() -- something else in the game switched you
    end
    no_switching()
    local down, pad = vise.input.is_down, vise.input.pad_is_down
    if not shift.told and not UI.busy() and talk == nil and not vise.gameui.phone.is_open()
        and ((down("RIGHT") and down("Q")) or (pad("DPAD_RIGHT") and pad("RB"))) then
        shift.told = true
        say(NAME, if shift.manager then shift.manager .. " is at work. Clock them out before you switch character."
            else "You are at work. Clock out before you switch character.")
    end
    local unseen = shift.manager ~= nil and helper == nil -- in charge, but not in front of you
    if unseen then
        keep_at_work(dt)
        shift.unseen = (shift.unseen or 20) - dt
        if shift.unseen <= 0 then
            shift.unseen = between(ARRIVE_MIN, ARRIVE_MAX) * Deal.pace(Deal.rating(S.stars)) + 20
            sell_unseen()
        end
    end
    if not shift.open then
        if shift.home == nil and away < OPEN_AT and clearing[1] == nil then
            open_floor(dt)
        end
        return
    elseif away > CLOSE_AT then
        if shift.on and shift.manager == nil and not shift.told_away and trip == nil and not in_office() then
            shift.told_away = true
            say(NAME, "You are still clocked in, but nobody serves your customers until you are back.")
        end
        return close_floor()
    end
    -- should anything here take you out of sight, you are shown again
    shift.dark = if trip == nil and nat("ENTITY::IS_ENTITY_VISIBLE", "h->b", me) == false then (shift.dark or 0) + dt else 0
    if shift.dark > 2 and (shift.shown or 0) < 3 then
        shift.dark, shift.shown = 0, (shift.shown or 0) + 1
        log("you could not be seen: shown again")
        Game.show(nat, me)
    end
    for _, car in pairs(shift.cars) do
        car.t += dt
        if car.t > 1.5 and not car.frozen then
            car.frozen = true
            nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", car.e, true)
        end
    end
    shift.next -= dt
    if shift.next <= 0 and not unseen then
        local rating = Deal.rating(S.stars)
        shift.next = between(ARRIVE_MIN, ARRIVE_MAX) * Deal.pace(rating)
        if #customers < math.clamp(math.floor(rating), 2, 4) then
            arrive()
        end
    end
end

-- Clothes ----------------------------------------------------------------------------------------

local function release(c)
    nat("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", c)
end

-- What someone wears, as two lists of "0x<variant><item>": your body (face and hair too) and your clothes.
local function worn(ped)
    local body, clothes = {}, {}
    local c = nat("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if c == nil then
        return nil
    end
    if nat("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, c) then
        for i = 0, 255 do
            local item = nat("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", c, i)
            if item == nil or item == NO_ITEM then
                break
            end
            local n = tonumber(string.sub(item, -8), 16)
            n = if n >= 2 ^ 31 then n - 2 ^ 32 else n
            table.insert(if nat("MISC::_IS_KIT_MANAGED", "i32->b", n) then body else clothes, item)
        end
    end
    release(c)
    return body, clothes
end

-- True in the dealership outfit. Half of its pieces is enough: a hat or a bag may come or go.
function dressed(ped)
    local outfit = Places.outfits[model_of(ped)]
    local _, clothes = worn(ped)
    if outfit == nil or clothes == nil then
        return false
    end
    local all, on = 0, 0
    for item in string.gmatch(outfit.clothes, "%S+") do
        all += 1
        on += if table.find(clothes, item) then 1 else 0
    end
    return on * 2 >= all
end

-- Puts clothes ("0x... 0x...") on someone's own body: all of them, or none. done(true or false).
local function wear(ped, clothes, done)
    local body = worn(ped)
    local c = nat("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if body == nil or #body == 0 or c == nil then
        if c ~= nil then
            release(c)
        end
        return done(false)
    end
    local all = true
    local function put(item)
        if not nat("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", c, item) then
            log("the game does not have " .. item)
            all = false
        end
    end
    for _, item in ipairs(body) do
        put(item)
    end
    for item in string.gmatch(clothes, "%S+") do
        put(item)
    end
    if all and nat("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", c) then
        dress = { ped = ped, c = c, t = 0, done = done }
    else
        release(c)
        done(false)
    end
end

local function step_dress(dt)
    local d = dress
    d.t += dt
    d.look = d.look or nat("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", d.c)
    local ready = d.look ~= nil and nat("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", d.look) == true
    if not ready and d.t < 6 then
        return
    end
    if ready then
        nat("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", d.ped, d.look, false)
    end
    release(d.c)
    dress = nil
    d.done(ready)
end

local function use_wardrobe()
    local model = my_model()
    local outfit = Places.outfits[model]
    if outfit == nil then
        return say(NAME, "The wardrobe only holds outfits for Jason and Lucia.")
    end
    if dressed(me) then
        if shift ~= nil and shift.on then
            return say(NAME, "Clock out before you change.")
        elseif S.normal[model] == nil then
            return say(NAME, "You came in wearing this. There is nothing here to change back to.")
        end
        return wear(me, S.normal[model], function(ok)
            if ok then
                S.normal[model] = nil
                save()
            else
                say(NAME, "Your clothes did not load. Try again, or change at any wardrobe.")
            end
        end)
    end
    local _, clothes = worn(me)
    if clothes == nil or #clothes == 0 then
        return say(NAME, "The game is busy. Try again in a moment.")
    end
    S.normal[model] = table.concat(clothes, " ")
    save()
    wear(me, outfit.clothes, function(ok)
        if not ok then
            excused[model] = true -- never lock anyone out of the job over clothes
            return say(NAME, "This game does not have the dealership outfit loaded. You can clock in as you are.")
        end
        vise.timer.after(2000, function() -- a mod that changes your looks may put its own clothes back
            if my_model() == model and not dressed(me) then
                excused[model] = true
                say(NAME, "Something keeps your own clothes on, maybe another mod. You can clock in as you are.")
            end
        end)
    end)
end

local function clock_in()
    local model = my_model()
    if Places.outfits[model] == nil then
        return say(NAME, "Only Jason and Lucia work here.")
    elseif not dressed(me) and not excused[model] then
        return say(NAME, "Change into the dealership outfit first. It is in the wardrobe.")
    end
    if shift ~= nil then
        shift.on = true
        return say("Clocked in", shift.manager .. " stays in charge of the customers.")
    end
    begin_shift(true)
    local out = 0
    for i in ipairs(Places.spots) do
        out += if on_spot(i) then 1 else 0
    end
    say("Clocked in", if out > 0 then "Your cars are waiting downstairs. Go and meet your customers."
        else "The floor is empty. Buy a car and give it a spot first.")
end

-- Your partner -----------------------------------------------------------------------------------
-- The game's own meet-up brings them (or they were with you). Within reach of the open showroom they stop
-- following you, put the dealership outfit on, and take the customers you are not near. In charge, they
-- stay when you leave, and take every customer you are not already talking to.

local function stand(h)
    h.state = "stand"
    face(h, Places.outside.x, Places.outside.y)
end

-- When you are far away the game hides your partner, high up in the air. This takes its orders back.
local function show(e)
    Game.show(nat, e)
end

-- Out of sight, under the street in front of the showroom, until show().
local function hide(e)
    nat("PED::REMOVE_PED_FROM_GROUP", "h->", e)
    nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, false)
    nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", e, false, false, false)
    nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
    nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, Places.outside.x, Places.outside.y, Places.outside.z - 20, false, false, false, 0)
end

local function find_helper()
    local e = nat("PLAYER::_GET_PARTNER_PED", "->h")
    if e == me or not alive(e) or nat("ENTITY::IS_ENTITY_DEAD", "h->b", e) then
        return
    end
    local x, y = where(e)
    local outfit = Places.outfits[model_of(e)]
    if x == nil or outfit == nil or (leaver ~= nil and leaver.e == e) then
        return
    end
    if apart(x, y, Places.inside.x, Places.inside.y) > 45 or nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", e, false) then
        if shift.manager == nil and shift.fetch == nil then
            return
        end
        log(string.format("%s was at %.1f %.1f, back to work", outfit.who, x, y)) -- the game moved them while you were away
        nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", e, false, false)
        nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->",
            e, Places.helper.x, Places.helper.y, Places.helper.z, false, false, false, 0)
    end
    local again = shift.fetch ~= nil
    if shift.manager ~= nil or again then
        show(e)
    end
    shift.fetch = nil
    log(string.format("%s came to help, in a group: %s", outfit.who, tostring(nat("PED::IS_PED_IN_GROUP", "h,b->b", e, false))))
    follow(e, false)
    nat("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e, true)
    nat("PED::SET_PED_KEEP_TASK", "h,b->", e, true)
    helper = { e = e, who = outfit.who, back = 0, dress_in = 0, look = 2, seen = 0, shown = 0 }
    shift.staff = e
    if shift.manager == nil then
        if not again then
            say(NAME, outfit.who .. " is here to help you sell.")
        end
    elseif shift.away ~= nil then
        local a = shift.away
        shift.away = nil
        say("While you were away", if a.n == 0 then outfit.who .. " sold no cars."
            else outfit.who .. " sold " .. a.n .. (if a.n == 1 then " car" else " cars") .. " for " .. money(a.sum) .. ".")
    end
    go(helper, Places.helper, stand)
end

local function dress_helper(h)
    local model = model_of(h.e)
    if not dressed(h.e) then
        local _, clothes = worn(h.e)
        if clothes == nil or #clothes == 0 then
            return false -- the game is busy
        end
        S.normal[model] = table.concat(clothes, " ")
        wear(h.e, Places.outfits[model].clothes, function(ok)
            log(h.who .. (if ok then " is dressed for work" else " could not change"))
        end)
    end
    S.lent = model
    save()
    return true
end

-- Puts someone's own clothes back on. done() is called even when that did not work.
local function undress(e, done)
    local model = model_of(e)
    if S.normal[model] == nil or not dressed(e) then
        return done()
    end
    wear(e, S.normal[model], function(ok)
        if ok then
            S.normal[model] = nil
            save()
        end
        done()
    end)
end

-- After the shift they get their own clothes back, even if you are them by now.
local function tick_lent(dt)
    lent_wait -= dt
    if S.lent == nil or shift ~= nil or leaver ~= nil or shipment.away() or dress ~= nil or lent_wait > 0 then
        return
    end
    lent_wait = 3
    for _, e in ipairs({ me, nat("PLAYER::_GET_PARTNER_PED", "->h") or NOBODY }) do
        local model = S.lent
        if model ~= nil and alive(e) and model_of(e) == model then
            S.lent = nil
            save()
            undress(e, function() end)
        end
    end
end

local function serve(h)
    local c = h.c
    h.state, h.talk = "serve", between(8, 14)
    h.t = 0
    c.state = "served"
    no_prompt(c)
    local x, y = where(c.e)
    local hx, hy = where(h.e)
    if x ~= nil and hx ~= nil then
        face(h, x, y)
        face(c, hx, hy)
    end
    line(h.who .. ": Let me tell you about this " .. CAR[c.model].name .. ".")
end

local function finish_serving(h, c)
    local car = on_spot(c.want)
    c.deal = c.deal or Deal.new(car.p, c.market, math.random, Deal.rating(S.stars))
    local price = Deal.partner(c.deal)
    if price ~= nil and price >= math.min(car.c, car.p) then -- never below what you paid
        c.deal.price = price
        sold(c, h.who .. ": Sold! Enjoy the car.")
    else
        leave(c, "Thanks, I'll think about it.")
    end
end

local function tick_helper(dt)
    local h = helper
    if not alive(h.e) or nat("ENTITY::IS_ENTITY_DEAD", "h->b", h.e) then
        return free_helper()
    end
    h.dress_in -= dt
    if h.dress_in <= 0 and dress == nil then
        h.dress_in = if dress_helper(h) then math.huge else 2
    end
    local c = h.c
    if c ~= nil and (table.find(customers, c) == nil or on_spot(c.want) == nil or (c.state ~= "wait" and c.state ~= "served")) then
        h.c = nil -- they left, or you took over
        return go(h, Places.helper, stand)
    end
    h.look -= dt
    if h.look <= 0 then
        h.look = 2
        local x, y = where(h.e)
        if shift.manager ~= nil and x ~= nil and apart(x, y, Places.inside.x, Places.inside.y) > 45 then
            return free_helper() -- the game put them away: fetched again in a moment
        end
    end
    h.seen -= dt
    if h.seen <= 0 then
        h.seen = 0.25
        if nat("ENTITY::IS_ENTITY_VISIBLE", "h->b", h.e) == false then
            h.shown += 1
            show(h.e)
            if h.shown == 1 or h.shown % 100 == 0 then
                log(h.who .. " is hidden, shown again: " .. h.shown)
            elseif h.shown == 4 then
                log(h.who .. " is still hidden: taken out of your group")
                nat("PED::REMOVE_PED_FROM_GROUP", "h->", h.e)
            elseif h.shown >= 8 and dress == nil and (shift.fetches or 0) < 3 then
                log(h.who .. " is still hidden: put aside, to be fetched afresh")
                shift.fetches = (shift.fetches or 0) + 1
                shift.fetch = 2 + 2 * shift.fetches -- seconds
                free_helper()
                return Game.put_aside(nat, h.e)
            end
        elseif h.shown > 0 then
            log(h.who .. " can be seen after " .. h.shown .. " tries")
            h.shown = 0
        end
    end
    local x, y = move(h, dt)
    if x == nil then
        return
    elseif h.state == "serve" and h.t > h.talk then
        h.c = nil
        finish_serving(h, c)
        go(h, Places.helper, stand)
    elseif h.state == "stand" then
        local best
        for _, o in ipairs(customers) do
            if o.state == "wait" and o.waited > 4 and (best == nil or o.waited > best.waited) then
                local ox, oy, oz = where(o.e)
                if ox ~= nil and (shift.manager ~= nil or from_me({ x = ox, y = oy, z = oz }) > 6) then
                    best = o
                end
            end
        end
        if best ~= nil then
            local cx, cy = where(best.e)
            local far = math.max(0.1, apart(x, y, cx, cy))
            h.c = best
            go(h, { x = cx + (x - cx) / far * 1.4, y = cy + (y - cy) / far * 1.4, z = Places.inside.z }, serve)
        elseif apart(x, y, Places.helper.x, Places.helper.y) > 4 then
            h.back = if h.t > 30 then 1 else h.back + 1 -- the game had them follow you after all
            if h.back == 3 then
                log(h.who .. " keeps leaving: taken out of the group")
                nat("PED::REMOVE_PED_FROM_GROUP", "h->", h.e)
            elseif h.back == 7 then
                log(h.who .. " still keeps leaving: let go for this shift")
                shift.alone = true
                return free_helper()
            end
            go(h, Places.helper, stand)
        end
    end
end

local function put_in_charge(e, who)
    if shift == nil then
        begin_shift(false)
    end
    shift.manager, shift.staff, shift.alone = who, e, nil
end

local function ask_to_manage(e, who)
    put_in_charge(e, who)
    say(who .. " is in charge", "Your cars are sold while you are away too. Hold right click near " .. who .. " to clock them out.")
end

-- They change back, walk out of the door and are the game's again. out: they stay in their work clothes and only
-- fetch a shipment; called when they are out of the door.
local function send_home(e, who, out)
    if shift ~= nil then
        shift.manager, shift.staff, shift.alone = nil, nil, true
        free_helper()
        if not shift.on then
            end_shift()
        end
    end
    follow(e, false)
    nat("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e, true)
    nat("PED::SET_PED_KEEP_TASK", "h,b->", e, true)
    leaver = { e = e, who = who, all = 0, out = out }
    line(who .. (if out then ": On it. I'll bring the truck." else ": That's it for today. See you!"))
end

-- After fetching a shipment they walk back in and sell again. False when the game has no partner for you now.
local function back_to_work(who)
    local e = nat("PLAYER::_GET_PARTNER_PED", "->h")
    if e == me or not alive(e) or nat("ENTITY::IS_ENTITY_DEAD", "h->b", e) then
        return false
    end
    -- still hidden: find_helper shows them once the floor is open, and that is only while you are near
    nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, Places.outside.x, Places.outside.y, Places.outside.z, false, false, false, 0)
    put_in_charge(e, who)
    return true
end

-- Whether the game has put someone elsewhere: from there on we do not steer them.
local function taken(e)
    local x, y = where(e)
    return x == nil or apart(x, y, Places.inside.x, Places.inside.y) > 45
end

local function let_go(l)
    leaver = nil
    if l.out ~= nil then
        return l.out()
    elseif alive(l.e) then
        follow(l.e, true)
        nat("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", l.e, false)
        nat("PED::SET_PED_KEEP_TASK", "h,b->", l.e, false)
        if taken(l.e) then
            return
        elseif l.e == me then
            return nat("TASK::CLEAR_PED_TASKS", "h,b,b->", me, true, false)
        end
        nat("TASK::TASK_WANDER_STANDARD", "h,f32,i32->", l.e, 10.0, 10)
    end
end

local function walk_out(l)
    go(l, Places.inside, function()
        go(l, Places.outside, let_go)
    end)
end

local function tick_leaver(dt)
    local l = leaver
    l.all += dt
    if l.all > 60 or not alive(l.e) or nat("ENTITY::IS_ENTITY_DEAD", "h->b", l.e) then
        return let_go(l)
    elseif l.e == me or taken(l.e) then -- you switched to them, or are about to
        log(l.who .. (if l.e == me then " is you now" else " was taken elsewhere") .. ": no longer walked out")
        return let_go(l)
    elseif l.state ~= nil then
        move(l, dt)
    elseif l.out ~= nil then
        walk_out(l)
    elseif dress == nil and not l.changing then
        l.changing = true
        undress(l.e, function()
            S.lent = nil
            save()
            if leaver == l and alive(l.e) then
                walk_out(l)
            end
        end)
    end
end

-- While you hold right click (or LT) within reach of your partner: the game shows its own buttons there too
-- (B, Space and left click), so these are 1, 2 and 3, and the D-pad on a controller.
local function tick_panel()
    panel = nil
    if not S.owned or trip ~= nil or dress ~= nil or talk ~= nil or sitting ~= nil or bringing ~= nil or UI.busy()
        or vise.gameui.phone.is_open() or not (vise.input.is_down("RMB") or vise.input.pad_is_down("LT")) then
        return
    end
    local e = nat("PLAYER::_GET_PARTNER_PED", "->h")
    if e == me or not alive(e) or (leaver ~= nil and leaver.e == e) then
        return
    end
    local x, y, z = where(e)
    local outfit = Places.outfits[model_of(e)]
    if x == nil or outfit == nil or from_me({ x = x, y = y, z = z }) > 3 then
        return
    end
    local rows = {}
    if (shift == nil or shift.manager == nil) and apart(x, y, Places.inside.x, Places.inside.y) < 45 then
        table.insert(rows, { key = "1", pad = "DPAD_LEFT", text = "Manage customers", fn = ask_to_manage })
    end
    if shift ~= nil and (shift.manager ~= nil or helper ~= nil) then
        table.insert(rows, { key = "2", pad = "DPAD_RIGHT", text = "Clock out", fn = send_home })
    end
    if shipment.can_fetch() and apart(x, y, Places.inside.x, Places.inside.y) < 45 then
        table.insert(rows, { key = "3", pad = "DPAD_UP", text = "Fetch the shipment", fn = shipment.fetch })
    end
    for _, row in ipairs(rows) do
        if vise.input.just_pressed(row.key) or vise.input.pad_just_pressed(row.pad) then
            return row.fn(e, outfit.who)
        end
    end
    panel = if #rows > 0 then rows else nil
end

local function draw_panel()
    local D = UI.draw
    local h, gap, cap = 48, 16, 18
    local size = D.cap_size(cap)
    local wide = 0
    for _, row in ipairs(panel) do
        wide = math.max(wide, D.measure(row.text, size))
    end
    wide += h + 2 * gap
    local x, y = (UI.width() - wide) / 2, UI.height() * 0.6
    local pad = not vise.input.is_down("RMB") -- on some runners the mouse is a controller too
    for i, row in ipairs(panel) do
        local top = y + (i - 1) * (h + 8)
        local key = if not pad then row.key elseif row.pad == "DPAD_LEFT" then "<" elseif row.pad == "DPAD_UP" then "^" else ">"
        D.rect(x, top, wide, h, { 0, 0, 0, 0.72 })
        D.rect(x + 7, top + 7, h - 14, h - 14, { 249, 249, 249, 1 })
        D.text(key, x + h / 2, top + (h - cap) / 2, { size = D.cap_size(cap, "heavy"), face = "heavy",
            color = { 28, 28, 33, 1 }, align = "center", capline = true })
        D.text(row.text, x + h + gap / 2, top + (h - cap) / 2, { size = size, color = { 255, 255, 255, 1 }, capline = true })
    end
end

-- Stolen cars ------------------------------------------------------------------------------------

-- One of your own. nil when the game does not say.
local function is_yours(e)
    local marked = Game.marked(nat, e)
    if marked ~= false then
        return marked
    end
    local there = nat("DECORATOR::DECOR_EXIST_ON", "h,i32->b", e, OWN_NUMBER)
    if there then
        return nat("DECORATOR::DECOR_GET_INT", "h,i32->i32", e, OWN_NUMBER) ~= 0
    end
    return there
end

-- The police drive the same models as everyone else, so the list of cars alone cannot tell.
local function on_duty(e)
    local kind = nat("VEHICLE::GET_VEHICLE_CLASS", "h->u32", e)
    local version = (nat("VEHICLE::_GET_PREDEFINED_VEHICLE_HASH", "h,b->i32", e, true) or 0) % 2 ^ 32
    return table.find(Cars.police, version) ~= nil or nat("VEHICLE::_IS_LAW_ENFORCEMENT_VEHICLE", "h->b", e) ~= false or nat("VEHICLE::IS_VEHICLE_SIREN_ON", "h->b", e) ~= false
        or kind == nil or (kind >= 17 and kind <= 19), string.format("%s, version %08X", tostring(kind), version) -- service, emergency, military
end

-- The game may remember the car you came in and put it back where you left it, as yours, when you return. gone says
-- where that would be. Driving the same model up yourself ends it, so a car you park there is never touched.
local function forget_gone(model)
    for i = #S.gone, 1, -1 do
        if string.split(S.gone[i], "|")[1] == model then
            table.remove(S.gone, i)
            save()
        end
    end
end

local function tick_gone(dt)
    gone_wait -= dt
    if gone_wait > 0 or #S.gone == 0 or bringing ~= nil or from_me(Places.dropoff) > 250 then
        return
    end
    gone_wait = 0.5
    local mine = nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
    for _, row in ipairs(S.gone) do
        local p = string.split(row, "|")
        local e = World.get_nearest_vehicle({ x = tonumber(p[2]), y = tonumber(p[3]), z = tonumber(p[4]) }, 4, mine)
        if e ~= nil and e ~= mine and model_of(e) == vise.mm3_64(p[1]) then
            if not complained[e] then
                complained[e] = true
                log("the game put the " .. p[1] .. " back, taken away again")
            end
            delete(e)
        end
    end
end

local function keep_gone(model, e)
    forget_gone(model)
    local x, y, z = where(e)
    if x ~= nil then
        table.insert(S.gone, 1, string.format("%s|%.1f|%.1f|%.1f", model, x, y, z))
        S.gone[9] = nil
    end
    save()
end

-- You get out of e, it fades away, and all of it is gone. done(true if it is).
local function bring(e, all, done)
    bringing = { e = e, all = all, done = done, t = 0 }
    for seat = -1, 2 do
        local who = nat("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", e, seat)
        if alive(who) then
            nat("TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", who, 0, 0)
        end
    end
end

-- Puts the car into your stock first and takes it off the street after that, so it is never lost.
local function take_in(e, info, health, cost)
    local as_new = cost > 0 or health >= Deal.GOOD
    local car = { m = info.model, c = cost, hot = true, paint = paint_of(e),
        k = if as_new then nil else math.floor(health * 100 + 0.5) }
    car.p = worth(car)
    table.insert(S.cars, car)
    keep_gone(car.m, e) -- saves too
    bring(e, { e }, function(gone)
        if gone then
            return say("Car stored", info.name .. ", worth " .. money(car.p) .. ". Give it a spot in Floor Manager.")
        end
        table.remove(S.cars, table.find(S.cars, car)) -- never both on the street and in stock
        forget_gone(car.m)
        S.owed += cost
        save()
        log("the game kept the " .. car.m)
        say(NAME, "The game would not let go of the " .. info.name .. ". It was not stored.")
    end)
end

local function step_bringing(dt)
    local b = bringing
    b.t += dt
    if b.out == nil then
        local inside = nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", me, false)
        if inside and b.t < 6 then
            return
        elseif inside then
            nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", me, false, false)
        end
        b.out = 0
    end
    b.out += dt
    if b.out <= FADE_CAR then
        for _, e in ipairs(b.all) do
            if alive(e) then
                nat("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", e, math.floor(255 * (1 - b.out / FADE_CAR)), false)
            end
        end
        return
    end
    if alive(b.e) then
        nat("VEHICLE::_SET_VEHICLE_TRACKED_FOR_PLAYER", "h,b->", b.e, false)
        nat("VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER", "h,b->", b.e, false)
        nat("VEHICLE::CLEAR_LAST_DRIVEN_VEHICLE", "->")
    end
    for i = #b.all, 1, -1 do
        delete(b.all[i])
    end
    if b.out >= FADE_CAR + 1 then
        bringing = nil
        if alive(b.e) then -- the game kept it
            nat("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", b.e, 255, false)
        end
        b.done(not alive(b.e))
    end
end

local function offer_repair(e, info, health)
    local cost = Deal.repair(info.market, health)
    UI.choose("Fix the car?", string.format("%s, %d%% condition\nRepaired it is worth %s, as it is %s.\nThe repair is paid from your bank.",
        info.name, health * 100 + 0.5, money(info.market), money(Deal.worth(info.market, health))),
        { "Fix it for " .. money(cost), "Store it as it is" }, function(i)
            if i == nil or not alive(e) then
                return
            elseif i == 2 then
                take_in(e, info, health, 0)
            elseif pay(cost) then
                take_in(e, info, health, cost)
            else
                offer_repair(e, info, health)
            end
        end, { back = "Keep the car" })
end

local function offer_storage(e, info)
    local health = math.clamp(nat("VEHICLE::_GET_VEHICLE_PERCENT_HEALTH", "h,b->f32", e, false) or 1, 0, 1)
    UI.confirm("Store this car?", string.format("%s, %d%% condition\nWorth %s. It goes into your showroom's stock.",
        info.name, health * 100 + 0.5, money(Deal.worth(info.market, health))), function(yes)
            if not yes or not alive(e) then
                return
            elseif Deal.repair(info.market, health) > 0 then
                offer_repair(e, info, health)
            else
                take_in(e, info, health, 0)
            end
        end, { options = { "Store it", "No" } })
end

local function mark_drop(on)
    if on and drop_blip == nil then
        -- unlike the showroom's own marker this one also stands in the world: it shows where to stop
        drop_blip = pin(Places.dropoff, NAME .. " drop-off", "showroom_drop", "car_showroom/dropoff.png") or 0
    elseif not on and drop_blip ~= nil then
        if drop_blip ~= 0 then
            GameUI.remove_blip(drop_blip)
        end
        drop_blip = nil
    end
end

local function tick_drop(dt)
    drop_wait -= dt
    if drop_wait > 0 or Places.dropoff == nil or not S.owned or bringing ~= nil or trip ~= nil or UI.busy() then
        return
    end
    drop_wait = 0.4
    local e = nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
    local far = from_me(Places.dropoff)
    if far > 15 then
        stopped = nil
    end
    if not alive(e) or nat("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", e, -1) ~= me then
        return mark_drop(false) -- only the driver brings a car
    end
    for _, car in pairs(if shift then shift.cars else {}) do
        if car.e == e then
            return mark_drop(false) -- already in stock
        end
    end
    local on = shift ~= nil and shift.on
    local info, yours = BY_HASH[model_of(e)], is_yours(e)
    local duty, kind = on_duty(e)
    local good = info ~= nil and yours == false and not duty
    if info ~= nil and far < 15 then
        forget_gone(info.model)
    end
    if looked ~= e then
        looked = e
        log(string.format("driving %s (%s): yours %s, on duty %s, class %s", if info then info.model else "something else", model_of(e),
            tostring(yours), tostring(duty), tostring(kind)))
    end
    mark_drop(on and good)
    if on and good and told ~= e then
        told = e
        say("The showroom can sell this", info.name .. ", worth up to " .. money(info.market) .. ". Bring it to the drop-off on your map.")
    end
    if far > 5 or stopped == e or (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", e) or 9) > 0.5 then
        return
    end
    stopped = e
    if not on then
        say(NAME, "Clock in at your office before you bring in a car.")
    elseif yours ~= false then
        say(NAME, "This is your own car. The showroom only takes stolen ones.")
    elseif info == nil or duty then
        say(NAME, "Only ordinary cars. No police, service or army vehicles, bikes or big trucks.")
    elseif (nat("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", me) or 0) > 0 then
        say(NAME, "Lose the police first, then come back.")
    elseif #S.cars >= MAX_CARS then
        say(NAME, "You own " .. MAX_CARS .. " cars already. Sell some first.")
    else
        offer_storage(e, info)
    end
end

-- The office door --------------------------------------------------------------------------------

UI.hud(function()
    if shade > 0 then
        UI.draw.rect(0, 0, UI.width(), UI.height(), { 0, 0, 0, shade })
    elseif panel ~= nil then
        draw_panel()
    end
end)

local function travel(to)
    UI.close_all()
    trip = { p = to, t = 0, all = 0, inside = 0, ready = false, there = false }
    nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", me, true)
end

local function step_trip(dt)
    local t = trip
    if shade < 1 then
        return -- still getting dark
    end
    t.all += dt
    if t.there then
        -- the screen stays black until the floor is set up
        local busy = #jobs > 0 or (not in_office() and (if shift ~= nil then not shift.open else stock[1] ~= nil and stock.wait ~= nil))
        if not busy or t.all > 25 then
            trip = nil
            nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", me, false)
        end
        return
    end
    t.t -= dt
    if t.t > 0 then
        return
    end
    t.t = 0.25
    nat("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", t.p.x, t.p.y, t.p.z)
    if t.inside == 0 then
        t.inside = interior_at(t.p.x, t.p.y, t.p.z)
        if t.inside ~= 0 then
            pinned[t.inside] = true
            nat("INTERIOR::PIN_INTERIOR_IN_MEMORY", "i32->", t.inside)
            nat("INTERIOR::SET_INTERIOR_ACTIVE", "i32,b->", t.inside, true)
        end
    elseif not t.ready then
        t.ready = nat("INTERIOR::IS_INTERIOR_READY", "i32->b", t.inside) == true
    end
    nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", me, t.p.x, t.p.y, t.p.z, false, false, false, 0)
    if (t.ready and t.all > 0.8) or t.all > 12 then
        nat("ENTITY::SET_ENTITY_HEADING", "h,f32->", me, t.p.h)
        for id in pairs(table.clone(pinned)) do
            if id ~= t.inside then
                pinned[id] = nil
                nat("INTERIOR::UNPIN_INTERIOR", "i32->", id)
            end
        end
        t.there = true
        log(string.format("through the door in %.1f s, ready %s", t.all, tostring(t.ready)))
    end
end

-- Buying the showroom ----------------------------------------------------------------------------

local fill_agency -- below

local function buy_showroom()
    if not S.owned and pay(SHOWROOM_PRICE) then
        S.owned = true
        save()
        say("The showroom is yours", "Your office is through the upstairs door.")
        fill_agency()
        if from_me(Places.inside) > OPEN_AT then -- bought on the phone
            set_gps()
        end
    end
end

-- The agency buys the showroom back; your cars go back for what you paid. The business starts over.
local function sell_showroom()
    if not S.owned then
        return
    elseif shift ~= nil then
        return say(AGENCY, if shift.on then "Clock out before you sell the showroom."
            else "Clock " .. shift.manager .. " out before you sell the showroom.")
    elseif in_office() then
        return say(AGENCY, "Leave the office first: it goes with the showroom.")
    elseif S.normal[my_model()] ~= nil and dressed(me) then
        return say(AGENCY, "Change back into your own clothes first: the wardrobe goes with the showroom.")
    end
    if S.ship ~= nil then
        return say(AGENCY, "Your shipment is still on its way. Bring it in or cancel it first.")
    end
    local price, stock = SHOWROOM_PRICE * SELL_BACK, 0
    for _, car in ipairs(S.cars) do
        stock += if car.hot then 0 else car.c
    end
    local about = "The agency pays you " .. money(price) .. "."
    if #S.cars > 0 then
        about ..= "\nYour " .. #S.cars .. (if #S.cars == 1 then " car goes" else " cars go") .. " too: " .. money(stock)
            .. " back for the ones you bought."
    end
    UI.confirm("Sell the showroom?", about .. "\nYour rating and sales history are gone if you buy it again.", function(yes)
        if yes and S.owned then
            S.owned, S.cars, S.stars, S.sales = false, {}, {}, {}
            S.sold, S.profit, S.takings = 0, 0, 0
            S.owed += price + stock
            save()
            pay_wait = 0
            say("Showroom sold", money(price + stock) .. " is on its way to your bank.")
            fill_agency()
        end
    end, { options = { "Sell", "Keep it" } })
end

local function listing()
    if S.owned then
        return UI.alert({ title = NAME .. " Showroom", body = "Sold. You are the owner.", hints = { { "B", "Close" } } })
    end
    local has = nat("VISE::_GET_BANK_BALANCE", "u32->i64", 0) or -1
    local about = "Two display halls and an office upstairs.\nPrice: " .. money(SHOWROOM_PRICE) .. ", paid from your bank."
    if has >= 0 and has < SHOWROOM_PRICE then
        return UI.alert({ title = NAME .. " Showroom", hints = { { "B", "Close" } }, body = about .. "\nYour bank holds "
            .. money(has) .. ", so you need " .. money(SHOWROOM_PRICE - has) .. " more. An account that can hold this much is "
            .. "Silver tier or higher." })
    end
    UI.confirm(NAME .. " Showroom", about, function(yes)
        if yes then
            buy_showroom()
        end
    end, { options = { "Buy", "Not now" } })
end

-- The phone app: a tile of its own, and a full-screen page. VISE has no way to draw an app on the phone itself.
local TOKEN = 0x53484F57
local tile, tile_wait, tile_tries = nil, 0, 0
local agency = UI.page({ title = AGENCY, hints = { { "accept", "Select" } }, tabs = { { name = "Business property", rows = {} } },
    on_close = function() pcall(vise.gameui.phone.overlay_set, TOKEN, false) end })

local function go_there()
    agency:close()
    set_gps()
end

function fill_agency()
    local price = money(SHOWROOM_PRICE)
    agency.tabs[1].list:set_rows(if S.owned then {
        UI.header("Your property"),
        UI.action("Set GPS to the showroom", go_there, { detail = { title = NAME .. " Showroom",
            body = "Marks the way there on your map." } }),
        UI.action("Sell the showroom", sell_showroom, { badge = money(SHOWROOM_PRICE * SELL_BACK), detail = { title = NAME .. " Showroom",
            body = "Yours. You bought it for " .. price .. ".\nThe agency buys it back for " .. money(SHOWROOM_PRICE * SELL_BACK) .. "." } }),
    } else {
        UI.header("For sale"),
        UI.action(NAME .. " Showroom", listing, { badge = price, detail = { title = NAME .. " Showroom",
            body = "Two display halls and an office upstairs.\nPrice: " .. price .. ", paid from your bank." } }),
    })
end

local function open_app()
    if UI.busy() then
        return
    end
    pcall(vise.gameui.phone.overlay_set, TOKEN, true, AGENCY)
    fill_agency()
    agency:open()
end

local function tick_phone(dt)
    if tile == nil and tile_tries < 20 then
        tile_wait -= dt
        if tile_wait <= 0 then
            tile_wait, tile_tries = 5, tile_tries + 1
            local id, why = GameUI.phone.app({ id = "car_showroom", label = "VC Commercial",
                -- the file name becomes the picture's name in the game, where "phone" is taken
                icon_path = "car_showroom/car_showroom_tile.png", on_open = open_app })
            tile = id
            if id == nil and tile_tries == 20 then
                log("no phone app: " .. tostring(why))
            end
        end
    end
end

-- The office -------------------------------------------------------------------------------------

-- The animation brings a laptop and leaves you carrying it: it is taken away as soon as it is in your hands.
local held_before, put_away = nil, 0 -- what you carried when you sat down; seconds left to look
local LAPTOPS = {}
for _, model in ipairs({ "01a", "01b", "02a", "02b" }) do
    LAPTOPS[vise.mm3_64("prop_am_laptop_" .. model)] = true
end

local function carried()
    return nat("PED::_GET_FIRST_ENTITY_PED_IS_CARRYING", "h->h", me)
end

local function stand_up()
    if sitting ~= nil then
        sitting = nil
        put_away = 12
        nat("PED::_TERMINATE_PED_SCENARIO_PROPS", "h->b", me)
        nat("TASK::CLEAR_PED_TASKS", "h,b,b->", me, true, false)
    end
end

local function tick_laptop(dt)
    if put_away > 0 then
        put_away -= dt
        local e = carried()
        if e ~= held_before and in_office() and alive(e) and LAPTOPS[model_of(e)] then -- not the phone you take out
            log("laptop put away: " .. tostring(model_of(e)))
            delete(e)
            put_away = if alive(e) then put_away - 1 else 0 -- a few tries, not forever
        end
    end
end

local function refund(amount)
    S.owed += amount
end

local function on_shift()
    return shift ~= nil and shift.on
end

local function exists(model)
    return nat("STREAMING::IS_MODEL_VALID", "u64->b", vise.mm3_64(model)) == true
end

shipment = require("car_showroom_shipment")({
    S = S, CAR = CAR, nat = nat, say = say, log = log, save = save, pay = pay, refund = refund, max_cars = MAX_CARS,
    on_shift = on_shift, exists = exists, alive = alive, delete = delete, where = where, from_me = from_me, make = make,
    pin = pin, guide = guide, paint_of = paint_of, keep_gone = keep_gone, forget_gone = forget_gone, bring = bring,
    send_out = send_home, back_to_work = back_to_work, hide = hide, show = show, no_switching = no_switching,
    me = function() return me end,
})

laptop = require("car_showroom_laptop")({
    S = S, CARS = CARS, CAR = CAR, nat = nat, worth = worth, spots = Places.spots, name = NAME, max_cars = MAX_CARS,
    on_spot = on_spot, pay = pay, save = save, say = say, stand_up = stand_up,
    on_shift = on_shift, exists = exists, refund = refund, shipment = shipment, ALL = { Cars.dealer, Cars.street },
    clock = function() if shift ~= nil and shift.on then clock_out() else clock_in() end end,
})

local function sit_down()
    local c = Places.chair
    sitting, put_away, held_before = 2.5, 0, carried()
    nat("TASK::TASK_START_SCENARIO_AT_POSITION", "h,u32,v3,f32,i32,b,b,u32,f32,b->",
        me, SIT_AT_DESK, c.x, c.y, c.z + 0.5, c.h, -1, false, true, 0, -1, false)
end

-- Every tick -------------------------------------------------------------------------------------

-- Shows a prompt while you are within `range` of a place.
local function prompt(name, wanted, p, range, text, fn)
    local shown = prompts[name]
    if not wanted or from_me(p) > range then
        if shown ~= nil then
            shown:remove()
            prompts[name] = nil
        end
    elseif shown == nil or not shown:exists() then
        prompts[name] = GameUI.prompt_at(p.x, p.y, p.z, text, fn)
    end
end

-- Keeps an object standing at a place while it is wanted and you are near.
local function thing(name, wanted, model, p)
    local now = things[name]
    local away = from_me(p)
    if now == nil then
        if wanted and away < 50 then
            things[name] = "coming"
            make(OBJECT, model, p.x, p.y, p.z, p.h, function(e)
                things[name] = { e = e }
            end)
        end
    elseif now ~= "coming" and (not wanted or away > 90) then
        delete(now.e)
        things[name] = nil
    end
end

local function tick_places()
    local free = trip == nil and not UI.busy() and talk == nil and dress == nil and sitting == nil
    local at_sign = { x = Places.sign.x, y = Places.sign.y, z = Places.sign.z + 0.94 }
    local at_wardrobe = { x = Places.wardrobe.x, y = Places.wardrobe.y, z = Places.wardrobe.z + 0.94 }
    local at_chair = { x = Places.chair.x, y = Places.chair.y, z = Places.chair.z + 0.94 }
    thing("sign", not S.owned, SIGN, Places.sign)
    thing("wardrobe", S.owned, WARDROBE, Places.wardrobe)
    prompt("sign", free and not S.owned, at_sign, 2.5, "View the listing", listing)
    prompt("door", free and S.owned, Places.door, 1.8, "Go to your office", function() travel(Places.office) end)
    prompt("office", free and S.owned, Places.office, 1.8, "Go to the showroom", function() travel(Places.door) end)
    prompt("wardrobe", free and S.owned, at_wardrobe, 1.6, "Change clothes", use_wardrobe)
    prompt("chair", free and S.owned, at_chair, 1.4, "Use the computer", sit_down)
    if blip == nil then
        mark_map()
        shipment.mark()
    end
end

vise.on_tick(function(dt)
    if not vise.native.available() then
        return
    end
    me = nat("PLAYER::PLAYER_PED_ID", "->h") or NOBODY
    if not alive(me) then
        return
    end
    GameUI.update()
    UI.tick(dt)
    pay_out(dt)
    step_jobs(dt)
    step_clearing()
    shade = math.clamp(shade + (if trip ~= nil then dt else -dt) / FADE_DOOR, 0, 1)
    if trip ~= nil then
        step_trip(dt)
    end
    if dress ~= nil then
        step_dress(dt)
    end
    if sitting ~= nil and sitting > 0 then
        sitting -= dt
        if sitting <= 0 then
            sitting = 0
            laptop:open()
        end
    end
    tick_laptop(dt)
    tick_phone(dt)
    tick_places()
    tick_panel()
    if bringing ~= nil then
        step_bringing(dt)
    end
    tick_drop(dt)
    tick_gone(dt)
    if bringing == nil and trip == nil then
        shipment.tick(dt)
    end
    tick_stock(dt)
    if shift ~= nil then
        tick_shift(dt)
    end
    if shift ~= nil and shift.home ~= nil then
        step_sweep()
    end
    if helper ~= nil then
        tick_helper(dt)
    elseif shift ~= nil and shift.open and not shift.alone and not shipment.away() then
        helper_wait -= dt
        if shift.fetch ~= nil and shift.fetch > 0 then
            shift.fetch -= dt
        elseif helper_wait <= 0 then
            helper_wait = 1
            find_helper()
        end
    end
    if leaver ~= nil then
        tick_leaver(dt)
    end
    tick_lent(dt)
    for _, c in ipairs(table.clone(customers)) do
        tick_customer(c, dt)
    end
end)

vise.on_unload(function(reason)
    if reason == "shutdown" then
        return
    end
    if shift ~= nil then
        end_shift()
    end
    drop_stock()
    while clearing[1] ~= nil do
        step_clearing()
    end
    if leaver ~= nil then
        leaver.out = nil
        let_go(leaver)
    end
    shipment.stop()
    mark_drop(false)
    for _, t in pairs(things) do
        if t ~= "coming" then
            delete(t.e)
        end
    end
    if dress ~= nil then
        release(dress.c)
    end
    if trip ~= nil then
        nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", me, false)
    end
    stand_up()
    for id in pairs(pinned) do
        nat("INTERIOR::UNPIN_INTERIOR", "i32->", id)
    end
    if jobs[1] ~= nil and jobs[1].req ~= nil then
        nat("VISE::_CREATE_RELEASE", "u32->", jobs[1].req)
    end
    pcall(vise.gameui.phone.overlay_set, TOKEN, false)
    GameUI.close_all()
end)

log("version 1.0.2 ready")
