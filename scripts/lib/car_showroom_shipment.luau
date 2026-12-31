-- Shipments for car_showroom.luau: up to six cars on a truck of the right size, waiting at the docks or the airport.
-- You drive it to the showroom, or your partner fetches it out of sight. Called with what it needs from the mod.
--
-- S.ship = { cars = "model,model", at = which of Places.ship, x, y, z, h = where you last left the truck, or nil }

local Carrier = require("car_showroom_carrier")
local Deal = require("car_showroom_deal")
local GameUI = require("game_ui")
local Places = require("car_showroom_places")
local UI = require("ui_kit")

local VEHICLE, OBJECT = "VISE::_CREATE_VEHICLE_TRACKED", "VISE::_CREATE_OBJECT_TRACKED"
local NEAR, FAR = 150, 320 -- metres from you: the truck is put there, and taken away again
local PART = 0.9 -- of the Car Market price: you have to fetch them

return function(mod)
    local S, CAR, nat, say = mod.S, mod.CAR, mod.nat, mod.say
    local M = {}
    local rig = nil -- the truck: { kind = its carrier, truck, trailer, cars = { [i] = e }, all, fixed = { e, x, y, z, turn }, driven, asked, wrecked, tries, raised }
    local errand = nil -- your partner fetches it: { who, t = seconds to go, e = them, once they are out of the door }
    local blip = nil
    local wait, missing = 0, {}
    local skip = {} -- carriers that did not work in this game: the next larger one comes instead

    local function apart(a, b)
        return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
    end

    local function models()
        return string.split(S.ship.cars, ",")
    end

    local function place()
        return if S.ship.x ~= nil then S.ship else Places.ship[S.ship.at]
    end

    -- One marker: the truck, or where to bring it while you drive it. None while your partner is on it.
    function M.mark()
        if blip ~= nil then
            GameUI.remove_blip(blip)
            blip = nil
        end
        if S.ship == nil or errand ~= nil then
            return
        elseif rig ~= nil and rig.driven then
            blip = mod.pin(Places.ship_drop, "Shipment drop-off", "showroom_drop", "car_showroom/dropoff.png")
        else
            blip = mod.pin(place(), "Car shipment", "showroom_ship", "car_showroom/shipment.png", true)
        end
    end

    -- Ordering ---------------------------------------------------------------------------------------

    function M.price(model)
        return Deal.hundreds(CAR[model].cost * PART)
    end

    function M.total(list)
        local sum = 0
        for _, model in ipairs(list) do
            sum += M.price(model)
        end
        return sum
    end

    -- Why these cars cannot go on one truck, or nil.
    function M.refusal(list)
        local at, why = Carrier.load(list)
        return if at == nil then why else nil
    end

    -- nil, or where the shipment is and its cars.
    function M.state()
        if S.ship == nil then
            return nil
        end
        return if errand ~= nil then errand.who .. " is bringing it"
            elseif S.ship.x ~= nil then "Where you left the truck" else "At " .. Places.ship[S.ship.at].name, models()
    end

    function M.guide()
        if S.ship ~= nil and errand == nil then
            mod.guide(blip, place(), "Your GPS is set to the shipment.")
        end
    end

    function M.order(list)
        local why = M.refusal(list)
        if not mod.on_shift() then
            why = "Clock in at the Dealer Desk first."
        elseif S.ship ~= nil then
            why = "One shipment at a time. Bring in the last one first."
        elseif #S.cars + #list > mod.max_cars then
            why = "You have room for " .. mod.max_cars .. " cars and own " .. #S.cars .. " already."
        end
        if why ~= nil then
            say("Shipments", why)
            return false
        elseif not mod.pay(M.total(list)) then
            return false
        end
        S.ship = { cars = table.concat(list, ","), at = math.random(#Places.ship) }
        mod.save()
        M.mark()
        M.guide()
        say("Shipment ordered", #list .. (if #list == 1 then " car is" else " cars are") .. " waiting at " .. Places.ship[S.ship.at].name
            .. ". Drive the truck to the showroom, or send your partner.")
        return true
    end

    -- The truck --------------------------------------------------------------------------------------

    local function clear()
        local old = rig
        rig = nil
        for i = #(if old then old.all else {}), 1, -1 do
            mod.delete(old.all[i])
        end
    end

    function M.cancel()
        if S.ship == nil or errand ~= nil then
            return
        end
        mod.refund(M.total(models()))
        S.ship = nil
        mod.save()
        clear()
        M.mark()
    end

    -- Fixed to the middle of the trailer and touching nothing: how the game's own scripts do it.
    local function fix(f)
        nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", f.e, false, false, false)
        nat("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->",
            f.e, rig.trailer, 0, f.x or 0, f.y, f.z, 0, 0, f.turn or 0, false, false, false, false, 2)
    end

    local function build()
        local p, list = place(), models()
        local spots, kind = Carrier.load(list, skip)
        if spots == nil then -- never: a larger one takes what a smaller one takes
            wait = 60
            return mod.log("no carrier for " .. S.ship.cars)
        end
        local this = { kind = kind, all = {}, fixed = {}, cars = {}, tries = 0, driven = false }
        rig = this
        mod.forget_gone(kind.truck)
        nat("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", p.x, p.y, p.z)
        -- false when it was not made, or came too late
        local function add(e)
            if rig ~= this then
                mod.delete(e)
            elseif e ~= nil then
                table.insert(this.all, e)
                return true
            end
            return false
        end
        local function failed()
            if rig == this then
                clear()
                wait = 15
            end
        end
        local function load(x, y, z, h)
            for i, spot in ipairs(spots) do
                mod.make(VEHICLE, list[i], x, y, z + 12 + i * 3, h, function(e)
                    if add(e) then
                        nat("ENTITY::SET_ENTITY_LOD_DIST", "h,i32->", e, 400)
                        nat("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", e, 2)
                        this.cars[i] = e
                        local lo, hi = buffer.create(16), buffer.create(16)
                        nat("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", vise.mm3_64(list[i]), lo, hi)
                        local cy, cz = Carrier.fit(spot, list[i], buffer.readf32(lo, 4), buffer.readf32(hi, 4), buffer.readf32(lo, 8))
                        table.insert(this.fixed, { e = e, y = cy, z = cz })
                        fix(this.fixed[#this.fixed])
                    end
                end)
            end
        end
        mod.make(VEHICLE, kind.truck, p.x, p.y, p.z + 0.15, p.h, function(truck)
            if not add(truck) then
                return failed()
            end
            nat("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", truck, true, 0, false)
            if kind.part ~= nil then
                nat("VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32->", truck, kind.part)
            end
            local x, y, z = mod.where(truck)
            local h = nat("ENTITY::GET_ENTITY_HEADING", "h->f32", truck) or p.h
            x, y, z = Carrier.behind(kind, x or p.x, y or p.y, z or p.z, h)
            mod.make(VEHICLE, kind.trailer, x, y, z + 0.05, h, function(trailer)
                if not add(trailer) then
                    return failed()
                end
                this.truck, this.trailer = truck, trailer
                nat("ENTITY::SET_ENTITY_LOD_DIST", "h,i32->", trailer, 500)
                nat("VEHICLE::_CLEAR_CARGO_FROM_VEHICLE", "h,b->", trailer, true)
                if kind.body ~= nil then
                    nat("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH", "h,u32->", trailer, kind.body)
                end
                for _, part in ipairs(kind.parts or {}) do
                    if mod.exists(part[1]) then
                        mod.make(OBJECT, part[1], x, y, z + 12, h, function(e)
                            if add(e) then
                                nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
                                nat("ENTITY::SET_ENTITY_LOD_DIST", "h,i32->", e, 500)
                                local f = { e = e, x = part[2], y = part[3], z = part[4], turn = part[5] }
                                table.insert(this.fixed, f)
                                fix(f)
                            end
                        end)
                    elseif not missing[part[1]] then
                        missing[part[1]] = true
                        mod.log("this game does not have " .. part[1] .. ": the deck is built without it")
                    end
                end
                load(x, y, z, h)
            end)
        end)
    end

    -- Puts the cars into your stock. Always before anything is taken off the street, so none is lost.
    local function stock()
        local n = 0
        for i, model in ipairs(models()) do
            if CAR[model] ~= nil then
                local e = rig and rig.cars[i]
                n += 1
                table.insert(S.cars, { m = model, c = M.price(model), p = CAR[model].market,
                    paint = if mod.alive(e) then mod.paint_of(e) else nil })
            end
        end
        S.ship = nil
        mod.save()
        return n .. (if n == 1 then " car is" else " cars are") .. " in your stock"
    end

    local function store()
        if rig == nil or S.ship == nil or not mod.alive(rig.truck) then
            return
        end
        local r, words = rig, stock()
        mod.keep_gone(r.kind.truck, r.truck)
        rig = nil
        M.mark()
        mod.bring(r.truck, r.all, function()
            say("Shipment stored", words .. ". Give them spots in Floor Manager.")
        end)
    end

    -- The trailer stays on: hitched again when it came off, and fetched when the truck was moved without it.
    -- False when this carrier does not hitch in this game at all.
    local function hitch(r, x, y, z, h)
        if nat("VEHICLE::IS_VEHICLE_ATTACHED_TO_TRAILER", "h->b", r.truck) then
            if not r.raised then
                r.raised = true
                nat("VEHICLE::SET_TRAILER_LEGS_RAISED", "h->", r.trailer)
                mod.log(string.format("%s hitched after %d tries", r.kind.name, r.tries))
            end
            r.tries = 0
        elseif r.tries < 20 and mod.alive(r.trailer) then
            r.tries += 1
            if r.kind.part ~= nil and not r.raised and r.tries % 4 == 0 then
                nat("VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32->", r.truck, r.kind.part) -- it was not loaded yet
            end
            local bx, by, bz = Carrier.behind(r.kind, x, y, z, h)
            local tx, ty = mod.where(r.trailer)
            if tx ~= nil and apart({ x = tx, y = ty }, { x = bx, y = by }) > 6 then
                nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", r.trailer, bx, by, bz + 0.05, false, false, false, 0)
                nat("ENTITY::SET_ENTITY_HEADING", "h,f32->", r.trailer, h)
            end
            nat("VEHICLE::ATTACH_VEHICLE_TO_TRAILER", "h,h,f32->", r.truck, r.trailer, 0)
            if r.tries == 20 then
                mod.log("the " .. r.kind.name .. " did not hitch")
                if not r.raised and r.kind.part ~= nil then
                    skip[r.kind.name] = true
                    return r.driven -- not from under you
                end
            end
        end
        return true
    end

    local function tick_rig()
        local r, me = rig, mod.me()
        if r.truck == nil then
            return -- still being made
        elseif not mod.alive(r.truck) then
            mod.log("the game took the truck away")
            return clear()
        end
        local x, y, z = mod.where(r.truck)
        local h = nat("ENTITY::GET_ENTITY_HEADING", "h->f32", r.truck) or 0
        local far = mod.from_me({ x = x, y = y, z = z })
        if r.wrecked or nat("ENTITY::IS_ENTITY_DEAD", "h->b", r.truck) then
            if not r.wrecked then
                r.wrecked, r.driven = true, false
                S.ship.x, S.ship.y, S.ship.z, S.ship.h = nil, nil, nil, nil
                mod.save()
                M.mark()
                say("The truck is wrecked", "Another one with your cars is waiting at " .. Places.ship[S.ship.at].name .. ".")
            end
            return if far > 80 then clear() else nil
        end
        if not r.driven and z < place().z - 4 then
            mod.log("the ground was not there yet: the truck fell, made again")
            wait = 2
            return clear()
        end
        if not hitch(r, x, y, z, h) then
            return clear()
        end
        for _, f in ipairs(r.fixed) do
            if mod.alive(f.e) and mod.alive(r.trailer) and not nat("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", f.e, r.trailer) then
                fix(f)
            end
        end
        local driven = nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false) == r.truck
            and nat("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", r.truck, -1) == me
        if driven ~= r.driven then
            r.driven = driven
            S.ship.x, S.ship.y, S.ship.z, S.ship.h = x, y, z, h -- it is there again after a restart
            mod.save()
            M.mark()
            if driven then
                mod.guide(blip, Places.ship_drop, "Bring the truck to the showroom. Your GPS is set.")
            end
        elseif not driven and far > FAR then
            return clear()
        end
        local off = apart({ x = x, y = y }, Places.ship_drop)
        if off > 30 then
            r.asked = nil
        elseif driven and off < 12 and not r.asked and not UI.busy() and (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", r.truck) or 9) < 0.5 then
            r.asked = true
            local n, worth = 0, 0
            for _, model in ipairs(models()) do
                n += 1
                worth += CAR[model].market
            end
            UI.confirm("Store the shipment?", n .. (if n == 1 then " car" else " cars") .. " worth " .. Deal.money(worth)
                .. ".\nThey go into your showroom's stock.", function(yes)
                    if yes then
                        store()
                    end
                end, { options = { "Store them", "Not yet" } })
        end
    end

    -- Your partner -----------------------------------------------------------------------------------

    function M.can_fetch()
        return S.ship ~= nil and errand == nil and (rig == nil or not rig.driven)
    end

    -- True while your partner is on the way.
    function M.away()
        return errand ~= nil
    end

    function M.fetch(e, who)
        local this = { who = who, t = 60 + apart(place(), Places.ship_drop) / 15 }
        errand = this
        M.mark()
        mod.send_out(e, who, function()
            if errand == this then
                this.e = e
                if e ~= mod.me() then
                    mod.hide(e)
                end
                clear()
            end
        end)
    end

    local function tick_errand(dt)
        errand.t -= dt
        mod.no_switching()
        local e, who = errand.e, errand.who
        if e == nil then
            return -- not out of the door yet
        elseif e == mod.me() then -- the game made you them after all
            errand = nil
            mod.show(e)
            M.mark()
            return
        elseif errand.t > 0 then
            wait -= dt
            if wait <= 0 then
                wait = 1
                if mod.alive(e) and nat("ENTITY::IS_ENTITY_VISIBLE", "h->b", e) then
                    mod.hide(e)
                end
            end
            return
        end
        errand = nil
        local words = stock()
        local back = mod.back_to_work(who)
        say(who .. " brought the shipment", words .. ". " .. (if back then who .. " is managing the customers again." else ""))
    end

    function M.tick(dt)
        if errand ~= nil then
            return tick_errand(dt)
        elseif S.ship == nil or not S.owned then
            return
        end
        wait -= dt
        if wait > 0 then
            return
        end
        wait = 0.5
        if rig ~= nil then
            tick_rig()
        elseif mod.from_me(place()) < NEAR then
            build()
        end
    end

    function M.stop()
        if errand ~= nil and errand.e ~= nil then
            mod.show(errand.e)
        end
        errand = nil
        clear()
    end

    return M
end
